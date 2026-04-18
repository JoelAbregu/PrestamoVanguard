import 'dart:io';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/asset_loan.dart';
import '../../../../shared/services/pdf_service.dart';

class PdfPreviewScreen extends StatelessWidget {
  final AssetLoan loan;

  const PdfPreviewScreen({super.key, required this.loan});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Acta de Préstamo PDF'),
        backgroundColor: const Color(0xFF161B22),
      ),
      body: PdfPreview(
        build: (format) => PdfService.generateLoanActa(loan),
        allowSharing: true,
        allowPrinting: true,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        pdfFileName: 'Acta_Prestamo_${loan.userName.replaceAll(' ', '_')}.pdf',
        actions: [
          PdfPreviewAction(
            icon: const Icon(Icons.download),
            onPressed: (context, build, pageFormat) async {
              try {
                final bytes = await build(pageFormat);
                Directory? dir;

                if (Platform.isAndroid) {
                  // Request storage permission
                  var status = await Permission.storage.request();
                  if (!status.isGranted) {
                    // Si usamos Android 13+, photos/videos es separado, storage a veces es denegado.
                    // Probamos directorio de descargas publico directamente.
                  }
                  dir = Directory('/storage/emulated/0/Download');
                } else if (Platform.isWindows) {
                  dir = await getDownloadsDirectory();
                } else {
                  dir = await getApplicationDocumentsDirectory();
                }

                if (dir != null) {
                  final String fileName =
                      'Acta_Prestamo_${loan.userName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
                  final String savePath = '${dir.path}/$fileName';
                  final File file = File(savePath);
                  await file.writeAsBytes(bytes);

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('PDF guardado en Descargas:\n$fileName'),
                        backgroundColor: Colors.green,
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  }
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error al guardar: $e'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
