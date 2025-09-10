// Agregar este widget al detalle_envio_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class EvidenciasViewerWidget extends StatefulWidget {
  final String envioId;
  
  const EvidenciasViewerWidget({
    super.key,
    required this.envioId,
  });

  @override
  State<EvidenciasViewerWidget> createState() => _EvidenciasViewerWidgetState();
}

class _EvidenciasViewerWidgetState extends State<EvidenciasViewerWidget> {
  List<Map<String, dynamic>> _evidencias = [];
  bool _isLoading = false;
  String? _envioIdLegible;
  
  // 🔥 CAMBIAR POR TU URL DE NGROK O SERVIDOR
  static const String _serverUrl = 'https://tu-url-ngrok.ngrok-free.app';
  
  @override
  void initState() {
    super.initState();
    _cargarEvidencias();
  }

  Future<void> _cargarEvidencias() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.get(
        Uri.parse('$_serverUrl/api/evidencias/envio/${widget.envioId}'),
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'TracTodo-App/1.0.0', // Header personalizado
          'bypass-tunnel-reminder': 'true', // Bypass LocalTunnel
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _evidencias = List<Map<String, dynamic>>.from(data['evidencias'] ?? []);
          _envioIdLegible = data['envio_id_legible'];
        });
      } else {
        debugPrint('Error al cargar evidencias: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error de conexión al cargar evidencias: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.all(20),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF6C5CE7)),
              SizedBox(height: 12),
              Text(
                'Cargando evidencias...',
                style: TextStyle(color: Color(0xFFB0B0B0)),
              ),
            ],
          ),
        ),
      );
    }

    if (_evidencias.isEmpty) {
      return const SizedBox.shrink(); // No mostrar nada si no hay evidencias
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        
        // Header con información
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF00C853).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.verified_rounded, color: Color(0xFF00C853), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Evidencias de Entrega',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE0E0E0),
                    ),
                  ),
                  if (_envioIdLegible != null)
                    Text(
                      'ID: $_envioIdLegible • ${_evidencias.length} evidencia${_evidencias.length != 1 ? "s" : ""}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF00C853),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: _cargarEvidencias,
              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF9E9E9E)),
              tooltip: 'Actualizar',
            ),
          ],
        ),
        
        const SizedBox(height: 16),
        
        // Grid de evidencias
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _evidencias.length,
            itemBuilder: (context, index) {
              final evidencia = _evidencias[index];
              return _buildEvidenciaItem(evidencia, index);
            },
          ),
        ),
        
        const SizedBox(height: 12),
        
        // Información adicional
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF00C853).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF00C853).withOpacity(0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: Color(0xFF00C853), size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Evidencias almacenadas de forma segura. Toca para ver en pantalla completa.',
                  style: TextStyle(
                    fontSize: 11,
                    color: const Color(0xFF00C853).withOpacity(0.9),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEvidenciaItem(Map<String, dynamic> evidencia, int index) {
    final esVideo = evidencia['tipo_evidencia'] == 'video';
    final timestamp = DateTime.parse(evidencia['timestamp_servidor']);
    final tamanoMB = (evidencia['size'] / (1024 * 1024)).toFixed(1);
    
    return Container(
      width: 100,
      margin: const EdgeInsets.only(right: 12),
      child: GestureDetector(
        onTap: () => _verEvidenciaCompleta(evidencia),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF00C853).withOpacity(0.3), width: 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00C853).withOpacity(0.2),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              // Preview de la evidencia
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                    color: Color(0xFF3A3A3A),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: esVideo
                        ? Container(
                            color: Colors.black87,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.play_circle_outline,
                                  color: Color(0xFF00C853),
                                  size: 30,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'VIDEO',
                                  style: TextStyle(
                                    color: const Color(0xFF00C853),
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Stack(
                            children: [
                              Image.network(
                                '$_serverUrl/api/evidencias/view/$_envioIdLegible/${evidencia['filename']}',
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Container(
                                    color: const Color(0xFF3A3A3A),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF00C853),
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: const Color(0xFF3A3A3A),
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.image_not_supported,
                                          color: Color(0xFF9E9E9E),
                                          size: 20,
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          'Error',
                                          style: TextStyle(
                                            color: Color(0xFF9E9E9E),
                                            fontSize: 8,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              // Indicador de imagen
                              Positioned(
                                top: 4,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00C853),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera,
                                    color: Colors.white,
                                    size: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              
              // Footer con información
              Container(
                padding: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    // Tipo y número
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          esVideo ? Icons.videocam_rounded : Icons.photo_camera_rounded,
                          color: const Color(0xFF00C853),
                          size: 12,
                        ),
                        Text(
                          '#${index + 1}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF00C853),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    // Hora y tamaño
                    Column(
                      children: [
                        Text(
                          DateFormat('HH:mm').format(timestamp),
                          style: const TextStyle(
                            fontSize: 9,
                            color: Color(0xFF9E9E9E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${tamanoMB}MB',
                          style: const TextStyle(
                            fontSize: 8,
                            color: Color(0xFF707070),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _verEvidenciaCompleta(Map<String, dynamic> evidencia) {
    final esVideo = evidencia['tipo_evidencia'] == 'video';
    final timestamp = DateTime.parse(evidencia['timestamp_servidor']);
    final tamanoMB = (evidencia['size'] / (1024 * 1024)).toFixed(2);
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF00C853).withOpacity(0.3), width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header del modal
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF00C853), Color(0xFF4CAF50)],
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        esVideo ? Icons.videocam_rounded : Icons.photo_camera_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Evidencia ${esVideo ? 'Video' : 'Foto'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'ID: $_envioIdLegible',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              
              // Contenido principal
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Vista de la evidencia
                      Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.6,
                          maxWidth: double.infinity,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.black87,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: esVideo
                              ? SizedBox(
                                  height: 200,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.play_circle_outline,
                                        color: Color(0xFF00C853),
                                        size: 60,
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'VIDEO DE EVIDENCIA',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        evidencia['filename'],
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                )
                              : InteractiveViewer(
                                  child: Image.network(
                                    '$_serverUrl/api/evidencias/view/$_envioIdLegible/${evidencia['filename']}',
                                    fit: BoxFit.contain,
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return SizedBox(
                                        height: 200,
                                        child: Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              CircularProgressIndicator(
                                                color: const Color(0xFF00C853),
                                                value: loadingProgress.expectedTotalBytes != null
                                                    ? loadingProgress.cumulativeBytesLoaded /
                                                        loadingProgress.expectedTotalBytes!
                                                    : null,
                                              ),
                                              const SizedBox(height: 16),
                                              const Text(
                                                'Cargando imagen...',
                                                style: TextStyle(color: Colors.white70),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) {
                                      return SizedBox(
                                        height: 200,
                                        child: const Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.error_outline,
                                              color: Colors.red,
                                              size: 48,
                                            ),
                                            SizedBox(height: 12),
                                            Text(
                                              'Error al cargar la imagen',
                                              style: TextStyle(color: Colors.white70),
                                            ),
                                            Text(
                                              'Verifica la conexión al servidor',
                                              style: TextStyle(
                                                color: Colors.white54,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Información detallada
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A2A2A),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            _buildInfoRow('📅 Fecha y hora:', DateFormat('dd/MM/yyyy HH:mm:ss').format(timestamp)),
                            const SizedBox(height: 8),
                            _buildInfoRow('📱 Teléfono:', evidencia['telefono'] ?? 'N/A'),
                            const SizedBox(height: 8),
                            _buildInfoRow('📦 Tipo:', esVideo ? 'Video de evidencia' : 'Foto de evidencia'),
                            const SizedBox(height: 8),
                            _buildInfoRow('💾 Tamaño:', '$tamanoMB MB'),
                            const SizedBox(height: 8),
                            _buildInfoRow('📂 Archivo:', evidencia['filename']),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              // Footer con botón
              Container(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00C853), Color(0xFF4CAF50)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
                      label: const Text(
                        'Evidencia Verificada',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String titulo, String valor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            titulo,
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            valor,
            style: const TextStyle(
              color: Color(0xFFE0E0E0),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
