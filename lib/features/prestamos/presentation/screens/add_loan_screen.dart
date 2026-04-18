import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../shared/services/email_service.dart';
import 'package:intl/intl.dart';
import 'package:signature/signature.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/asset_loan.dart';
import '../../infrastructure/repositories/prestamos_repository_impl.dart';

import '../../../../features/sedes/domain/entities/sede.dart';
import '../../../../features/sedes/infrastructure/repositories/sedes_repository_impl.dart';
import '../../../../features/activos/domain/entities/asset_catalog.dart';
import '../../../../features/activos/infrastructure/repositories/activos_repository_impl.dart';
import '../../../../shared/services/notification_service.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../shared/services/pdf_service.dart';
import 'dart:io';

class AddLoanScreen extends StatefulWidget {
  const AddLoanScreen({super.key});

  @override
  State<AddLoanScreen> createState() => _AddLoanScreenState();
}

class _AddLoanScreenState extends State<AddLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  final SignatureController _signatureController = SignatureController(
    penStrokeWidth: 2,
    penColor: Colors.black,
    exportBackgroundColor: Colors.transparent,
  );

  AssetType _selectedAssetType = AssetType.laptop;
  Sede? _selectedSede;
  List<Sede> _sedes = [];
  DateTime _deliveryDate = DateTime.now();
  DateTime _returnDate = DateTime.now().add(const Duration(days: 7));
  bool _isSaving = false;
  TextEditingController? _codeCtrl;
  List<AssetCatalog> _activos = [];

  static const _primary = Color(0xFF568BA4);
  static const _card = Color(0xFF1C2330);

  @override
  void initState() {
    super.initState();
    SedesRepositoryImpl().watchAll().first.then((sedes) {
      if (mounted) setState(() => _sedes = sedes);
    });
    ActivosRepositoryImpl().watchAll().first.then((activos) {
      if (mounted) setState(() => _activos = activos);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isReturn) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: isReturn ? _returnDate : _deliveryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _primary,
            surface: Color(0xFF1C2330),
          ),
        ),
        child: child!,
      ),
    );
    if (pickedDate != null) {
      TimeOfDay? pickedTime;
      if (isReturn) {
        if (!context.mounted) return;
        pickedTime = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(_returnDate),
          builder: (ctx, child) => Theme(
            data: Theme.of(ctx).copyWith(
              colorScheme: const ColorScheme.dark(
                primary: _primary,
                surface: Color(0xFF1C2330),
              ),
            ),
            child: child!,
          ),
        );
      }

      setState(() {
        if (isReturn) {
          if (pickedTime != null) {
            _returnDate = DateTime(
              pickedDate.year,
              pickedDate.month,
              pickedDate.day,
              pickedTime.hour,
              pickedTime.minute,
            );
          } else {
            _returnDate = DateTime(
              pickedDate.year,
              pickedDate.month,
              pickedDate.day,
              _returnDate.hour,
              _returnDate.minute,
            );
          }
        } else {
          _deliveryDate = pickedDate;
        }
      });
    }
  }

  Future<void> _saveLoan() async {
    if (!_formKey.currentState!.validate()) return;

    if (_signatureController.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, añade una firma de entrega.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    if (_activos.isEmpty || _sedes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe existir al menos 1 sede y 1 equipo registrado.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final codigo = _codeCtrl?.text.trim() ?? '';
    if (codigo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, ingresa la serie del equipo.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    if (_selectedSede == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecciona una sede.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final exists = _activos.any(
        (a) => a.codigo.toLowerCase() == codigo.toLowerCase(),
      );
      if (!exists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'El activo no existe. Presiona el botón + para crearlo.',
              ),
              backgroundColor: Colors.orangeAccent,
            ),
          );
          setState(() => _isSaving = false);
        }
        return;
      }

      final signatureBytes = await _signatureController.toPngBytes();
      String? deliverySignatureBase64;
      if (signatureBytes != null) {
        deliverySignatureBase64 = base64Encode(signatureBytes);
      }

      final loan = AssetLoan(
        id: const Uuid().v4(),
        userName: _nameController.text.trim(),
        assetType: _selectedAssetType,
        assetDescription: '',
        deliveryDate: _deliveryDate,
        returnDate: _returnDate,
        deliverySignatureBase64: deliverySignatureBase64,
        sedeId: _selectedSede?.id,
        sedeNombre: _selectedSede?.nombre,
        assetCodigo: codigo,
        assetTipo: _selectedAssetType.name,
        userEmail: _emailController.text.trim().isNotEmpty
            ? _emailController.text.trim()
            : null,
      );

      PrestamosRepositoryImpl().add(loan).catchError((e) {
        debugPrint('Firestore sync error: $e');
      });
      NotificationService().scheduleNotification(loan).catchError((_) => false);

      bool emailSent = false;
      if (loan.userEmail != null && loan.userEmail!.isNotEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final smtpEmail = prefs.getString('userEmail');
          final smtpPassword = prefs.getString('userPassword');

          if (smtpEmail != null && smtpPassword != null) {
            final pdfBytes = await PdfService.generateLoanActa(loan);
            final tempDir = await getTemporaryDirectory();
            final tempPath =
                '${tempDir.path}/Acta_Prestamo_${loan.userName.replaceAll(' ', '_')}.pdf';
            final file = File(tempPath);
            await file.writeAsBytes(pdfBytes);

            await EmailService.sendActaPdf(loan, file, smtpEmail, smtpPassword);
            emailSent = true;
            await PrestamosRepositoryImpl().markCreationEmailSent(loan.id);
          } else {
            debugPrint('No SMTP credentials found to send email.');
          }
        } catch (e) {
          debugPrint('Error sending email: $e');
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (emailSent
                      ? 'Registro completado. Correo enviado.'
                      : 'Registro completado. (Sin enviar correo)'),
              style: const TextStyle(
                color: Colors.greenAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: const Color(0xFF0F291E),
            duration: const Duration(seconds: 4),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al preparar el registro: $e'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy');
    final fmtReturn = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo Préstamo de Activo')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Usuario ────────────────────────────────────────────
              _SectionLabel(label: 'Datos del usuario'),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Nombre del usuario',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Campo requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Correo Electrónico (Para envío de acta)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Campo requerido';
                  if (!v.contains('@')) return 'Correo no válido';
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ── Activo ─────────────────────────────────────────────
              _SectionLabel(label: 'Datos del equipo'),
              const SizedBox(height: 12),

              // Buscador de serie
              Row(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) =>
                          Autocomplete<AssetCatalog>(
                            displayStringForOption: (option) => option.codigo,
                            optionsBuilder: (textEditingValue) {
                              if (textEditingValue.text.isEmpty) {
                                return _activos.take(5);
                              }
                              final query = textEditingValue.text.toLowerCase();
                              return _activos.where(
                                (a) => a.codigo.toLowerCase().contains(query),
                              );
                            },
                            onSelected: (option) {
                              final t = option.tipo.toLowerCase();
                              AssetType? found;
                              if (t.contains('laptop') &&
                                  !t.contains('cargador') &&
                                  !t.contains('soporte')) {
                                found = AssetType.laptop;
                              } else if (t.contains('cargador') &&
                                  t.contains('laptop')) {
                                found = AssetType.laptopCharger;
                              } else if (t.contains('cargador') &&
                                  t.contains('celular')) {
                                found = AssetType.phoneCharger;
                              } else if (t.contains('celular')) {
                                found = AssetType.smartphone;
                              } else if (t.contains('cpu') ||
                                  t.contains('pc')) {
                                found = AssetType.cpu;
                              } else if (t.contains('red') &&
                                  t.contains('cable')) {
                                found = AssetType.networkCable;
                              } else if (t.contains('mouse') ||
                                  t.contains('raton')) {
                                found = AssetType.mouse;
                              } else if (t.contains('teclado')) {
                                found = AssetType.keyboard;
                              } else if (t.contains('soporte') &&
                                  t.contains('laptop')) {
                                found = AssetType.laptopStand;
                              } else {
                                found = AssetType.other;
                              }
                              setState(() => _selectedAssetType = found!);
                            },
                            fieldViewBuilder: (ctx, ctrl, focus, submit) {
                              _codeCtrl = ctrl;
                              return TextFormField(
                                controller: ctrl,
                                focusNode: focus,
                                style: const TextStyle(color: Colors.white),
                                decoration: const InputDecoration(
                                  labelText: 'Buscar serie',
                                  prefixIcon: Icon(
                                    Icons.search,
                                    color: _primary,
                                  ),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Campo requerido'
                                    : null,
                              );
                            },
                            optionsViewBuilder: (context, onSelected, options) {
                              return Align(
                                alignment: Alignment.topLeft,
                                child: Material(
                                  color: _card,
                                  elevation: 4,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(
                                      color: Color(0xFF30363D),
                                    ),
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxHeight: 200,
                                      maxWidth: constraints.maxWidth,
                                    ),
                                    child: ListView.builder(
                                      padding: EdgeInsets.zero,
                                      shrinkWrap: true,
                                      itemCount: options.length,
                                      itemBuilder: (context, index) {
                                        final AssetCatalog option = options
                                            .elementAt(index);
                                        return ListTile(
                                          title: Text(
                                            option.codigo,
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                          subtitle: Text(
                                            option.tipo,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.5,
                                              ),
                                            ),
                                          ),
                                          onTap: () => onSelected(option),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: _primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      onPressed: () => _showAddAssetDialog(context),
                      icon: const Icon(Icons.add, color: _primary),
                      tooltip: 'Crear nuevo equipo',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Sede ───────────────────────────────────────────────
              _SectionLabel(label: 'Sede'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF30363D)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Sede?>(
                    value: _selectedSede,
                    isExpanded: true,
                    dropdownColor: _card,
                    hint: const Row(
                      children: [
                        Icon(
                          Icons.location_city_outlined,
                          size: 18,
                          color: Color(0xFF568BA4),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Sin sede asignada',
                          style: TextStyle(color: Color(0xFF8B949E)),
                        ),
                      ],
                    ),
                    icon: const Icon(Icons.expand_more, color: _primary),
                    items: [
                      const DropdownMenuItem<Sede?>(
                        value: null,
                        child: Text(
                          'Sin sede',
                          style: TextStyle(color: Color(0xFF8B949E)),
                        ),
                      ),
                      ..._sedes.map(
                        (sede) => DropdownMenuItem<Sede?>(
                          value: sede,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_city_outlined,
                                size: 16,
                                color: _primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                sede.nombre,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedSede = v),
                  ),
                ),
              ),
              if (_sedes.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'No hay sedes registradas. Agrégalas desde el menú Sedes.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 11,
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // ── Fechas ─────────────────────────────────────────────
              _SectionLabel(label: 'Fechas'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      label: 'Fecha de entrega',
                      value: fmt.format(_deliveryDate),
                      icon: Icons.calendar_today_outlined,
                      onTap: () => _pickDate(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateField(
                      label: 'Fecha y Hora de devolución',
                      value: fmtReturn.format(_returnDate),
                      icon: Icons.event_available_outlined,
                      onTap: () => _pickDate(true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // ── Firma de entrega ───────────────────────────────────
              _SectionLabel(label: 'Firma de entrega'),
              const SizedBox(height: 12),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF30363D),
                    width: 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Signature(
                    controller: _signatureController,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    _signatureController.clear();
                  },
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Limpiar firma'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // ── Botón guardar ──────────────────────────────────────
              ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveLoan,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.inventory_2_outlined),
                label: Text(_isSaving ? 'Guardando...' : 'Registrar Préstamo'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddAssetDialog(BuildContext context) {
    final codigoCtrl = TextEditingController();
    String? errorCodigo;
    String tipoSeleccionado = 'Laptop';
    final tipos = [
      'Laptop',
      'Celular',
      'CPU',
      'Cargador de Laptop',
      'Cargador de Celular',
      'Cable de Red',
      'Mouse',
      'Teclado',
      'Soporte de Laptop',
      'Otro',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: const Color(0xFF1C2330),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Nuevo Equipo',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codigoCtrl,
                  onChanged: (v) {
                    if (errorCodigo != null && v.isNotEmpty) {
                      setS(() => errorCodigo = null);
                    }
                  },
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Serie',
                    labelStyle: TextStyle(
                      color: errorCodigo != null
                          ? Colors.redAccent
                          : Colors.white.withValues(alpha: 0.6),
                    ),
                    errorText: errorCodigo,
                    errorStyle: const TextStyle(color: Colors.redAccent),
                    prefixIcon: Icon(
                      Icons.qr_code,
                      color: errorCodigo != null
                          ? Colors.redAccent
                          : const Color(0xFF568BA4),
                      size: 20,
                    ),
                    filled: true,
                    fillColor: const Color(0xFF0D1117),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: const Color(0xFF568BA4),
                      ),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Colors.redAccent),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Colors.redAccent,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Tipo dropdown
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1117),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: tipoSeleccionado,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF1C2330),
                      style: const TextStyle(color: Colors.white),
                      items: tipos
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                      onChanged: (v) => setS(() => tipoSeleccionado = v!),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancelar',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF568BA4),
              ),
              onPressed: () {
                if (codigoCtrl.text.trim().isEmpty) {
                  setS(() => errorCodigo = 'Este campo es obligatorio');
                  return;
                }
                final asset = AssetCatalog(
                  id: const Uuid().v4(),
                  tipo: tipoSeleccionado,
                  codigo: codigoCtrl.text.trim(),
                );
                ActivosRepositoryImpl().add(asset).catchError((_) {});

                // Set it in the field if successfully created
                if (mounted) {
                  setState(() {
                    if (_codeCtrl != null) {
                      _codeCtrl!.text = asset.codigo;
                    }

                    final t = asset.tipo.toLowerCase();
                    AssetType found;
                    if (t.contains('laptop') &&
                        !t.contains('cargador') &&
                        !t.contains('soporte')) {
                      found = AssetType.laptop;
                    } else if (t.contains('cargador') && t.contains('laptop')) {
                      found = AssetType.laptopCharger;
                    } else if (t.contains('cargador') &&
                        t.contains('celular')) {
                      found = AssetType.phoneCharger;
                    } else if (t.contains('celular')) {
                      found = AssetType.smartphone;
                    } else if (t.contains('cpu') || t.contains('pc')) {
                      found = AssetType.cpu;
                    } else if (t.contains('red') && t.contains('cable')) {
                      found = AssetType.networkCable;
                    } else if (t.contains('mouse') || t.contains('raton')) {
                      found = AssetType.mouse;
                    } else if (t.contains('teclado')) {
                      found = AssetType.keyboard;
                    } else if (t.contains('soporte') && t.contains('laptop')) {
                      found = AssetType.laptopStand;
                    } else {
                      found = AssetType.other;
                    }
                    _selectedAssetType = found;
                  });
                }

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Activo ${asset.codigo} creado y seleccionado.',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              child: const Text('Crear y Usar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Color(0xFF8B949E),
        letterSpacing: 1.5,
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _DateField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2330),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF30363D)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF8B949E)),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(icon, size: 15, color: const Color(0xFF568BA4)),
                const SizedBox(width: 6),
                Text(
                  value,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
