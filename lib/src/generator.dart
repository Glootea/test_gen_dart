import 'dart:math';

import 'domain.dart';
import 'policies.dart';
import 'repeats.dart';

final class const VariantGenerator({
  final MeasurePages? measurePages,
  final List<VariantPolicy> policies = const [],
}) {
  Future<List<Variant>> generate(Report report) async {
    final selection = _Selection(report);
    selection.validate();
    final checks = _checks(report);
    final variants = <Variant>[];
    for (var number = 1; number <= report.variantCount; number++) {
      final draw = selection.prepare(number, variants.lastOrNull);
      variants.add(await checks.select(draw));
    }
    return variants;
  }

  VariantPolicies _checks(Report report) => VariantPolicies([
    ...policies,
    if (report.maxPagesPerVariant != null)
      PageLimitPolicy(
        report,
        measurePages ??
            (throw StateError(
              'Для maxPagesPerVariant требуется измерение вёрстки',
            )),
      ),
  ]);
}

final class _Selection(Report report) {
  final Random random = Random(report.initialSeed);
  final List<QuestionBlock> blocks = report.blocks;
  final List<List<Task>> pools = report.blocks
      .map((b) => b.candidates())
      .toList();
  final ConsecutiveRepeatPolicy? repeats =
      report.noConsecutiveRepeats && report.variantCount > 1
      ? const ConsecutiveRepeatPolicy()
      : null;

  void validate() => repeats?.validate(blocks, pools);

  Variant Function() prepare(int number, Variant? last) {
    final previous = last?.tasks.toSet() ?? <Task>{};
    if (previous.isNotEmpty && repeats != null) {
      for (final (i, block) in blocks.indexed) {
        repeats!.validateNext(number, i + 1, block.count, pools[i], previous);
      }
    }
    return () => (
      number: number,
      tasks: List<Task>.unmodifiable([
        for (final i in blocks.asMap().keys) ..._drawBlock(i, number, previous),
      ]),
    );
  }

  Iterable<Task> _drawBlock(int i, int number, Set<Task> previous) sync* {
    final pool = pools[i].toList();
    final count = min(blocks[i].count, pool.length);
    for (var position = 1; position <= count; position++) {
      yield repeats?.choose(
            pool,
            previous,
            random,
            variant: number,
            block: i + 1,
            position: position,
          ) ??
          pool.removeAt(random.nextInt(pool.length));
    }
  }
}
