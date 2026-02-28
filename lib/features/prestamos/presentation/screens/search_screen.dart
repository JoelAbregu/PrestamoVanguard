import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/asset_loan.dart';
import '../../infrastructure/repositories/prestamos_repository_impl.dart';
import 'loan_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _primary = Color(0xFF568BA4);
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: InputDecoration(
            hintText: 'Buscar por usuario, código o fecha...',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search, color: _primary),
          ),
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month, color: _primary),
            tooltip: 'Buscar por fecha exacta',
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: const ColorScheme.dark(
                        primary: _primary,
                        onPrimary: Colors.white,
                        surface: Color(0xFF1C2330),
                        onSurface: Colors.white,
                      ),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                final formatted = DateFormat('dd/MM/yyyy').format(picked);
                _searchCtrl.text = formatted;
                setState(() => _query = formatted);
              }
            },
          ),
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: StreamBuilder<List<AssetLoan>>(
        stream: PrestamosRepositoryImpl().watchAll(),
        builder: (context, snap) {
          final all = snap.data ?? [];
          final filtered = _query.isEmpty
              ? all
              : all.where((l) {
                  final fmt = DateFormat('dd/MM/yyyy');
                  final fmtShort = DateFormat('dd/MM/yy');
                  final deliveryStr = fmt.format(l.deliveryDate);
                  final returnStr = fmt.format(l.returnDate);
                  final deliveryStrShort = fmtShort.format(l.deliveryDate);
                  final returnStrShort = fmtShort.format(l.returnDate);

                  return l.userName.toLowerCase().contains(_query) ||
                      (l.assetCodigo?.toLowerCase().contains(_query) ??
                          false) ||
                      deliveryStr.contains(_query) ||
                      returnStr.contains(_query) ||
                      deliveryStrShort.contains(_query) ||
                      returnStrShort.contains(_query);
                }).toList();

          if (_query.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.person_search_outlined,
                    size: 64,
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Escribe nombre, código o fecha',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            );
          }

          if (filtered.isEmpty) {
            return Center(
              child: Text(
                'Sin resultados para "$_query"',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 15,
                ),
              ),
            );
          }

          final fmtReturn = DateFormat('dd/MM/yy HH:mm');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final loan = filtered[i];
              final status = loan.computedStatus;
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

              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LoanDetailScreen(loan: loan),
                  ),
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C2330),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        loan.assetType.emoji,
                        style: const TextStyle(fontSize: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loan.userName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${loan.assetType.label} · ${loan.assetCodigo ?? loan.assetDescription}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Devolver: ${fmtReturn.format(loan.returnDate)}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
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
    );
  }
}
