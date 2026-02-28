// Entidad catálogo de activos físicos (equipos registrados en la empresa)
class AssetCatalog {
  final String id;
  final String tipo; // "Laptop", "Cargador", "Celular", "Otro"
  final String codigo; // "LAP-001", "CEL-003"

  const AssetCatalog({
    required this.id,
    required this.tipo,
    required this.codigo,
  });

  String get displayName => '$tipo — $codigo';

  AssetCatalog copyWith({String? id, String? tipo, String? codigo}) {
    return AssetCatalog(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      codigo: codigo ?? this.codigo,
    );
  }

  Map<String, dynamic> toMap() => {'id': id, 'tipo': tipo, 'codigo': codigo};

  factory AssetCatalog.fromMap(Map<String, dynamic> m) => AssetCatalog(
    id: m['id'] ?? '',
    tipo: m['tipo'] ?? '',
    codigo: m['codigo'] ?? '',
  );
}
