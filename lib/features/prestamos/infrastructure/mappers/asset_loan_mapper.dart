import '../../domain/entities/asset_loan.dart';

/// Mapper que convierte entre [AssetLoan] y Firestore.
/// Delega al propio entity que ya tiene toMap/fromMap.
class AssetLoanMapper {
  static Map<String, dynamic> toMap(AssetLoan loan) => loan.toMap();
  static AssetLoan fromMap(Map<String, dynamic> map) => AssetLoan.fromMap(map);
}
