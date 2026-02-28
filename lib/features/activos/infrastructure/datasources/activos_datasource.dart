import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/asset_catalog.dart';

class ActivosDatasource {
  final _col = FirebaseFirestore.instance.collection('activos');

  Stream<List<AssetCatalog>> watchAll() {
    return _col
        .orderBy('codigo')
        .snapshots()
        .map((s) => s.docs.map((d) => AssetCatalog.fromMap(d.data())).toList());
  }

  Future<void> add(AssetCatalog asset) async {
    await _col.doc(asset.id).set(asset.toMap());
  }

  Future<void> delete(String id) async {
    await _col.doc(id).delete();
  }
}
