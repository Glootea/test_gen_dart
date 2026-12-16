import 'domain.dart';

const retryLimit = 10;

T retry<T>({
  required T Function() draw,
  required bool Function(T) accepts,
  required Exception Function() failure,
}) {
  for (var attempt = 0; attempt <= retryLimit; attempt++) {
    final candidate = draw();
    if (accepts(candidate)) return candidate;
  }
  throw failure();
}

abstract interface class VariantPolicy {
  /// null означает, что вариант подходит. Ошибки инфраструктуры не повторяем.
  Future<String?> rejection(Variant candidate);
}

typedef MeasurePages = Future<double> Function(Report report, Variant variant);

final class const PageLimitPolicy(
  final Report report,
  final MeasurePages measure,
) implements VariantPolicy {
  @override
  Future<String?> rejection(Variant candidate) async {
    final requested = report.maxPagesPerVariant!;
    final limit = report.isMultipage || requested <= 1 ? requested : 1.0;
    final pages = await measure(report, candidate);
    if (pages <= limit + 1e-9) return null;
    return 'занимает ${pages.toStringAsFixed(5)} стр. при лимите $limit';
  }
}

final class const VariantRejected(final int number, final String reason)
    implements Exception {
  @override
  String toString() =>
      'Вариант $number после $retryLimit повторных попыток отклонён: $reason.';
}

final class const VariantPolicies(final List<VariantPolicy> policies) {
  Future<Variant> select(Variant Function() draw) async {
    for (var attempt = 0; ; attempt++) {
      final candidate = draw();
      final reason = await _rejection(candidate);
      if (reason == null) return candidate;
      if (attempt == retryLimit) {
        throw VariantRejected(candidate.number, reason);
      }
    }
  }

  Future<String?> _rejection(Variant candidate) async {
    for (final policy in policies) {
      final reason = await policy.rejection(candidate);
      if (reason != null) return reason;
    }
    return null;
  }
}
