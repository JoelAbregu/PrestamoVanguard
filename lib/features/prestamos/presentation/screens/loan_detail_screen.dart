import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:prestamo/features/prestamos/infrastructure/repositories/prestamos_repository_impl.dart';
import 'package:signature/signature.dart';
import '../../domain/entities/asset_loan.dart';
import '../../../../shared/services/notification_service.dart';

class LoanDetailScreen extends StatefulWidget {
  final AssetLoan loan;
  const LoanDetailScreen({super.key, required this.loan});

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  static const _primary = Color(0xFF568BA4);

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy');
    final fmtReturn = DateFormat('dd/MM/yyyy HH:mm');
    final loan = widget.loan;
    final status = loan.computedStatus;

    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    switch (status) {
      case AssetStatus.returned:
        statusColor = Colors.greenAccent;
        statusLabel = 'Devuelto';
        statusIcon = Icons.check_circle;
        break;
      case AssetStatus.overdue:
        statusColor = Colors.orangeAccent;
        statusLabel = 'Vencido';
        statusIcon = Icons.warning_amber_rounded;
        break;
      default:
        statusColor = _primary;
        statusLabel = 'Activo';
        statusIcon = Icons.timelapse_rounded;
    }

    Uint8List? deliverySignatureBytes;
    if (loan.deliverySignatureBase64 != null &&
        loan.deliverySignatureBase64!.isNotEmpty) {
      deliverySignatureBytes = base64Decode(loan.deliverySignatureBase64!);
    }

    Uint8List? returnSignatureBytes;
    if (loan.returnSignatureBase64 != null &&
        loan.returnSignatureBase64!.isNotEmpty) {
      returnSignatureBytes = base64Decode(loan.returnSignatureBase64!);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${loan.assetType.emoji} ${loan.userName}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Eliminar',
            onPressed: () => _deleteLoan(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Badge de estado ────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(statusIcon, color: statusColor),
                  const SizedBox(width: 8),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Info del activo ────────────────────────────────────
            _InfoCard(
              children: [
                _InfoRow(
                  label: 'Usuario',
                  value: loan.userName,
                  valueColor: Colors.white,
                ),
                _InfoRow(
                  label: 'Tipo de activo',
                  value: '${loan.assetType.emoji} ${loan.assetType.label}',
                ),
                _InfoRow(
                  label: 'Código',
                  value: loan.assetCodigo ?? loan.assetDescription,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Fechas ─────────────────────────────────────────────
            _InfoCard(
              children: [
                _InfoRow(
                  label: 'Fecha de entrega',
                  value: fmt.format(loan.deliveryDate),
                ),
                _InfoRow(
                  label: 'Fecha de devolución',
                  value: fmtReturn.format(loan.returnDate),
                  valueColor: status == AssetStatus.overdue
                      ? Colors.orangeAccent
                      : null,
                ),
                _InfoRow(
                  label: 'Estado',
                  value: _daysRemaining(loan.returnDate, status),
                  valueColor: status == AssetStatus.overdue
                      ? Colors.orangeAccent
                      : status == AssetStatus.returned
                      ? Colors.greenAccent
                      : _primary,
                ),
                if (loan.returnedAt != null)
                  _InfoRow(
                    label: 'Fecha de retorno',
                    value: fmtReturn.format(loan.returnedAt!),
                    valueColor: Colors.greenAccent,
                  ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Firma de entrega ───────────────────────────────────
            _sectionLabel('Firma de entrega'),
            const SizedBox(height: 10),
            _SignatureDisplay(
              bytes: deliverySignatureBytes,
              emptyText: 'Sin firma de entrega',
            ),
            const SizedBox(height: 20),

            // ── Firma de devolución (si existe) ────────────────────
            if (returnSignatureBytes != null) ...[
              _sectionLabel('Firma de devolución'),
              const SizedBox(height: 10),
              _SignatureDisplay(bytes: returnSignatureBytes, emptyText: ''),
              const SizedBox(height: 20),
            ],

            // ── Botón registrar devolución ─────────────────────────
            if (status != AssetStatus.returned) ...[
              ElevatedButton.icon(
                onPressed: () => _showReturnDialog(context),
                icon: const Icon(Icons.assignment_return_outlined),
                label: const Text('Registrar Devolución'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            OutlinedButton.icon(
              onPressed: () => _deleteLoan(),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eliminar Registro'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Colors.white.withValues(alpha: 0.4),
        letterSpacing: 1.5,
      ),
    );
  }

  String _daysRemaining(DateTime returnDate, AssetStatus status) {
    if (status == AssetStatus.returned) return 'Devuelto ✓';
    final diff = returnDate.difference(DateTime.now()).inDays;
    if (diff < 0) return '${diff.abs()} día(s) de retraso';
    if (diff == 0) return 'Vence hoy';
    return '$diff día(s) restantes';
  }

  Future<void> _showReturnDialog(BuildContext context) async {
    final SignatureController sigController = SignatureController(
      penStrokeWidth: 2,
      penColor: Colors.white,
      exportBackgroundColor: Colors.transparent,
    );

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF1C2330),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Firma de Devolución',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'El receptor debe firmar para confirmar la devolución.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: const Color(0xFF0D1117),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Signature(
                    controller: sigController,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        sigController.clear();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Limpiar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white54,
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (sigController.isEmpty) {
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Por favor, agrega una firma.'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }
                    final bytes = await sigController.toPngBytes();
                    if (bytes == null) return;
                    final b64 = base64Encode(bytes);
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _confirmReturn(b64);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Confirmar Devolución'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.greenAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    sigController.dispose();
  }

  Future<void> _confirmReturn(String returnSignatureBase64) async {
    // Fire-and-forget: Firestore sincroniza en background
    PrestamosRepositoryImpl()
        .markAsReturned(widget.loan.id, returnSignatureBase64)
        .catchError((_) {});
    NotificationService().cancelNotification(widget.loan.id).catchError((_) {});

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Devolución registrada correctamente'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  Future<void> _deleteLoan() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C2330),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Eliminar Registro',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          '¿Eliminar el préstamo de ${widget.loan.userName}? Esta acción no se puede deshacer.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      // Fire-and-forget: igual que el guardado, Firestore sincroniza en background
      PrestamosRepositoryImpl().delete(widget.loan.id).catchError((_) {});
      NotificationService()
          .cancelNotification(widget.loan.id)
          .catchError((_) {});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🗑️ Préstamo eliminado'),
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pop(context);
      }
    }
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

class _SignatureDisplay extends StatelessWidget {
  final Uint8List? bytes;
  final String emptyText;
  const _SignatureDisplay({required this.bytes, required this.emptyText});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: const Color(0xFF1C2330),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: bytes != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(bytes!, fit: BoxFit.contain),
            )
          : Center(
              child: Text(
                emptyText,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
              ),
            ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final List<Widget> children;
  const _InfoCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2330),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(children: children),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 14,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor ?? Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
