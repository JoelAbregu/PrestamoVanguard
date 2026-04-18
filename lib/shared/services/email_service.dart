import 'dart:io';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import '../../features/prestamos/domain/entities/asset_loan.dart';

class EmailService {
  static Future<void> sendActaPdf(
    AssetLoan loan,
    File pdfFile,
    String smtpEmail,
    String smtpPassword,
  ) async {
    final hasUserEmail = loan.userEmail != null && loan.userEmail!.isNotEmpty;
    final smtpServer = gmail(smtpEmail, smtpPassword);

    final isReturn = loan.status == AssetStatus.returned;
    final subject = isReturn
        ? 'Confirmación de Devolución de Préstamo TI - ${loan.userName}'
        : 'Registro de Préstamo de Equipo TI - ${loan.userName}';

    final actionText = isReturn
        ? 'Se ha registrado correctamente la devolución de tu préstamo del equipo'
        : 'Se completó el registro de tu PRESTAMO del equipo';

    final htmlBody = '''
<div style="font-family: 'Inter', 'Segoe UI', Arial, sans-serif; background-color:#f3f6f9; padding:40px 0;">
  <div style="max-width:620px; margin:0 auto; background:#ffffff; border-radius:16px; overflow:hidden; box-shadow:0 8px 24px rgba(0,0,0,0.06);">

    <!-- Header -->
    <div style="background: linear-gradient(135deg, #1A2530, #2C3E50); padding:35px 25px; text-align:center;">
      <h2 style="color:#ffffff; margin:0; font-size: 24px; font-weight:700; letter-spacing: 0.5px;">SISTEMA DE PRÉSTAMOS TI</h2>
      <p style="color:#a8b8d0; margin-top: 8px; font-size: 15px; text-transform: uppercase; letter-spacing: 1.5px;">${isReturn ? 'Devolución Procesada' : 'Nuevo Préstamo Activo'}</p>
    </div>

    <!-- Body -->
    <div style="padding:40px 30px;">
      <p style="font-size:17px; color:#2C3E50; margin-bottom: 25px;">Hola <b>${loan.userName}</b>,</p>

      <p style="font-size:16px; line-height:1.7; color:#505f70;">
        $actionText 
        <strong style="color: #2C3E50; font-weight: 700;">${loan.assetType.label}</strong>.
      </p>

      <div style="background:#f8fafc; border: 1px solid #e2e8f0; padding:20px; border-radius:12px; margin:30px 0;">
        <p style="margin:0 0 10px 0; font-size:15px; color:#64748b; text-transform: uppercase; letter-spacing: 1px; font-weight: 600;">Detalles del Equipo</p>
        <p style="margin:0 0 8px 0; font-size:16px; color:#1e293b;">
          <b>Categoría:</b> ${loan.assetType.label}
        </p>
        <p style="margin:0; font-size:16px; color:#1e293b;">
          <b>Serie Registrada:</b> <span style="font-family: monospace; background: #e2e8f0; padding: 2px 6px; border-radius: 4px;">${loan.assetCodigo ?? 'N/A'}</span>
        </p>
      </div>

      <p style="font-size:16px; line-height:1.7; color:#505f70; margin-top: 25px;">
        Hemos adjuntado tu acta en formato PDF para el registro legal del control de activos. Por favor, conservalo para el historial.
      </p>
    </div>

    <!-- Footer -->
    <div style="background: #f8fafc; padding:25px; text-align:center; border-top:1px solid #e2e8f0;">
      <p style="font-size:14px; color:#64748b; margin:0;">
        <b>Atención de Soporte Técnico - TI Vanguard Perú</b><br>
        Este mensaje fue generado automáticamente.
      </p>
    </div>

  </div>
</div>
''';

    final message = Message()
      ..from = Address(smtpEmail, 'Sistema Vanguard')
      ..ccRecipients.add('finnes.abregu@vanguardfresh.pe')
      ..ccRecipients.add('abregumanriquef@gmail.com')
      ..subject = subject
      ..html = htmlBody
      ..attachments.add(FileAttachment(pdfFile));

    if (hasUserEmail) {
      message.recipients.add(loan.userEmail!);
    } else {
      message.recipients.add('finnes.abregu@vanguardfresh.pe');
    }

    try {
      final sendReport = await send(message, smtpServer);
      print('Mensaje enviado: ${sendReport.toString()}');
    } on MailerException catch (e) {
      print('Mensaje no enviado. \n${e.toString()}');
      for (var p in e.problems) {
        print('Problema: ${p.code}: ${p.msg}');
      }
      throw e;
    }
  }

  static Future<void> sendExpirationEmail(
    AssetLoan loan,
    String smtpEmail,
    String smtpPassword,
  ) async {
    final hasUserEmail = loan.userEmail != null && loan.userEmail!.isNotEmpty;
    final smtpServer = gmail(smtpEmail, smtpPassword);

    final subject = '🔴 ALERTA: Préstamo de Equipo TI Vencido - ${loan.userName}';

    final htmlBody = '''
<div style="font-family: 'Inter', 'Segoe UI', Arial, sans-serif; background-color:#fdf2f2; padding:40px 0;">
  <div style="max-width:620px; margin:0 auto; background:#ffffff; border-radius:16px; overflow:hidden; box-shadow:0 8px 24px rgba(220,38,38,0.15);">

    <!-- Header -->
    <div style="background: linear-gradient(135deg, #DC2626, #991B1B); padding:35px 25px; text-align:center;">
      <h2 style="color:#ffffff; margin:0; font-size: 24px; font-weight:700; letter-spacing: 0.5px;">ALERTA DE PRÉSTAMO DE ACTIVO</h2>
      <p style="color:#fecaca; margin-top: 8px; font-size: 15px; text-transform: uppercase; letter-spacing: 1.5px;">Vencimiento del Plazo</p>
    </div>

    <!-- Body -->
    <div style="padding:40px 30px;">
      <p style="font-size:17px; color:#1e293b; margin-bottom: 25px;">Hola <b>${loan.userName}</b>,</p>

      <p style="font-size:16px; line-height:1.7; color:#475569;">
        Te notificamos formalmente que el <strong style="color: #DC2626;">plazo de préstamo</strong> del equipo 
        <strong style="color: #1e293b;">${loan.assetType.label}</strong> ha vencido.
      </p>

      <div style="background:#fef2f2; border: 1px solid #fca5a5; padding:20px; border-radius:12px; margin:30px 0; border-left: 5px solid #DC2626;">
        <p style="margin:0 0 10px 0; font-size:15px; color:#991b1b; text-transform: uppercase; letter-spacing: 1px; font-weight: 700;">Datos del Dispositivo Retenido</p>
        <p style="margin:0 0 8px 0; font-size:16px; color:#7f1d1d;">
          <b>Equipo:</b> ${loan.assetType.label}
        </p>
        <p style="margin:0; font-size:16px; color:#7f1d1d;">
          <b>Serie:</b> <span style="font-family: monospace; background: #fee2e2; padding: 2px 6px; border-radius: 4px;">${loan.assetCodigo ?? 'N/A'}</span>
        </p>
      </div>

      <p style="font-size:16px; line-height:1.7; color:#475569; margin-top: 25px;">
        Por favor apersonarse de **inmediato** al departamento de Soporte Técnico de TI para coordinar la devolución o extensión oficial mediante una nueva acta de préstamo para evitar recargos o acciones de aseguramiento.
      </p>
    </div>

    <!-- Footer -->
    <div style="background: #f8fafc; padding:25px; text-align:center; border-top:1px solid #e2e8f0;">
      <p style="font-size:14px; color:#64748b; margin:0;">
        <b>Atención de Soporte Técnico - TI Vanguard Perú</b><br>
        Este correo de alerta de préstamo es de carácter administrativo y fue ejecutado automáticamente.
      </p>
    </div>

  </div>
</div>
''';

    final message = Message()
      ..from = Address(smtpEmail, 'Sistema Vanguard')
      ..ccRecipients.add('finnes.abregu@vanguardfresh.pe')
      ..ccRecipients.add('abregumanriquef@gmail.com')
      ..subject = subject
      ..html = htmlBody;

    if (hasUserEmail) {
      message.recipients.add(loan.userEmail!);
    } else {
      message.recipients.add('finnes.abregu@vanguardfresh.pe');
    }

    try {
      final sendReport = await send(message, smtpServer);
      print('Mensaje de vencimiento enviado: ${sendReport.toString()}');
    } on MailerException catch (e) {
      print('Mensaje de vencimiento no enviado. \n${e.toString()}');
      throw e;
    }
  }
}

