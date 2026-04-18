import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../features/prestamos/domain/entities/asset_loan.dart';

class PdfService {
  static Future<Uint8List> generateLoanActa(AssetLoan loan) async {
    final pdf = pw.Document();

    final logoImage = pw.MemoryImage(
      (await rootBundle.load('assets/logo_pdf.png')).buffer.asUint8List(),
    );

    Uint8List? deliverySigUrl;
    if (loan.deliverySignatureBase64 != null &&
        loan.deliverySignatureBase64!.isNotEmpty) {
      deliverySigUrl = base64Decode(loan.deliverySignatureBase64!);
    }

    Uint8List? returnSigUrl;
    if (loan.returnSignatureBase64 != null &&
        loan.returnSignatureBase64!.isNotEmpty) {
      returnSigUrl = base64Decode(loan.returnSignatureBase64!);
    }

    final headerText = pw.TextStyle(
      fontWeight: pw.FontWeight.bold,
      fontSize: 10,
    );
    final normalText = const pw.TextStyle(fontSize: 10);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.bottomCenter,
            margin: const pw.EdgeInsets.only(top: 20),
            child: pw.Text(
              'Prohibida su copia total o parcial de este documento sin la autorización de Vanguard',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          );
        },
        build: (context) {
          return [
            // Head Table
            pw.Table(
              border: pw.TableBorder.all(width: 1),
              columnWidths: {
                0: const pw.FlexColumnWidth(2),
                1: const pw.FlexColumnWidth(4),
                2: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  children: [
                    // Column 1: Logo
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      alignment: pw.Alignment.center,
                      height: 80,
                      child: pw.Image(
                        logoImage,
                        width: 60,
                        height: 60,
                        fit: pw.BoxFit.contain,
                      ),
                    ),
                    // Column 2: Titles
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Center(
                            child: pw.Text(
                              'ACTA DE PRÉSTAMO DE ACTIVOS DE TI',
                              style: headerText,
                            ),
                          ),
                          pw.Divider(thickness: 1),
                          pw.Text('Documento: Registro', style: headerText),
                          pw.Divider(thickness: 1),
                          pw.Text(
                            'Elaborado por: Administrador de Infraestructura de TI',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                          pw.Text(
                            'Revisado por: Jefatura de TI',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                          pw.Text(
                            'Aprobado por: Gerente Corporativo de Operaciones I.',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                    // Column 3: Codes
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Código: LOV-TI-RE-01',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                          pw.Divider(thickness: 1),
                          pw.Text(
                            'Versión: 01',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                          pw.Divider(thickness: 1),
                          pw.Text(
                            'Fecha: 04/07/2022',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                          pw.Divider(thickness: 1),
                          pw.Text(
                            'Página 1 de 1',
                            style: pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),

            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Text('FECHA: ', style: headerText),
                pw.Text(
                  DateFormat('dd-MM-yyyy').format(loan.deliveryDate),
                  style: headerText,
                ),
              ],
            ),
            pw.SizedBox(height: 10),

            // Info rows
            _infoRow('EMPRESA', 'VANGUARD PERÚ S.A.C.', headerText, normalText),
            _infoRow(
              'SEDE DE TRABAJO',
              loan.sedeNombre ?? 'Sede Principal',
              headerText,
              normalText,
            ),
            _infoRow('USUARIO', loan.userName, headerText, normalText),

            pw.Text(
              'Por medio de la presente acta, la EMPRESA, por intermedio de su GESTOR, hace entrega en calidad de PRÉSTAMO de los EQUIPOS con sus respectivos accesorios detallados líneas abajo al USUARIO para desarrollar exclusivamente sus actividades designadas.',
              style: normalText,
              textAlign: pw.TextAlign.justify,
            ),
            pw.SizedBox(height: 10),

            pw.Text('Los Equipos Incluyen:', style: headerText),
            pw.SizedBox(height: 5),

            // Equipment Table
            pw.Table(
              border: pw.TableBorder.all(width: 1),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.5),
                4: const pw.FlexColumnWidth(1.5),
                5: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'EQUIPO(S)',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'ACCESORIOS',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'CONDICION',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'VIGENCIA',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'FECHA VIGENCIA',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'OBSERVACION',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        '${loan.assetType.label}, ${loan.assetCodigo ?? "S/N"} - ${loan.assetDescription}',
                        style: pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text('-', style: pw.TextStyle(fontSize: 8)),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'Normal',
                          style: pw.TextStyle(fontSize: 8),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          'Temporal',
                          style: pw.TextStyle(fontSize: 8),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Center(
                        child: pw.Text(
                          DateFormat('dd-MM-yyyy').format(loan.returnDate),
                          style: pw.TextStyle(fontSize: 8),
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text('-', style: pw.TextStyle(fontSize: 8)),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),

            pw.Text(
              'Las computadoras portátiles y equipos son propiedad de la empresa. El monto por reposición para el EQUIPO se consultará al área de TI, el mismo que será asumido en su totalidad por el USUARIO en caso de daño, pérdida o robo en cualquiera de sus modalidades previstas dentro o fuera de las instalaciones de la EMPRESA de acuerdo con lo mencionado en las políticas de gestión de activos de la empresa.\n\nPor tanto, EL USUARIO se obliga a usar de manera responsable las condiciones de trabajo que le está entregando en este acto. De comprobarse el uso de estos sin sustento debido, diligencia debida y/o con mala fe por parte de EL USUARIO, entonces AUTORIZA a LA EMPRESA a realizar los descuentos pertinentes sobre sus remuneraciones, beneficios sociales y liquidación al cese hasta reponer el valor total de la condición y/o condiciones de trabajo que se le hace entrega en este acto.',
              style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic),
              textAlign: pw.TextAlign.justify,
            ),
            pw.SizedBox(height: 50),

            // Signatures (Delivery and Return in the same document level)
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  children: [
                    pw.Container(
                      width: 150,
                      height: 60,
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(bottom: pw.BorderSide(width: 1)),
                      ),
                      child: deliverySigUrl != null
                          ? pw.Image(
                              pw.MemoryImage(deliverySigUrl),
                              fit: pw.BoxFit.contain,
                            )
                          : pw.SizedBox(),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      loan.userName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'USUARIO (PRÉSTAMO)',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Container(
                      width: 150,
                      height: 60,
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(bottom: pw.BorderSide(width: 1)),
                      ),
                      child: returnSigUrl != null
                          ? pw.Image(
                              pw.MemoryImage(returnSigUrl),
                              fit: pw.BoxFit.contain,
                            )
                          : pw.SizedBox(),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      loan.userName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'USUARIO (DEVOLUCIÓN)',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (loan.returnedAt != null) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Devuelto: ${DateFormat('dd-MM-yyyy').format(loan.returnedAt!)}',
                        style: pw.TextStyle(fontSize: 8),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _infoRow(
    String label,
    String value,
    pw.TextStyle labelStyle,
    pw.TextStyle valueStyle,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.SizedBox(width: 120, child: pw.Text(label, style: labelStyle)),
          pw.Expanded(child: pw.Text(value.toUpperCase(), style: valueStyle)),
        ],
      ),
    );
  }
}
