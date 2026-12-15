import 'generator.dart';
import 'domain.dart';

abstract interface class ReportRenderer {
  Future<double> measurePages(Report report, Variant variant);
  Future<int> publish(Report report, List<Variant> variants);
}

Future<int> generateReport(Report report, ReportRenderer renderer) async {
  final editions = report.editions;
  final generator = VariantGenerator(
    measurePages: (_, variant) async {
      var maximum = 0.0;
      for (final edition in editions) {
        final pages = await renderer.measurePages(edition, variant);
        if (pages > maximum) maximum = pages;
      }
      return maximum;
    },
  );
  final variants = await generator.generate(report);
  for (final edition in editions) {
    final code = await renderer.publish(edition, variants);
    if (code != 0) return code;
  }
  return 0;
}
