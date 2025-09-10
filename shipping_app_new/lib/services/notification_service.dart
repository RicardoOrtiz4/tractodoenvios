import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import '../models/envio_model.dart';
import '../services/auth_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  final AuthService _authService = AuthService();
  
  Timer? _verificacionTimer;

  // Inicializar el servicio de notificaciones
  Future<void> initialize() async {
    await _configurarNotificacionesLocales();
    await _configurarFCM();
    await _guardarTokenFCM();
    _iniciarVerificacionPeriodica();
  }

  // Configurar notificaciones locales
  Future<void> _configurarNotificacionesLocales() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    );
    
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    
    await _localNotifications.initialize(initSettings);
  }

  // Configurar Firebase Cloud Messaging
  Future<void> _configurarFCM() async {
    // Solicitar permisos
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('Usuario autorizó notificaciones');
    }

    // Configurar manejo de mensajes en foreground
    FirebaseMessaging.onMessage.listen(_manejarMensajeEnForeground);
    
    // Configurar manejo de mensajes cuando app se abre desde notificación
    FirebaseMessaging.onMessageOpenedApp.listen(_manejarAperturaDesdeNotificacion);
  }

  // Guardar token FCM del usuario actual
  Future<void> _guardarTokenFCM() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;

      final token = await _firebaseMessaging.getToken();
      if (token != null) {
        await _database.child('usuarios').child(user.uid).update({
          'fcm_token': token,
        });
        print('Token FCM guardado: ${token.substring(0, 20)}...');
      }
    } catch (e) {
      print('Error al guardar token FCM: $e');
    }
  }

  // Iniciar verificación periódica para notificaciones de estado
  void _iniciarVerificacionPeriodica() {
    // Verificar cada 30 minutos para notificaciones de resumen
    _verificacionTimer = Timer.periodic(const Duration(minutes: 30), (timer) {
      _verificarEstadoEnvios();
    });
  }

  // Verificar estado de envíos para notificaciones informativas
  Future<void> _verificarEstadoEnvios() async {
    try {
      final snapshot = await _database.child('envios').get();
      
      if (!snapshot.exists) return;

      final enviosMap = snapshot.value as Map<dynamic, dynamic>;
      final DateTime ahora = DateTime.now();
      final DateTime hoy = DateTime(ahora.year, ahora.month, ahora.day);
      
      // Contar envíos del día de hoy
      int pendientesHoy = 0;
      int enviadosHoy = 0;
      int embarquesHoy = 0;
      int contraentregasHoy = 0;

      enviosMap.forEach((key, value) {
        final envio = EnvioModel.fromMap(Map<String, dynamic>.from(value), key);
        final fechaCreacionDia = DateTime(
          envio.fechaCreacion.year, 
          envio.fechaCreacion.month, 
          envio.fechaCreacion.day
        );
        
        if (fechaCreacionDia.isAtSameMomentAs(hoy)) {
          if (envio.estado == EstadoEnvio.pendiente) pendientesHoy++;
          if (envio.estado == EstadoEnvio.enviado) enviadosHoy++;
          if (envio.tipoEnvio == TipoEnvio.embarque) embarquesHoy++;
          if (envio.tipoEnvio == TipoEnvio.contraentrega) contraentregasHoy++;
        }
      });

      // Notificar resumen si hay envíos pendientes en horario laboral (9-18h)
      if (pendientesHoy > 0 && ahora.hour >= 9 && ahora.hour <= 18) {
        final totalHoy = embarquesHoy + contraentregasHoy;
        if (totalHoy > 5) { // Solo si hay actividad significativa
          await _notificarResumenDiario(totalHoy, pendientesHoy, enviadosHoy);
        }
      }
      
    } catch (e) {
      print('Error al verificar estado de envíos: $e');
    }
  }

  // Notificar resumen diario de actividad
  Future<void> _notificarResumenDiario(int total, int pendientes, int enviados) async {
    final String titulo = 'Resumen de Envíos Hoy';
    final String mensaje = 'Total: $total • Pendientes: $pendientes • Enviados: $enviados';

    // Solo notificación local (no push para evitar spam)
    await _mostrarNotificacionLocal(titulo, mensaje, false);
  }

  // Mostrar notificación local
  Future<void> _mostrarNotificacionLocal(String titulo, String mensaje, bool vibrar) async {
    final androidDetails = AndroidNotificationDetails(
      vibrar ? 'envios_importantes' : 'envios_info',
      vibrar ? 'Envíos Importantes' : 'Información de Envíos',
      channelDescription: vibrar 
          ? 'Notificaciones importantes sobre envíos'
          : 'Información general sobre envíos',
      importance: vibrar ? Importance.high : Importance.defaultImportance,
      priority: vibrar ? Priority.high : Priority.defaultPriority,
      enableVibration: vibrar,
      playSound: true,
      color: const Color(0xFF6C5CE7),
      ledColor: const Color(0xFF6C5CE7),
      ledOnMs: 1000,
      ledOffMs: 500,
      vibrationPattern: vibrar 
          ? Int64List.fromList(const [0, 500, 200, 500]) 
          : null,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      titulo,
      mensaje,
      notificationDetails,
    );
  }

  // Enviar notificación push a todos los usuarios
  Future<void> _enviarNotificacionPushATodos(String titulo, String mensaje, Map<String, dynamic> data) async {
    try {
      final snapshot = await _database.child('usuarios').get();
      
      if (!snapshot.exists) return;

      final usuariosMap = snapshot.value as Map<dynamic, dynamic>;
      List<String> tokens = [];

      usuariosMap.forEach((uid, userData) {
        final userMap = Map<String, dynamic>.from(userData);
        final fcmToken = userMap['fcm_token'] as String?;
        if (fcmToken != null && fcmToken.isNotEmpty) {
          tokens.add(fcmToken);
        }
      });

      // Enviar a todos los tokens en lotes de 500 (límite de FCM)
      for (int i = 0; i < tokens.length; i += 500) {
        final lote = tokens.sublist(i, (i + 500 < tokens.length) ? i + 500 : tokens.length);
        await _enviarNotificacionPorHTTP(lote, titulo, mensaje, data);
      }
      
    } catch (e) {
      print('Error al enviar notificaciones push: $e');
    }
  }

  // Enviar notificación usando HTTP API de FCM
  Future<void> _enviarNotificacionPorHTTP(
    List<String> tokens,
    String titulo,
    String mensaje,
    Map<String, dynamic> data,
  ) async {
    // NOTA: Necesitarás configurar tu server key de Firebase
    // Console → Project Settings → Cloud Messaging → Server key
    const String serverKey = 'TU_SERVER_KEY_AQUI'; // ⚠️ CAMBIAR POR TU SERVER KEY
    
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'key=$serverKey',
    };

    final payload = {
      'registration_ids': tokens,
      'notification': {
        'title': titulo,
        'body': mensaje,
        'sound': 'default',
        'badge': '1',
      },
      'data': data,
      'android': {
        'priority': 'high',
        'notification': {
          'channel_id': 'envios_info',
          'priority': 'high',
          'color': '#6C5CE7',
        },
      },
      'apns': {
        'payload': {
          'aps': {
            'alert': {
              'title': titulo,
              'body': mensaje,
            },
            'badge': 1,
            'sound': 'default',
          },
        },
      },
    };

    try {
      final response = await http.post(
        Uri.parse('https://fcm.googleapis.com/fcm/send'),
        headers: headers,
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        print('Notificación enviada exitosamente a ${tokens.length} dispositivos');
      } else {
        print('Error al enviar notificación: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Error HTTP al enviar notificación: $e');
    }
  }

  // Manejar mensaje FCM cuando app está en foreground
  void _manejarMensajeEnForeground(RemoteMessage message) {
    print('Mensaje recibido en foreground: ${message.notification?.title}');
    
    if (message.notification != null) {
      _mostrarNotificacionLocal(
        message.notification!.title ?? 'TracTodo',
        message.notification!.body ?? 'Nueva notificación',
        message.data['tipo'] == 'cambio_estado',
      );
    }
  }

  // Manejar apertura de app desde notificación
  void _manejarAperturaDesdeNotificacion(RemoteMessage message) {
    print('App abierta desde notificación: ${message.data}');
    
    // Aquí podrías navegar a una pantalla específica según el tipo de notificación
    final tipo = message.data['tipo'];
    final envioId = message.data['envio_id'];
    
    if (tipo == 'cambio_estado' && envioId != null) {
      // TODO: Navegar al detalle del envío
      print('Debería navegar al envío: $envioId');
    }
  }

  // Notificar cambio de estado de envío (función principal para usar externamente)
  Future<void> notificarCambioEstado(EnvioModel envio, EstadoEnvio estadoAnterior) async {
    final String titulo = 'Estado de Envío Actualizado';
    final String mensaje = '${envio.telefono}: ${estadoAnterior.displayName} → ${envio.estado.displayName}';

    // Notificación local
    await _mostrarNotificacionLocal(titulo, mensaje, true);
    
    // Push notification a todos los usuarios del equipo
    await _enviarNotificacionPushATodos(titulo, mensaje, {
      'tipo': 'cambio_estado',
      'envio_id': envio.id,
      'telefono': envio.telefono,
      'estado_anterior': estadoAnterior.toString(),
      'estado_nuevo': envio.estado.toString(),
      'tipo_envio': envio.tipoEnvio.toString(),
      'paqueteria': envio.paqueteria?.toString(),
    });
  }

  // Notificar nuevo envío creado
  Future<void> notificarNuevoEnvio(EnvioModel envio) async {
    final String titulo = 'Nuevo Envío Creado';
    final String mensaje = '${envio.tipoEnvio.displayName} - ${envio.telefono}';
    
    // Solo notificación local para el creador
    await _mostrarNotificacionLocal(titulo, mensaje, false);
    
    // Push notification a todo el equipo
    await _enviarNotificacionPushATodos(titulo, mensaje, {
      'tipo': 'nuevo_envio',
      'envio_id': envio.id,
      'telefono': envio.telefono,
      'tipo_envio': envio.tipoEnvio.toString(),
      'paqueteria': envio.paqueteria?.toString(),
      'descripcion': envio.descripcion,
    });
  }

  // Notificar envío con indicadores especiales (ocurre, factura)
  Future<void> notificarEnvioEspecial(EnvioModel envio) async {
    if (!envio.esOcurre && !envio.requiereFactura) return;
    
    String indicadores = '';
    if (envio.esOcurre) indicadores += '🏢 Ocurre ';
    if (envio.requiereFactura) indicadores += '🧾 Factura';
    
    final String titulo = 'Envío con Indicadores Especiales';
    final String mensaje = '${envio.telefono} - $indicadores';
    
    await _mostrarNotificacionLocal(titulo, mensaje, true);
    
    await _enviarNotificacionPushATodos(titulo, mensaje, {
      'tipo': 'envio_especial',
      'envio_id': envio.id,
      'telefono': envio.telefono,
      'indicadores': indicadores,
      'es_ocurre': envio.esOcurre,
      'requiere_factura': envio.requiereFactura,
    });
  }

  // Notificar fin del día con resumen
  Future<void> notificarResumenFinalDia(Map<String, int> estadisticas) async {
    final total = estadisticas['total'] ?? 0;
    final entregados = estadisticas['entregados'] ?? 0;
    final pendientes = estadisticas['pendientes'] ?? 0;
    
    final String titulo = 'Resumen del Día';
    final String mensaje = 'Total: $total • Entregados: $entregados • Pendientes: $pendientes';
    
    await _mostrarNotificacionLocal(titulo, mensaje, false);
    
    await _enviarNotificacionPushATodos(titulo, mensaje, {
      'tipo': 'resumen_dia',
      'estadisticas': estadisticas,
    });
  }

  // Parar verificación periódica
  void detener() {
    _verificacionTimer?.cancel();
    _verificacionTimer = null;
  }

  // Limpiar recursos
  void dispose() {
    detener();
  }
}