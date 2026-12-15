import 'domain.dart';

abstract interface class ReportRenderer {
  Future<double> measurePages(Report report, Variant variant);
  Future<int> publish(Report report, List<Variant> variants);
}
