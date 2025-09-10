import 'package:flutter/material.dart';

// Enum para tipo de envío
enum TipoEnvio {
  embarque,
  contraentrega;

  static TipoEnvio fromString(String tipo) {
    switch (tipo.toLowerCase()) {
      case 'embarque':
        return TipoEnvio.embarque;
      case 'contraentrega':
        return TipoEnvio.contraentrega;
      default:
        return TipoEnvio.contraentrega;
    }
  }

  @override
  String toString() {
    switch (this) {
      case TipoEnvio.embarque:
        return 'embarque';
      case TipoEnvio.contraentrega:
        return 'contraentrega';
    }
  }

  String get displayName {
    switch (this) {
      case TipoEnvio.embarque:
        return 'Embarque';
      case TipoEnvio.contraentrega:
        return 'Contraentrega';
    }
  }
}

// Enum para paqueterías
enum Paqueteria {
  castores,
  tresguerras,
  paquetexpress,
  fedex,
  estafeta,
  otra;
 
  

  static Paqueteria fromString(String paqueteria) {
    switch (paqueteria.toLowerCase()) {
      case 'Castores':
        return Paqueteria.castores;
      case 'Tresguerras':
        return Paqueteria.tresguerras;
      case 'Paquetexpress':
        return Paqueteria.paquetexpress;
      case 'Fedex':
        return Paqueteria.fedex;
      case 'Estafeta':
        return Paqueteria.estafeta;
      case 'Otra':
        return Paqueteria.otra;
      default:
        return Paqueteria.castores;
    }
  }

  @override
  String toString() {
    switch (this) {
      case Paqueteria.castores:
        return 'Castores';
      case Paqueteria.tresguerras:
        return 'Tresguerras';
      case Paqueteria.paquetexpress:
        return 'Paquetexpress';
      case Paqueteria.fedex:
        return 'Fedex';
      case Paqueteria.estafeta:
        return 'Estafeta';
      case Paqueteria.otra:
        return 'Otra';
    }
  }

  String get displayName {
    switch (this) {
      case Paqueteria.castores:
        return 'Castores';
      case Paqueteria.tresguerras:
        return 'Tresguerras';
      case Paqueteria.paquetexpress:
        return 'Paquetexpress';
      case Paqueteria.fedex:
        return 'Fedex';
      case Paqueteria.estafeta:
        return 'Estafeta';
      case Paqueteria.otra:
        return 'Otra';
    }
  }

  // Colores distintivos para cada paquetería
  Color get color {
    switch (this) {
      case Paqueteria.castores:
        return const Color.fromARGB(255, 131, 63, 0); // Amarillo castores
      case Paqueteria.tresguerras:
        return const Color.fromARGB(255, 156, 37, 37); // Morado tresguerras
      case Paqueteria.paquetexpress:
        return const Color.fromARGB(255, 46, 0, 250); // Marrón otra
      case Paqueteria.fedex:
        return const Color.fromARGB(255, 248, 112, 0); // Rojo Estafeta
      case Paqueteria.estafeta:
        return const Color.fromARGB(255, 202, 0, 0); // Naranja fedex
      case Paqueteria.otra:
        return const Color.fromARGB(255, 94, 94, 94); // Azul Paquetexpress
    }
  }
}

// Estados del envío (simplificado para el caso de uso)
enum EstadoEnvio {
  pendiente,
  enviado,
  entregado;

  static EstadoEnvio fromString(String estado) {
    switch (estado.toLowerCase()) {
      case 'pendiente':
        return EstadoEnvio.pendiente;
      case 'enviado':
        return EstadoEnvio.enviado;
      case 'entregado':
        return EstadoEnvio.entregado;
      default:
        return EstadoEnvio.pendiente;
    }
  }

  @override
  String toString() {
    switch (this) {
      case EstadoEnvio.pendiente:
        return 'pendiente';
      case EstadoEnvio.enviado:
        return 'enviado';
      case EstadoEnvio.entregado:
        return 'entregado';
    }
  }

  String get displayName {
    switch (this) {
      case EstadoEnvio.pendiente:
        return 'Pendiente';
      case EstadoEnvio.enviado:
        return 'Enviado';
      case EstadoEnvio.entregado:
        return 'Entregado';
    }
  }

  Color get color {
    switch (this) {
      case EstadoEnvio.pendiente:
        return const Color(0xFFFF9800);
      case EstadoEnvio.enviado:
        return const Color(0xFF2196F3);
      case EstadoEnvio.entregado:
        return const Color(0xFF4CAF50);
    }
  }
}

class EnvioModel {
  final String id;
  final TipoEnvio tipoEnvio;
  final String telefono;
  final String direccion;
  final bool esOcurre; // true si la dirección es "ocurre"
  final String descripcion;
  
  // Específico para embarque
  final Paqueteria? paqueteria;
  final bool requiereFactura;
  
  final EstadoEnvio estado;
  final DateTime fechaCreacion;
  final DateTime? fechaEnviado;
  final DateTime? fechaEntregado;
  final String creadoPor;
  final String? notas;

  EnvioModel({
    required this.id,
    required this.tipoEnvio,
    required this.telefono,
    required this.direccion,
    required this.esOcurre,
    required this.descripcion,
    this.paqueteria,
    this.requiereFactura = false,
    this.estado = EstadoEnvio.pendiente,
    required this.fechaCreacion,
    this.fechaEnviado,
    this.fechaEntregado,
    required this.creadoPor,
    this.notas,
  });

  // Convertir de Map (Firebase) a EnvioModel
  factory EnvioModel.fromMap(Map<String, dynamic> map, String id) {
    return EnvioModel(
      id: id,
      tipoEnvio: TipoEnvio.fromString(map['tipo_envio'] ?? 'contraentrega'),
      telefono: map['telefono'] ?? '',
      direccion: map['direccion'] ?? '',
      esOcurre: map['es_ocurre'] ?? false,
      descripcion: map['descripcion'] ?? '',
      paqueteria: map['paqueteria'] != null 
          ? Paqueteria.fromString(map['paqueteria']) 
          : null,
      requiereFactura: map['requiere_factura'] ?? false,
      estado: EstadoEnvio.fromString(map['estado'] ?? 'pendiente'),
      fechaCreacion: DateTime.parse(map['fecha_creacion'] ?? DateTime.now().toIso8601String()),
      fechaEnviado: map['fecha_enviado'] != null 
          ? DateTime.parse(map['fecha_enviado']) 
          : null,
      fechaEntregado: map['fecha_entregado'] != null 
          ? DateTime.parse(map['fecha_entregado']) 
          : null,
      creadoPor: map['creado_por'] ?? '',
      notas: map['notas'],
    );
  }

  // Convertir de EnvioModel a Map (para Firebase)
  Map<String, dynamic> toMap() {
    return {
      'tipo_envio': tipoEnvio.toString(),
      'telefono': telefono,
      'direccion': direccion,
      'es_ocurre': esOcurre,
      'descripcion': descripcion,
      'paqueteria': paqueteria?.toString(),
      'requiere_factura': requiereFactura,
      'estado': estado.toString(),
      'fecha_creacion': fechaCreacion.toIso8601String(),
      'fecha_enviado': fechaEnviado?.toIso8601String(),
      'fecha_entregado': fechaEntregado?.toIso8601String(),
      'creado_por': creadoPor,
      'notas': notas,
    };
  }

  // Crear copia con modificaciones
  EnvioModel copyWith({
    String? id,
    TipoEnvio? tipoEnvio,
    String? telefono,
    String? direccion,
    bool? esOcurre,
    String? descripcion,
    Paqueteria? paqueteria,
    bool? requiereFactura,
    EstadoEnvio? estado,
    DateTime? fechaCreacion,
    DateTime? fechaEnviado,
    DateTime? fechaEntregado,
    String? creadoPor,
    String? notas,
  }) {
    return EnvioModel(
      id: id ?? this.id,
      tipoEnvio: tipoEnvio ?? this.tipoEnvio,
      telefono: telefono ?? this.telefono,
      direccion: direccion ?? this.direccion,
      esOcurre: esOcurre ?? this.esOcurre,
      descripcion: descripcion ?? this.descripcion,
      paqueteria: paqueteria ?? this.paqueteria,
      requiereFactura: requiereFactura ?? this.requiereFactura,
      estado: estado ?? this.estado,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaEnviado: fechaEnviado ?? this.fechaEnviado,
      fechaEntregado: fechaEntregado ?? this.fechaEntregado,
      creadoPor: creadoPor ?? this.creadoPor,
      notas: notas ?? this.notas,
    );
  }

  // Obtener color del envío basado en el tipo y paquetería
  Color get colorTarjeta {
    if (tipoEnvio == TipoEnvio.embarque && paqueteria != null) {
      return paqueteria!.color;
    } else {
      return const Color(0xFF6C757D); // Color neutro para contraentrega
    }
  }

  // Obtener emoji para "ocurre"
  String get emojiOcurre => esOcurre ? '🏢' : '';

  // Obtener emoji para factura
  String get emojiFactura => requiereFactura ? '🧾' : '';

  // Obtener texto completo de indicadores
  String get indicadores {
    List<String> indicators = [];
    if (esOcurre) indicators.add('🏢 Ocurre');
    if (requiereFactura) indicators.add('🧾 Factura');
    return indicators.join(' • ');
  }

  // Obtener texto de la paquetería o tipo de envío
  String get etiquetaTipo {
    if (tipoEnvio == TipoEnvio.embarque && paqueteria != null) {
      return paqueteria!.displayName;
    } else {
      return tipoEnvio.displayName;
    }
  }
}