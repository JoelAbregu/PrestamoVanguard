import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prestamo/features/prestamos/infrastructure/repositories/prestamos_repository_impl.dart';
import 'package:signature/signature.dart';
import '../../domain/entities/asset_loan.dart';

import '../../../../shared/services/pdf_service.dart';
import '../../../../shared/services/email_service.dart';
import '../../../../shared/services/notification_service.dart';
import 'pdf_preview_screen.dart';

class LoanDetailScreen extends StatefulWidget {
  final AssetLoan loan;
  const LoanDetailScreen({super.key, required this.loan});

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  static const _primary = Color(0xFF568BA4);
  bool _isReturning = false;
  bool _isResendingEmail = false;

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
                if (loan.userEmail != null && loan.userEmail!.isNotEmpty)
                  _InfoRow(
                    label: 'Correo',
                    value: loan.userEmail!,
                  ),
                _InfoRow(
                  label: 'Tipo de activo',
                  value: '${loan.assetType.emoji} ${loan.assetType.label}',
                ),
                _InfoRow(
                  label: 'Serie',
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

            // ── Acta PDF ───────────────────────────────────────────
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PdfPreviewScreen(loan: widget.loan),
                  ),
                );
              },
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Ver Acta PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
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
            const SizedBox(height: 20),

            // ── Botón reenviar acta ────────────────────────────────
            if (!loan.creationEmailSent && loan.userEmail != null && loan.userEmail!.isNotEmpty) ...[
              OutlinedButton.icon(
                onPressed: _isResendingEmail
                    ? null
                    : () async {
                        setState(() => _isResendingEmail = true);
                        bool sent = false;
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          final smtpEmail = prefs.getString('userEmail');
                          final smtpPassword = prefs.getString('userPassword');
                          if (smtpEmail != null && smtpPassword != null) {
                            final pdfBytes = await PdfService.generateLoanActa(loan);
                            final tempDir = await getTemporaryDirectory();
                            final tempPath = '${tempDir.path}/Acta_Prestamo_${loan.userName.replaceAll(' ', '_')}.pdf';
                            final file = File(tempPath);
                            await file.writeAsBytes(pdfBytes);

                            await EmailService.sendActaPdf(loan, file, smtpEmail, smtpPassword);
                            await PrestamosRepositoryImpl().markCreationEmailSent(loan.id);
                            sent = true;
                          }
                        } catch (e) {
                          debugPrint('Red/Server Error en reintento acta: $e');
                        } finally {
                          if (mounted) {
                            setState(() => _isResendingEmail = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  sent ? 'Correo reenviado con éxito.' : 'Fallo de red al reenviar.',
                                  style: TextStyle(color: sent ? Colors.greenAccent : Colors.redAccent),
                                ),
                                backgroundColor: const Color(0xFF0F291E),
                              ),
                            );
                          }
                        }
                      },
                icon: _isResendingEmail
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.lightBlueAccent))
                    : const Icon(Icons.mark_email_read_outlined),
                label: Text(_isResendingEmail ? 'Reenviando...' : 'Reenviar Acta por Correo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.lightBlueAccent,
                  side: const BorderSide(color: Colors.lightBlueAccent),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // ── Botón registrar devolución ─────────────────────────
            if (status != AssetStatus.returned) ...[
              ElevatedButton.icon(
                onPressed: _isReturning
                    ? null
                    : () async {
                        final b64 = await _showReturnDialog(context);
                        if (b64 != null) {
                          setState(() => _isReturning = true);
                          await _confirmReturn(b64);
                        }
                      },
                icon: _isReturning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black54,
                        ),
                      )
                    : const Icon(Icons.assignment_return_outlined),
                label: Text(
                    _isReturning ? 'Procesando...' : 'Registrar Devolución'),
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

  String _daysRemaining(DateTime returnDate, AssetStatus status) {
    if (status == AssetStatus.returned) return 'Devuelto ✓';
    final diff = returnDate.difference(DateTime.now()).inDays;
    if (diff < 0) return '${diff.abs()} día(s) de retraso';
    if (diff == 0) return 'Vence hoy';
    return '$diff día(s) restantes';
  }

  Future<String?> _showReturnDialog(BuildContext context) async {
    final SignatureController sigController = SignatureController(
      penStrokeWidth: 2,
      penColor: Colors.black,
      exportBackgroundColor: Colors.transparent,
    );

    final b64Result = await showDialog<String>(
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
                    backgroundColor: Colors.white,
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
                    if (ctx.mounted) Navigator.pop(ctx, b64);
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
    return b64Result;
  }

  Future<void> _confirmReturn(String returnSignatureBase64) async {
    // Fire-and-forget: Firestore sincroniza en background
    PrestamosRepositoryImpl()
        .markAsReturned(widget.loan.id, returnSignatureBase64)
        .catchError((_) {});
    NotificationService().cancelNotification(widget.loan.id).catchError((_) {});

    // Crear la instancia del préstamo con estado de devolución para el PDF
    final returnedLoan = widget.loan.copyWith(
      returnedAt: DateTime.now(),
      status: AssetStatus.returned,
      returnSignatureBase64: returnSignatureBase64,
    );

    bool emailSent = false;
    // Enviar correo de devolución
    if (returnedLoan.userEmail != null && returnedLoan.userEmail!.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final smtpEmail = prefs.getString('userEmail');
        final smtpPassword = prefs.getString('userPassword');

        if (smtpEmail != null && smtpPassword != null) {
          final pdfBytes = await PdfService.generateLoanActa(returnedLoan);
          final tempDir = await getTemporaryDirectory();
          final tempPath =
              '${tempDir.path}/Acta_Devolucion_${returnedLoan.userName.replaceAll(' ', '_')}.pdf';
          final file = File(tempPath);
          await file.writeAsBytes(pdfBytes);

          await EmailService.sendActaPdf(
            returnedLoan,
            file,
            smtpEmail,
            smtpPassword,
          );
          emailSent = true;
        } else {
          debugPrint('No SMTP credentials found to send return email.');
        }
      } catch (e) {
        debugPrint('Error sending return email: $e');
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            emailSent
                ? 'Devolución de equipo registrada. Correo enviado.'
                : 'Devolución de equipo registrada. (Sin enviar correo)',
            style: const TextStyle(
              color: Colors.greenAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: const Color(0xFF0F291E), // Fondo verde oscuro
          duration: const Duration(seconds: 4),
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
      NotificationService().cancelNotification(widget.loan.id).catchError((_) {});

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

// ...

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
