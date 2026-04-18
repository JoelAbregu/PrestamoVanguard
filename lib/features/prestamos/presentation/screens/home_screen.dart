import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../../../../config/router/app_router.dart';
import '../../domain/entities/asset_loan.dart';
import '../../infrastructure/repositories/prestamos_repository_impl.dart';
import '../../../../shared/services/notification_service.dart';
import '../../../../shared/services/pdf_service.dart';
import '../../../../features/activos/presentation/screens/activos_screen.dart';
import '../../../../features/sedes/presentation/screens/sedes_screen.dart';
import 'add_loan_screen.dart';
import 'loan_detail_screen.dart';
import 'search_screen.dart';
import '../../../../shared/services/email_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static bool _alarmsSynced = false;
  final Set<String> _processingExpirations = {};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Refrescar la pantalla cada minuto para actualizar automáticamente "Vencidos"
    _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkExpirations(List<AssetLoan> loans) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final smtpEmail = prefs.getString('userEmail');
      final smtpPassword = prefs.getString('userPassword');

      // 1. Sincronizar alarmas del dispositivo de acuerdo a la BD actual (solo 1 vez por sesión)
      if (!_alarmsSynced) {
        _alarmsSynced = true;
        try {
          await NotificationService().cancelAll();
          for (final loan in loans) {
            if (loan.computedStatus == AssetStatus.active) {
               NotificationService().scheduleNotification(loan).catchError((_) => false);
            }
          }
        } catch (e) {
          debugPrint('Error en sync notificaciones: $e');
        }
      }

      // 2. Revisar envío de correos vencidos
      if (smtpEmail == null || smtpPassword == null) return;

      for (final loan in loans) {
        if (loan.computedStatus == AssetStatus.overdue && !loan.expirationEmailSent) {
          if (_processingExpirations.contains(loan.id)) continue;
          _processingExpirations.add(loan.id);

          try {
            await PrestamosRepositoryImpl().markExpirationEmailSent(loan.id);
            await EmailService.sendExpirationEmail(loan, smtpEmail, smtpPassword);
          } catch (e) {
            _processingExpirations.remove(loan.id);
            debugPrint('Error enviando expiracion: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Error en checkExpirations: $e');
    }
  }

  static const _primary = Color(0xFF568BA4);
  static const _bg = Color(0xFF0D1117);
  static const _card = Color(0xFF161B22);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: StreamBuilder<List<AssetLoan>>(
        stream: PrestamosRepositoryImpl().watchAll(),
        builder: (context, snap) {
          final loans = List<AssetLoan>.from(snap.data ?? [])
            ..sort((a, b) => b.deliveryDate.compareTo(a.deliveryDate));
            
          final active = loans
              .where((l) => l.computedStatus == AssetStatus.active)
              .length;
          final overdue = loans
              .where((l) => l.computedStatus == AssetStatus.overdue)
              .length;
          final returned = loans
              .where((l) => l.computedStatus == AssetStatus.returned)
              .length;
          final recent = loans.take(5).toList();

          if (loans.isNotEmpty) {
            _checkExpirations(loans);
          }

          return CustomScrollView(
            slivers: [
              // ── Header SliverAppBar ────────────────────────────────
              SliverAppBar(
                expandedHeight: 130,
                floating: false,
                pinned: true,
                backgroundColor: _card,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      color: _card,
                      border: Border(
                        bottom: BorderSide(color: Color(0xFF30363D)),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 12),
                    child: Row(
                      children: [
                        // Logo círculo
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _primary.withValues(alpha: 0.15),
                            border: Border.all(
                              color: _primary.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          padding: const EdgeInsets.all(8),
                          child: Image.asset(
                            'assets/logo.png',
                            color: Colors.white,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'VANGUARD',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 3.0,
                              ),
                            ),
                            Text(
                              'Sistema de Préstamo de Activos',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.search, color: Colors.white),
                    tooltip: 'Buscar',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SearchScreen()),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white),
                    tooltip: 'Cerrar Sesión',
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('isLoggedIn', false);
                      if (!context.mounted) return;
                      Navigator.of(
                        context,
                      ).pushReplacementNamed(AppRouter.login);
                    },
                  ),
                ],
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Stats Cards ──────────────────────────────
                      Row(
                        children: [
                          _StatCard(
                            label: 'Activos',
                            value: active,
                            color: _primary,
                            icon: Icons.timelapse_rounded,
                          ),
                          const SizedBox(width: 10),
                          _StatCard(
                            label: 'Vencidos',
                            value: overdue,
                            color: Colors.orangeAccent,
                            icon: Icons.warning_amber_rounded,
                          ),
                          const SizedBox(width: 10),
                          _StatCard(
                            label: 'Devueltos',
                            value: returned,
                            color: Colors.greenAccent,
                            icon: Icons.check_circle_outline,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // ── Accesos rápidos ──────────────────────────
                      const _SectionTitle('Acciones rápidas'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _QuickAction(
                            label: 'Equipos',
                            icon: Icons.laptop_mac_outlined,
                            color: const Color(0xFF3A7CA5),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ActivosScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _QuickAction(
                            label: 'Sedes',
                            icon: Icons.location_city_outlined,
                            color: const Color(0xFF5A5ABA),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SedesScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // ── Últimos préstamos ────────────────────────
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const _SectionTitle('Últimos préstamos'),
                          if (loans.length > 5)
                            TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const _AllLoansScreen(),
                                ),
                              ),
                              child: const Text(
                                'Ver todos',
                                style: TextStyle(color: _primary, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              // ── Lista de últimos préstamos ─────────────────────────
              if (snap.connectionState == ConnectionState.waiting)
                const SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(color: _primary),
                    ),
                  ),
                )
              else if (recent.isEmpty)
                SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 64,
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Sin préstamos registrados',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Toca "Préstamo" para registrar uno',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.35),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((ctx, i) {
                      final loan = recent[i];
                      return _LoanCard(
                        loan: loan,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LoanDetailScreen(loan: loan),
                          ),
                        ),
                        onDelete: () => _deleteLoan(context, loan),
                      );
                    }, childCount: recent.length),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: Builder(
        builder: (context) => FloatingActionButton.extended(
          backgroundColor: _primary,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddLoanScreen()),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Nuevo Préstamo'),
        ),
      ),
    );
  }

  Future<void> _deleteLoan(BuildContext context, AssetLoan loan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C2330),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Eliminar Préstamo',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          '¿Eliminar el préstamo de ${loan.userName}?',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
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
    if (confirmed == true) {
      PrestamosRepositoryImpl().delete(loan.id).catchError((_) {});
      NotificationService().cancelNotification(loan.id).catchError((_) {});
    }
  }
}

// ─── Pantalla de todos los préstamos ─────────────────────────────────────────

class _AllLoansScreen extends StatelessWidget {
  const _AllLoansScreen();

  static const _primary = Color(0xFF568BA4);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        title: const Text('Todos los préstamos'),
      ),
      body: StreamBuilder<List<AssetLoan>>(
        stream: PrestamosRepositoryImpl().watchAll(),
        builder: (context, snap) {
          final loans = List<AssetLoan>.from(snap.data ?? [])
            ..sort((a, b) => b.deliveryDate.compareTo(a.deliveryDate));
            
          if (loans.isEmpty) {
            return const Center(
              child: Text(
                'Sin préstamos',
                style: TextStyle(color: Colors.white54),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: loans.length,
            itemBuilder: (_, i) => _LoanCard(
              loan: loans[i],
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LoanDetailScreen(loan: loans[i]),
                ),
              ),
              onDelete: () async {
                PrestamosRepositoryImpl()
                    .delete(loans[i].id)
                    .catchError((_) {});
                NotificationService()
                    .cancelNotification(loans[i].id)
                    .catchError((_) {});
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddLoanScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo Préstamo'),
      ),
    );
  }
}

// ─── Widgets auxiliares ───────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final IconData icon;
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              value.toString(),
              style: TextStyle(
                color: color,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoanCard extends StatefulWidget {
  final AssetLoan loan;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _LoanCard({
    required this.loan,
    required this.onTap,
    required this.onDelete,
  });

  @override
  State<_LoanCard> createState() => _LoanCardState();
}

class _LoanCardState extends State<_LoanCard> {
  static const _primary = Color(0xFF568BA4);
  bool _isResending = false;

  @override
  Widget build(BuildContext context) {
    final status = widget.loan.computedStatus;
    final fmt = DateFormat('dd/MM/yyyy HH:mm');

    Color statusColor;
    String statusLabel;

    switch (status) {
      case AssetStatus.returned:
        statusColor = Colors.greenAccent;
        statusLabel = 'Devuelto';
        break;
      case AssetStatus.overdue:
        statusColor = Colors.orangeAccent;
        statusLabel = 'Vencido';
        break;
      default:
        statusColor = _primary;
        statusLabel = 'Activo';
    }

    return Dismissible(
      key: Key(widget.loan.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.redAccent),
      ),
      confirmDismiss: (_) async {
        widget.onDelete();
        return false;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1C2330),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: statusColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 60,
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Text(widget.loan.assetType.emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.loan.userName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.loan.assetType.label} · ${widget.loan.assetCodigo ?? widget.loan.assetDescription}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Devolver: ${fmt.format(widget.loan.returnDate)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: status == AssetStatus.overdue
                            ? Colors.orangeAccent
                            : Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (!widget.loan.creationEmailSent &&
                      widget.loan.userEmail != null &&
                      widget.loan.userEmail!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Tooltip(
                        message: 'Reenviar acta por correo',
                        child: InkWell(
                          onTap: _isResending
                              ? null
                              : () async {
                                  setState(() => _isResending = true);
                                  bool sent = false;
                                  try {
                                    final prefs = await SharedPreferences.getInstance();
                                    final smtpEmail = prefs.getString('userEmail');
                                    final smtpPassword = prefs.getString('userPassword');
                                    if (smtpEmail != null && smtpPassword != null) {
                                      final pdfBytes = await PdfService.generateLoanActa(widget.loan);
                                      final tempDir = await getTemporaryDirectory();
                                      final tempPath =
                                          '${tempDir.path}/Acta_Prestamo_${widget.loan.userName.replaceAll(' ', '_')}.pdf';
                                      final file = File(tempPath);
                                      await file.writeAsBytes(pdfBytes);

                                      await EmailService.sendActaPdf(
                                          widget.loan, file, smtpEmail, smtpPassword);
                                      await PrestamosRepositoryImpl()
                                          .markCreationEmailSent(widget.loan.id);
                                      sent = true;
                                    }
                                  } catch (e) {
                                    debugPrint('Error reenviando desde home: $e');
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isResending = false);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            sent
                                                ? 'Acta reenviada exitosamente.'
                                                : 'Sin conexión a internet.',
                                            style: TextStyle(
                                                color: sent ? Colors.greenAccent : Colors.redAccent),
                                          ),
                                          backgroundColor: const Color(0xFF0F291E),
                                        ),
                                      );
                                    }
                                  }
                                },
                          child: _isResending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.blueAccent))
                              : const Icon(Icons.outbox_rounded, color: Colors.blueAccent, size: 20),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
