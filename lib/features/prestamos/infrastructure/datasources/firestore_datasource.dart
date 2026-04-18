// Datasource concreto que habla con Firestore
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../config/constants/app_constants.dart';
import '../../domain/entities/asset_loan.dart';
import '../mappers/asset_loan_mapper.dart';

class FirestoreDatasource {
  final _col = FirebaseFirestore.instance.collection(
    AppConstants.loansCollection,
  );

  Stream<List<AssetLoan>> watchAll() {
    return _col
        .orderBy('returnDate')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => AssetLoanMapper.fromMap(doc.data()))
              .toList(),
        );
  }

  Future<void> add(AssetLoan loan) async {
    await _col.doc(loan.id).set(AssetLoanMapper.toMap(loan));
  }

  Future<void> delete(String id) async {
    await _col.doc(id).delete();
  }

  Future<void> markAsReturned(String id, String returnSignatureBase64) async {
    await _col.doc(id).update({
      'status': AssetStatus.returned.name,
      'returnSignatureBase64': returnSignatureBase64,
      'returnedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> markExpirationEmailSent(String id) async {
    await _col.doc(id).update({
      'expirationEmailSent': true,
    });
  }

  Future<void> markCreationEmailSent(String id) async {
    await _col.doc(id).update({
      'creationEmailSent': true,
    });
  }
}
