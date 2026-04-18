// Implementación concreta del repositorio usando FirestoreDatasource
import '../../domain/entities/asset_loan.dart';
import '../../domain/repositories/prestamos_repository.dart';
import '../datasources/firestore_datasource.dart';

class PrestamosRepositoryImpl implements PrestamosRepository {
  final _datasource = FirestoreDatasource();

  @override
  Stream<List<AssetLoan>> watchAll() => _datasource.watchAll();

  @override
  Future<void> add(AssetLoan loan) => _datasource.add(loan);

  @override
  Future<void> delete(String id) => _datasource.delete(id);

  @override
  Future<void> markAsReturned(String id, String returnSignatureBase64) =>
      _datasource.markAsReturned(id, returnSignatureBase64);

  @override
  Future<void> markExpirationEmailSent(String id) =>
      _datasource.markExpirationEmailSent(id);

  @override
  Future<void> markCreationEmailSent(String id) =>
      _datasource.markCreationEmailSent(id);
}
