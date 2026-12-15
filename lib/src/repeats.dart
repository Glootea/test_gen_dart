import 'dart:math';

import 'domain.dart';
import 'policies.dart';

final class const SelectionFailure(
  final int variant,
  final int block,
  final int position,
) implements Exception {
  @override
  String toString() =>
      'Вариант $variant, блок $block, задание $position. '
      'После $retryLimit повторных попыток не удалось исключить повтор. '
      'Расширьте набор заданий, уменьшите count или задайте noConsecutiveRepeats=false.';
}

final class const ImpossibleSelection(final String reason)
    implements Exception {
  @override
  String toString() =>
      'Невозможно исключить повторы. $reason '
      'Расширьте набор заданий, уменьшите count или задайте noConsecutiveRepeats=false.';
}

final class const ConsecutiveRepeatPolicy() {
  // Достаточно найти два совместимых варианта: их можно чередовать.
  // Одинаковые задания во всех блоках должны попасть на одну сторону.
  void validate(List<QuestionBlock> blocks, List<List<Task>> pools) {
    final occurrences = <Task, List<int>>{};
    final required = <int>[];
    for (final (i, pool) in pools.indexed) {
      final count = blocks[i].count;
      if (pool.length < count * 2) {
        throw ImpossibleSelection(
          'Блок ${i + 1}: доступно ${pool.length}, для двух вариантов нужно ${count * 2}.',
        );
      }
      required.add(count);
      for (final task in pool) {
        (occurrences[task] ??= []).add(i);
      }
    }

    if (!_canPartition(occurrences, required, pools)) {
      throw const ImpossibleSelection(
        'Одинаковые сочетания текста и изображений не позволяют составить два непересекающихся варианта.',
      );
    }
  }

  bool _canPartition(
    Map<Task, List<int>> occurrences,
    List<int> required,
    List<List<Task>> pools,
  ) {
    // Одиночные задания можно распределить независимо в конце.
    final shared = occurrences.values.where((ids) => ids.length > 1).toList();
    final remaining = [for (final pool in pools) pool.length];
    final left = required.toList(), right = required.toList();
    bool feasible(int index) {
      for (final i in required.asMap().keys) {
        if (max(0, left[i]) + max(0, right[i]) > remaining[i]) return false;
      }
      if (index == shared.length) return true;
      final ids = shared[index];
      for (final i in ids) {
        remaining[i]--;
      }
      for (final side in [left, right]) {
        for (final i in ids) {
          side[i]--;
        }
        if (feasible(index + 1)) return true;
        for (final i in ids) {
          side[i]++;
        }
      }
      for (final i in ids) {
        remaining[i]++;
      }
      return false;
    }

    return feasible(0);
  }

  void validateNext(
    int variant,
    int block,
    int count,
    List<Task> pool,
    Set<Task> previous,
  ) {
    final available = pool.where((task) => !previous.contains(task)).length;
    if (available < count) {
      throw ImpossibleSelection(
        'Вариант $variant, блок $block: после предыдущего выбора доступно $available из $count.',
      );
    }
  }

  Task choose(
    List<Task> pool,
    Set<Task> previous,
    Random random, {
    required int variant,
    required int block,
    required int position,
  }) {
    return retry(
      draw: () => pool.removeAt(random.nextInt(pool.length)),
      accepts: (task) => !previous.contains(task),
      failure: () => SelectionFailure(variant, block, position),
    );
  }
}
