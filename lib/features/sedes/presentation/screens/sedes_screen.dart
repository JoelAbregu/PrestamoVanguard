import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../infrastructure/repositories/sedes_repository_impl.dart';
import '../../domain/entities/sede.dart';

class SedesScreen extends StatelessWidget {
  const SedesScreen({super.key});

  static const _primary = Color(0xFF568BA4);
  static const _card = Color(0xFF1C2330);
  static const _bg = Color(0xFF0D1117);

  @override
  Widget build(BuildContext context) {
    final repo = SedesRepositoryImpl();
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Sedes'),
        backgroundColor: const Color(0xFF161B22),
      ),
      body: StreamBuilder<List<Sede>>(
        stream: repo.watchAll(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _primary),
            );
          }
          final items = snap.data ?? [];
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_city_outlined,
                    size: 64,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sin sedes registradas',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Toca + para agregar la primera sede',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.35),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final sede = items[i];
              return Dismissible(
                key: Key(sede.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                ),
                confirmDismiss: (_) async {
                  await repo.delete(sede.id).catchError((_) {});
                  return false;
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.location_city_outlined,
                          color: _primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sede.nombre,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            if (sede.direccion != null &&
                                sede.direccion!.isNotEmpty)
                              Text(
                                sede.direccion!,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        onPressed: () => _showAddDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva Sede'),
      ),
    );
  }

  void _showAddDialog(BuildContext context) {
    final nombreCtrl = TextEditingController();
    final dirCtrl = TextEditingController();
    String? errorNombre;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: const Color(0xFF1C2330),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Nueva Sede',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogField(
                ctrl: nombreCtrl,
                label: 'Nombre de la sede',
                icon: Icons.location_city_outlined,
                errorText: errorNombre,
                onChanged: (v) {
                  if (errorNombre != null && v.isNotEmpty) {
                    setS(() => errorNombre = null);
                  }
                },
              ),
              const SizedBox(height: 12),
              _dialogField(
                ctrl: dirCtrl,
                label: 'Dirección (opcional)',
                icon: Icons.place_outlined,
              ),
            ],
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
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              onPressed: () {
                if (nombreCtrl.text.trim().isEmpty) {
                  setS(() => errorNombre = 'Este campo es obligatorio');
                  return;
                }
                final sede = Sede(
                  id: const Uuid().v4(),
                  nombre: nombreCtrl.text.trim(),
                  direccion: dirCtrl.text.trim().isEmpty
                      ? null
                      : dirCtrl.text.trim(),
                );
                SedesRepositoryImpl().add(sede).catchError((_) {});
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dialogField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    String? errorText,
    void Function(String)? onChanged,
  }) {
    return TextField(
      controller: ctrl,
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: errorText != null
              ? Colors.redAccent
              : Colors.white.withValues(alpha: 0.6),
        ),
        errorText: errorText,
        errorStyle: const TextStyle(color: Colors.redAccent),
        prefixIcon: Icon(
          icon,
          color: errorText != null ? Colors.redAccent : _primary,
          size: 20,
        ),
        filled: true,
        fillColor: const Color(0xFF0D1117),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _primary),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.redAccent, width: 2),
        ),
      ),
    );
  }
}
