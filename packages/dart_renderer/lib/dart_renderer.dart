import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:test_gen_core/test_gen_core.dart';
import 'package:test_gen_core/output.dart';

const _mm = PdfPageFormat.mm;
const _cutMargin = 7.0;
const _page = PdfPageFormat(
  210 * _mm,
  297 * _mm,
  marginLeft: 5 * _mm,
  marginRight: 25 * _mm,
  marginTop: 2 * _mm,
  marginBottom: 2 * _mm,
);

final class DartPdfRenderer._(
  final _Assets _assets,
  final Future<void> Function(String, Uint8List) _save,
) implements ReportRenderer {
  DartPdfRenderer(String directory)
    : this._(
        _Assets(
          null,
          (path) => File(p.join(directory, path)).readAsBytesSync(),
        ),
        (name, bytes) async {
          final output = await ReportOutput.prepare(directory, name);
          final file = File('${output.base}.pdf');
          await file.writeAsBytes(bytes);
          stdout.writeln(file.path);
        },
      );

  DartPdfRenderer.memory({
    required ByteData font,
    required Uint8List Function(String) readImage,
    required Future<void> Function(String, Uint8List) save,
  }) : this._(_Assets(font, readImage), save);

  @override
  Future<double> measurePages(Report report, Variant variant) async {
    final end = _EndMarker();
    final layout = _Layout(report, _assets);
    final document = _assets.document();
    document.addPage(layout.pages([...layout.body(variant), end]));
    await document.save();
    return end.pages;
  }

  @override
  Future<int> publish(Report report, List<Variant> variants) async {
    final layout = _Layout(report, _assets);
    final document = _assets.document();
    if (report.isMultipage) {
      for (final variant in variants) {
        document.addPage(layout.pages(layout.body(variant)));
      }
    } else {
      document.addPage(layout.packed(variants));
    }
    if (report.showAnswer && variants.isNotEmpty) {
      document.addPage(
        layout.pages([
          for (final variant in variants) ...layout.answers(variant),
        ]),
      );
    }
    await _save(report.name, await document.save());
    return 0;
  }
}

// Привязываем переход к номеру, чтобы длинное задание могло занять несколько страниц.
final class _QuestionLink extends pw.AnnotationLink {
  _QuestionLink(int variant, this.number)
    : id = '$variant-$number',
      super('answer-$variant-$number');

  final int number;
  final String id;

  @override
  PdfAnnot build(pw.Context context, PdfRect? box) {
    context.document.pdfNames.addDest(
      'question-$id',
      context.page,
      posY: context.localToGlobal(box!).top,
    );
    return super.build(context, box);
  }
}

final _linkColor = PdfColor.fromInt(0xff0055aa);

// Координаты PDF отсчитываются от нижнего края листа.
final class _EndMarker() extends pw.SizedBox {
  this : super(height: 0, width: 0);
  late double pages;
  @override
  void paint(pw.Context context) {
    super.paint(context);
    pages =
        context.pageNumber -
        1 +
        (_page.height - _page.marginTop - box!.bottom) / _page.availableHeight;
  }
}

// Рисуем только после разбиения на страницы, когда известна верхняя граница блока.
final class _VariantBlock({required super.child}) extends pw.Inseparable {
  @override
  void paint(pw.Context context) {
    final top = box!.top;
    if (top < _page.height - _page.marginTop - 0.1) {
      context.canvas
        ..saveContext()
        ..setStrokeColor(PdfColors.grey)
        ..setLineWidth(0.5)
        ..setLineDashPattern([3, 3])
        ..drawLine(
          _page.marginLeft,
          top + _cutMargin,
          _page.width - _page.marginRight,
          top + _cutMargin,
        )
        ..strokePath()
        ..restoreContext();
    }
    super.paint(context);
  }
}

final class _Assets(
  final ByteData? font,
  final Uint8List Function(String) readImage,
) {
  final _images = <String, pw.MemoryImage>{};
  late final ByteData _font = font ?? _readFont();

  ByteData _readFont() {
    for (final path in [
      '/System/Library/Fonts/Supplemental/Times New Roman.ttf',
      '/usr/share/fonts/truetype/liberation2/LiberationSerif-Regular.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',
      r'C:\Windows\Fonts\times.ttf',
    ]) {
      final file = File(path);
      if (file.existsSync()) {
        return ByteData.sublistView(file.readAsBytesSync());
      }
    }
    throw const FileSystemException(
      'Не найден шрифт Times New Roman, Liberation Serif или DejaVu Serif',
    );
  }

  pw.Document document() =>
      pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.ttf(_font)));

  pw.Widget image(String path, double? width) {
    Uint8List bytes() => readImage(path.replaceFirst(RegExp(r'^/+'), ''));
    if (path.toLowerCase().endsWith('.svg')) {
      return pw.SvgImage(svg: utf8.decode(bytes()), width: width);
    }
    final image = _images.putIfAbsent(path, () => pw.MemoryImage(bytes()));
    final target = width ?? min(image.width! * 0.75, _page.availableWidth);
    return pw.Image(
      image,
      width: target,
      height: min(target * image.height! / image.width!, _page.availableHeight),
      fit: pw.BoxFit.contain,
    );
  }
}

final class const _Layout(final Report report, final _Assets assets) {
  pw.MultiPage pages(List<pw.Widget> contents) =>
      pw.MultiPage(pageFormat: _page, maxPages: 1000, build: (_) => contents);

  pw.MultiPage packed(List<Variant> variants) => pw.MultiPage(
    pageFormat: _page,
    maxPages: 1000,
    build: (context) => [
      for (final variant in variants) ..._keepTogether(context, variant),
    ],
  );

  // Если вариант выше листа, разрешаем переносы вместо обрезки.
  Iterable<pw.Widget> _keepTogether(pw.Context context, Variant variant) sync* {
    final group = _VariantBlock(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: body(variant),
      ),
    );
    group.layout(context, pw.BoxConstraints(maxWidth: _page.availableWidth));
    if (group.box!.height <= _page.availableHeight) {
      yield group;
    } else {
      if (variant.number > 1) yield pw.NewPage();
      yield* body(variant);
    }
  }

  pw.Widget _text(
    String value, {
    double? size,
    PdfColor color = PdfColors.black,
    bool formatIndices = false,
    _QuestionLink? questionLink,
  }) {
    final fontSize = size ?? report.fontSize;
    final style = pw.TextStyle(
      fontSize: fontSize,
      color: color,
      lineSpacing: report.fontSize * 0.25,
    );
    final spans = formatIndices
        ? report.numberBases.parts(value).toList()
        : const <TextPart>[];
    if (questionLink == null &&
        !spans.any((part) => part.position != TextPosition.normal)) {
      return pw.Text(value, style: style, overflow: pw.TextOverflow.span);
    }
    return pw.RichText(
      overflow: pw.TextOverflow.span,
      text: pw.TextSpan(
        style: style,
        children: [
          if (questionLink != null)
            pw.TextSpan(
              text: '${questionLink.number}: ',
              style: pw.TextStyle(color: _linkColor),
              annotation: questionLink,
            ),
          for (final part in spans)
            if (part.position != TextPosition.normal)
              pw.TextSpan(
                text: part.text,
                baseline:
                    fontSize *
                    (part.position == TextPosition.superscript ? 0.38 : -0.2),
                style: pw.TextStyle(fontSize: fontSize * 0.65),
              )
            else
              pw.TextSpan(text: part.text),
        ],
      ),
    );
  }

  List<pw.Widget> body(Variant variant) => [
    pw.Row(
      children: [
        _text('${variant.number}Вар  Класс'),
        pw.SizedBox(width: 5 * report.fontSize),
        _text('ФИО'),
      ],
    ),
    for (final (i, task) in variant.tasks.indexed)
      ..._question(variant.number, i + 1, task),
    if (report.ansTable && !report.showAnswer) ...[
      pw.SizedBox(height: 6),
      _answerForm(variant),
    ],
    if (!report.isMultipage) pw.SizedBox(height: 2 * _cutMargin),
  ];

  Iterable<pw.Widget> _question(int variant, int number, Task task) sync* {
    yield _text(
      report.showAnswer ? task.prompt.text : '$number: ${task.prompt.text}',
      formatIndices: true,
      questionLink: report.showAnswer ? _QuestionLink(variant, number) : null,
    );
    yield pw.SizedBox(height: 2);
    if (task.illustration case final image?) {
      yield* _pictures(image);
      yield pw.SizedBox(height: 20);
    }
    if (task.prompt.solution?.link case final String link
        when report.showLink) {
      yield _text('Ссылка: $link', color: PdfColor.fromInt(0xff0074d9));
    }
  }

  Iterable<pw.Widget> _pictures(Illustration image) sync* {
    var row = <pw.Widget>[];
    var used = 0.0;
    for (final (i, path) in image.paths.indexed) {
      final fraction = image.widths[i].toDouble();
      if (row.isNotEmpty && used + fraction >= 1) {
        yield pw.Row(
          children: row,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
        );
        used = 0;
        row = [];
      }
      final width = image.naturalSize
          ? null
          : fraction * (_page.width - _page.marginLeft);
      row.add(assets.image(path, width));
      used += fraction;
    }
    yield pw.Row(
      children: row,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
    );
  }

  pw.Widget _answerForm(Variant variant) {
    final tasks = variant.tasks;
    final count = min(tasks.length, report.col);
    return pw.Table(
      border: pw.TableBorder.all(width: 0.5),
      columnWidths: {
        for (var i = 0; i < count; i++) ...{
          2 * i: const pw.IntrinsicColumnWidth(),
          2 * i + 1: const pw.FlexColumnWidth(),
        },
      },
      children: [
        for (var start = 0; start < tasks.length; start += count)
          pw.TableRow(
            children: [
              for (var i = start; i < start + count; i++) ...[
                if (i < tasks.length && report.showAnswer)
                  ..._answerCells(variant, i)
                else ...[
                  _cell(i < tasks.length ? '${i + 1}:' : '', padding: 5),
                  _cell('', padding: 5),
                ],
              ],
            ],
          ),
      ],
    );
  }

  List<pw.Widget> _answerCells(Variant variant, int index) {
    final number = index + 1;
    final id = '${variant.number}-$number';
    final padding = report.ansTable ? 5.0 : 3.0;
    pw.Widget link(String value, {bool label = false}) => pw.Link(
      destination: 'question-$id',
      child: _cell(
        value,
        padding: padding,
        color: label ? _linkColor : PdfColors.black,
      ),
    );
    return [
      pw.Anchor(
        name: 'answer-$id',
        child: link(report.ansTable ? '$number:' : '$number', label: true),
      ),
      link(variant.tasks[index].answer ?? ''),
    ];
  }

  List<pw.Widget> answers(Variant variant) => [
    pw.SizedBox(height: 14),
    _text(
      'Ответы на вариант ${variant.number}',
      size: 1.5 * report.fontSize,
      color: PdfColor.fromInt(0xffff4136),
    ),
    pw.SizedBox(height: 6),
    if (report.ansTable)
      _answerForm(variant)
    else
      pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.IntrinsicColumnWidth(),
          1: const pw.FlexColumnWidth(),
        },
        children: [
          for (var i = 0; i < variant.tasks.length; i++)
            pw.TableRow(
              decoration: i.isEven
                  ? const pw.BoxDecoration(color: PdfColor.fromInt(0xffe5e5e5))
                  : null,
              children: _answerCells(variant, i),
            ),
        ],
      ),
    pw.SizedBox(height: 9),
  ];

  pw.Widget _cell(
    String text, {
    required double padding,
    PdfColor color = PdfColors.black,
  }) => pw.Padding(
    padding: pw.EdgeInsets.symmetric(horizontal: 5, vertical: padding),
    child: _text(text, formatIndices: true, color: color),
  );
}
