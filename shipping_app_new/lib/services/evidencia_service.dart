import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class EvidenciaService {
  // 🔥 CAMBIAR ESTA IP POR LA DE TU SERVIDOR
  static const String _serverUrl = 'https://tractodo-envios.loca.lt';
  final ImagePicker _picker = ImagePicker();

  // Solicitar permisos necesarios
  Future<bool> solicitarPermisos() async {
    final permisos = [
      Permission.camera,
      Permission.storage,
      Permission.photos,
    ];

    Map<Permission, PermissionStatus> status = await permisos.request();
    
    return status.values.every((status) => 
      status == PermissionStatus.granted || 
      status == PermissionStatus.limited
    );
  }

  // Capturar foto
  Future<File?> capturarFoto() async {
    try {
      final XFile? foto = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1080,
      );

      if (foto != null) {
        return File(foto.path);
      }
      return null;
    } catch (e) {
      debugPrint('Error al capturar foto: $e');
      return null;
    }
  }

  // Capturar video
  Future<File?> capturarVideo() async {
    try {
      final XFile? video = await _picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 2), // Máximo 2 minutos
      );

      if (video != null) {
        return File(video.path);
      }
      return null;
    } catch (e) {
      debugPrint('Error al capturar video: $e');
      return null;
    }
  }

  // Seleccionar archivo existente
  Future<File?> seleccionarArchivo({bool esVideo = false}) async {
    try {
      if (esVideo) {
        final XFile? video = await _picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 2),
        );
        if (video != null) {
          final file = File(video.path);
          if (await file.exists() && await file.length() > 0) {
            return file;
          }
        }
        return null;
      } else {
        final XFile? imagen = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
          maxWidth: 1920,
          maxHeight: 1080,
        );
        if (imagen != null) {
          final file = File(imagen.path);
          if (await file.exists() && await file.length() > 0) {
            // Asegurar extensión correcta para imágenes
            if (!imagen.path.toLowerCase().endsWith('.jpg') && 
                !imagen.path.toLowerCase().endsWith('.jpeg') &&
                !imagen.path.toLowerCase().endsWith('.png') &&
                !imagen.path.toLowerCase().endsWith('.gif')) {
              final newPath = '${imagen.path}.jpg';
              final newFile = await file.copy(newPath);
              return newFile;
            }
            return file;
          }
        }
        return null;
      }
    } catch (e) {
      debugPrint('Error al seleccionar archivo: $e');
      return null;
    }
  }

  // Comprimir imagen para reducir tamaño
  Future<File?> comprimirImagen(File archivo) async {
    try {
      final bytes = await archivo.readAsBytes();
      img.Image? imagen = img.decodeImage(bytes);
      
      if (imagen != null) {
        // Redimensionar si es muy grande
        if (imagen.width > 1920 || imagen.height > 1080) {
          imagen = img.copyResize(
            imagen,
            width: imagen.width > imagen.height ? 1920 : null,
            height: imagen.height > imagen.width ? 1080 : null,
          );
        }

        // Comprimir con calidad 85
        final comprimida = img.encodeJpg(imagen, quality: 85);
        
        // Crear archivo temporal
        final tempDir = await getTemporaryDirectory();
        final archivoComprimido = File('${tempDir.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await archivoComprimido.writeAsBytes(comprimida);
        
        return archivoComprimido;
      }
    } catch (e) {
      debugPrint('Error al comprimir imagen: $e');
    }
    return archivo; // Retornar original si falla la compresión
  }

  // Subir evidencia al servidor local
  Future<String?> subirEvidencia({
    required File archivo,
    required String envioId,
    required String telefono,
    required String tipoEvidencia, // 'foto' o 'video'
  }) async {
    try {
      debugPrint('🚀 Iniciando subida de evidencia...');
      debugPrint('📁 Archivo: ${archivo.path}');
      debugPrint('📏 Tamaño: ${obtenerTamanoArchivo(archivo)} MB');
      debugPrint('🌐 Servidor: $_serverUrl');
      
      final uri = Uri.parse('$_serverUrl/api/evidencias/upload');
      debugPrint('🔗 URI: $uri');
      
      final request = http.MultipartRequest('POST', uri);

      // Generar nombre único para el archivo
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = archivo.path.split('.').last;
      final nombreArchivo = '${envioId}_${telefono}_$timestamp.$extension';
      
      debugPrint('📝 Nombre archivo: $nombreArchivo');

      // Verificar que el archivo existe
      if (!await archivo.exists()) {
        debugPrint('❌ El archivo no existe: ${archivo.path}');
        return null;
      }

      // Agregar archivo
      request.files.add(
        await http.MultipartFile.fromPath(
          'evidencia',
          archivo.path,
          filename: nombreArchivo,
        ),
      );

      // Agregar metadatos
      request.fields.addAll({
        'envio_id': envioId,
        'telefono': telefono,
        'tipo_evidencia': tipoEvidencia,
        'fecha_subida': DateTime.now().toIso8601String(),
      });

      // Agregar headers para bypass de LocalTunnel
      request.headers.addAll({
        'User-Agent': 'TracTodo-App/1.0.0',
        'bypass-tunnel-reminder': 'true',
      });

      debugPrint('📤 Enviando petición...');
      debugPrint('🔢 Fields: ${request.fields}');

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Timeout: El servidor tardó demasiado en responder';
        },
      );
      
      debugPrint('📨 Respuesta recibida: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        debugPrint('✅ Respuesta exitosa: $responseData');
        
        try {
          final jsonData = json.decode(responseData);
          // Retornar la URL o ruta del archivo en el servidor
          return jsonData['file_url'] ?? jsonData['file_path'];
        } catch (e) {
          debugPrint('⚠️ Error al parsear JSON de respuesta: $e');
          debugPrint('📄 Respuesta raw: $responseData');
          return responseData; // Retornar respuesta raw si no se puede parsear
        }
      } else {
        final errorData = await response.stream.bytesToString();
        debugPrint('❌ Error del servidor (${response.statusCode}): $errorData');
        return null;
      }
    } catch (e) {
      debugPrint('💥 Error de conexión al subir evidencia: $e');
      return null;
    }
  }

  // Verificar si el servidor está disponible
  Future<bool> verificarServidorDisponible() async {
    try {
      debugPrint('🔍 Verificando servidor: $_serverUrl');
      
      final response = await http.get(
        Uri.parse('$_serverUrl/api/health'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      
      debugPrint('🏥 Health check: ${response.statusCode}');
      debugPrint('📄 Respuesta: ${response.body}');
      
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('❌ Servidor no disponible: $e');
      return false;
    }
  }

  // Obtener tamaño del archivo en MB
  double obtenerTamanoArchivo(File archivo) {
    final bytes = archivo.lengthSync();
    return bytes / (1024 * 1024); // Convertir a MB
  }

  // Validar que el archivo no sea demasiado grande
  bool validarTamano(File archivo, {double maxMB = 50.0}) {
    final tamano = obtenerTamanoArchivo(archivo);
    debugPrint('📏 Tamaño del archivo: $tamano MB (máx: $maxMB MB)');
    return tamano <= maxMB;
  }
}