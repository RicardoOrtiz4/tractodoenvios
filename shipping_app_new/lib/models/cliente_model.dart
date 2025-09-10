class ClienteModel {
  final String id;
  final String nombre;
  final String direccion;
  final String telefono;
  final String? direccionAlternativa;
  final String? notas;
  final DateTime fechaCreacion;
  final DateTime? fechaUltimoEnvio;
  final int totalEnvios;
  final String creadoPor;
  final bool activo;

  ClienteModel({
    required this.id,
    required this.nombre,
    required this.direccion,
    required this.telefono,
    this.direccionAlternativa,
    this.notas,
    required this.fechaCreacion,
    this.fechaUltimoEnvio,
    this.totalEnvios = 0,
    required this.creadoPor,
    this.activo = true,
  });

  // Convertir de Map (Firebase) a ClienteModel
  factory ClienteModel.fromMap(Map<String, dynamic> map, String id) {
    return ClienteModel(
      id: id,
      nombre: map['nombre'] ?? '',
      direccion: map['direccion'] ?? '',
      telefono: map['telefono'] ?? '',
      direccionAlternativa: map['direccion_alternativa'],
      notas: map['notas'],
      fechaCreacion: DateTime.parse(map['fecha_creacion']),
      fechaUltimoEnvio: map['fecha_ultimo_envio'] != null 
          ? DateTime.parse(map['fecha_ultimo_envio']) 
          : null,
      totalEnvios: map['total_envios'] ?? 0,
      creadoPor: map['creado_por'] ?? '',
      activo: map['activo'] ?? true,
    );
  }

  // Convertir de ClienteModel a Map (para Firebase)
  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'direccion': direccion,
      'telefono': telefono,
      'direccion_alternativa': direccionAlternativa,
      'notas': notas,
      'fecha_creacion': fechaCreacion.toIso8601String(),
      'fecha_ultimo_envio': fechaUltimoEnvio?.toIso8601String(),
      'total_envios': totalEnvios,
      'creado_por': creadoPor,
      'activo': activo,
    };
  }

  // Crear copia con modificaciones
  ClienteModel copyWith({
    String? id,
    String? nombre,
    String? direccion,
    String? telefono,
    String? direccionAlternativa,
    String? notas,
    DateTime? fechaCreacion,
    DateTime? fechaUltimoEnvio,
    int? totalEnvios,
    String? creadoPor,
    bool? activo,
  }) {
    return ClienteModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      direccion: direccion ?? this.direccion,
      telefono: telefono ?? this.telefono,
      direccionAlternativa: direccionAlternativa ?? this.direccionAlternativa,
      notas: notas ?? this.notas,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaUltimoEnvio: fechaUltimoEnvio ?? this.fechaUltimoEnvio,
      totalEnvios: totalEnvios ?? this.totalEnvios,
      creadoPor: creadoPor ?? this.creadoPor,
      activo: activo ?? this.activo,
    );
  }

  // Obtener iniciales para avatar
  String get iniciales {
    final palabras = nombre.split(' ');
    if (palabras.length >= 2) {
      return '${palabras[0][0]}${palabras[1][0]}'.toUpperCase();
    } else if (palabras.isNotEmpty) {
      return palabras[0].substring(0, palabras[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '??';
  }
}