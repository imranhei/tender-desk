import 'models.dart';

class RepositoryException implements Exception {
  const RepositoryException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// Data and editing operations shared by the dashboard and detail sheets.
abstract interface class TenderRepository {
  Future<DashboardSummary> dashboard();
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    int page = 1,
  });
  Future<Tender> tender(int id);
  Future<Tender> update(int id, Map<String, dynamic> changes);
  void close();
}
