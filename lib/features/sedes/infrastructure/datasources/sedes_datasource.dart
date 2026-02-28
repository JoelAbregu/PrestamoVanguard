import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/sede.dart';

class SedesDatasource {
  final _col = FirebaseFirestore.instance.collection('sedes');

  Stream<List<Sede>> watchAll() {
    return _col
        .orderBy('nombre')
        .snapshots()
        .map((s) => s.docs.map((d) => Sede.fromMap(d.data())).toList());
  }

  Future<void> add(Sede sede) async {
    await _col.doc(sede.id).set(sede.toMap());
  }

  Future<void> delete(String id) async {
    await _col.doc(id).delete();
  }
}
