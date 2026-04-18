// Contrato abstracto del repositorio — define QUÉ se puede hacer, no CÓMO
import '../entities/asset_loan.dart';

abstract class PrestamosRepository {
  /// Stream de todos los préstamos en tiempo real
  Stream<List<AssetLoan>> watchAll();

  /// Agrega un nuevo préstamo
  Future<void> add(AssetLoan loan);

  /// Elimina un préstamo por ID
  Future<void> delete(String id);

  /// Marca un préstamo como devuelto
  Future<void> markAsReturned(String id, String returnSignatureBase64);

  /// Marca correo de vencimiento como enviado
  Future<void> markExpirationEmailSent(String id);

  /// Marca correo de creación como enviado
  Future<void> markCreationEmailSent(String id);
}
