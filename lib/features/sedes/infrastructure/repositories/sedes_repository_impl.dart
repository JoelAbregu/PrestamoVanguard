import '../../domain/entities/sede.dart';
import '../datasources/sedes_datasource.dart';

class SedesRepositoryImpl {
  final _ds = SedesDatasource();

  Stream<List<Sede>> watchAll() => _ds.watchAll();
  Future<void> add(Sede sede) => _ds.add(sede);
  Future<void> delete(String id) => _ds.delete(id);
}
