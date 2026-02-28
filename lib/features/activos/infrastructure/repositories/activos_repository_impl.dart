import '../../domain/entities/asset_catalog.dart';
import '../datasources/activos_datasource.dart';

class ActivosRepositoryImpl {
  final _ds = ActivosDatasource();

  Stream<List<AssetCatalog>> watchAll() => _ds.watchAll();
  Future<void> add(AssetCatalog asset) => _ds.add(asset);
  Future<void> delete(String id) => _ds.delete(id);
}
