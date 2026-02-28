// Entidad pura AssetLoan — sin dependencias de Flutter ni Firestore
enum AssetType { laptop, cargador, celular, otro }

extension AssetTypeExt on AssetType {
  String get label {
    switch (this) {
      case AssetType.laptop:
        return 'Laptop';
      case AssetType.cargador:
        return 'Cargador';
      case AssetType.celular:
        return 'Celular';
      case AssetType.otro:
        return 'Otro';
    }
  }

  String get emoji {
    switch (this) {
      case AssetType.laptop:
        return '💻';
      case AssetType.cargador:
        return '🔌';
      case AssetType.celular:
        return '📱';
      case AssetType.otro:
        return '📦';
    }
  }
}

enum AssetStatus { active, overdue, returned }

// Updated AssetLoan with asset reference fields
class AssetLoan {
  final String id;
  final String userName;
  final AssetType assetType;
  final String assetDescription;
  final DateTime deliveryDate;
  final DateTime returnDate;
  final AssetStatus status;
  final String? deliverySignatureBase64;
  final String? returnSignatureBase64;
  final DateTime? returnedAt;
  // Sede (opcional)
  final String? sedeId;
  final String? sedeNombre;
  // Asset reference (opcional)
  final String? assetCodigo;
  final String? assetTipo;

  AssetLoan({
    required this.id,
    required this.userName,
    required this.assetType,
    required this.assetDescription,
    required this.deliveryDate,
    required this.returnDate,
    this.status = AssetStatus.active,
    this.deliverySignatureBase64,
    this.returnSignatureBase64,
    this.returnedAt,
    this.sedeId,
    this.sedeNombre,
    this.assetCodigo,
    this.assetTipo,
  });

  /// Estado calculado en tiempo real (tiene en cuenta la fecha actual)
  AssetStatus get computedStatus {
    if (status == AssetStatus.returned) return AssetStatus.returned;
    if (DateTime.now().isAfter(returnDate)) return AssetStatus.overdue;
    return AssetStatus.active;
  }

  AssetLoan copyWith({
    String? id,
    String? userName,
    AssetType? assetType,
    String? assetDescription,
    DateTime? deliveryDate,
    DateTime? returnDate,
    AssetStatus? status,
    String? deliverySignatureBase64,
    String? returnSignatureBase64,
    DateTime? returnedAt,
    String? sedeId,
    String? sedeNombre,
    String? assetCodigo,
    String? assetTipo,
  }) {
    return AssetLoan(
      id: id ?? this.id,
      userName: userName ?? this.userName,
      assetType: assetType ?? this.assetType,
      assetDescription: assetDescription ?? this.assetDescription,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      returnDate: returnDate ?? this.returnDate,
      status: status ?? this.status,
      deliverySignatureBase64:
          deliverySignatureBase64 ?? this.deliverySignatureBase64,
      returnSignatureBase64:
          returnSignatureBase64 ?? this.returnSignatureBase64,
      returnedAt: returnedAt ?? this.returnedAt,
      sedeId: sedeId ?? this.sedeId,
      sedeNombre: sedeNombre ?? this.sedeNombre,
      assetCodigo: assetCodigo ?? this.assetCodigo,
      assetTipo: assetTipo ?? this.assetTipo,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userName': userName,
      'assetType': assetType.name,
      'assetDescription': assetDescription,
      'deliveryDate': deliveryDate.toIso8601String(),
      'returnDate': returnDate.toIso8601String(),
      'status': status.name,
      'deliverySignatureBase64': deliverySignatureBase64,
      'returnSignatureBase64': returnSignatureBase64,
      'returnedAt': returnedAt?.toIso8601String(),
      'sedeId': sedeId,
      'sedeNombre': sedeNombre,
      'assetCodigo': assetCodigo,
      'assetTipo': assetTipo,
    };
  }

  factory AssetLoan.fromMap(Map<String, dynamic> map) {
    return AssetLoan(
      id: map['id'] ?? '',
      userName: map['userName'] ?? '',
      assetType: AssetType.values.firstWhere(
        (e) => e.name == map['assetType'],
        orElse: () => AssetType.otro,
      ),
      assetDescription: map['assetDescription'] ?? '',
      deliveryDate: DateTime.parse(map['deliveryDate']),
      returnDate: DateTime.parse(map['returnDate']),
      status: AssetStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => AssetStatus.active,
      ),
      deliverySignatureBase64: map['deliverySignatureBase64'],
      returnSignatureBase64: map['returnSignatureBase64'],
      returnedAt: map['returnedAt'] != null
          ? DateTime.parse(map['returnedAt'])
          : null,
      sedeId: map['sedeId'],
      sedeNombre: map['sedeNombre'],
      assetCodigo: map['assetCodigo'],
      assetTipo: map['assetTipo'],
    );
  }
}
