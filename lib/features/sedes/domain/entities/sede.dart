// Entidad Sede (sucursal/oficina de la empresa)
class Sede {
  final String id;
  final String nombre;
  final String? direccion;

  const Sede({required this.id, required this.nombre, this.direccion});

  Sede copyWith({String? id, String? nombre, String? direccion}) {
    return Sede(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      direccion: direccion ?? this.direccion,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'nombre': nombre,
    'direccion': direccion,
  };

  factory Sede.fromMap(Map<String, dynamic> m) => Sede(
    id: m['id'] ?? '',
    nombre: m['nombre'] ?? '',
    direccion: m['direccion'],
  );
}
