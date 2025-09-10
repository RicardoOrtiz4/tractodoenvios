import 'dart:io';
import 'package:flutter/material.dart';
import '../services/evidencia_service.dart';

class EvidenciaDialog extends StatefulWidget {
  final String envioId;
  final String telefono;
  final VoidCallback? onEvidenciaSubida;

  const EvidenciaDialog({
    super.key,
    required this.envioId,
    required this.telefono,
    this.onEvidenciaSubida,
  });

  @override
  State<EvidenciaDialog> createState() => _EvidenciaDialogState();
}

class _EvidenciaDialogState extends State<EvidenciaDialog> with TickerProviderStateMixin {
  final EvidenciaService _evidenciaService = EvidenciaService();
  
  File? _archivoSeleccionado;
  bool _isUploading = false;
  bool _servidorDisponible = false;
  String _tipoArchivo = 'foto'; // 'foto' o 'video'
  
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut)
    );
    
    _verificarServidor();
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _verificarServidor() async {
    final disponible = await _evidenciaService.verificarServidorDisponible();
    setState(() {
      _servidorDisponible = disponible;
    });
  }

  Future<void> _solicitarPermisos() async {
    final permisos = await _evidenciaService.solicitarPermisos();
    if (!permisos) {
      _mostrarError('Se necesitan permisos de cámara y almacenamiento');
    }
  }

  Future<void> _capturarFoto() async {
    await _solicitarPermisos();
    
    final archivo = await _evidenciaService.capturarFoto();
    if (archivo != null) {
      // Comprimir imagen si es necesario
      final archivoComprimido = await _evidenciaService.comprimirImagen(archivo);
      
      setState(() {
        _archivoSeleccionado = archivoComprimido;
        _tipoArchivo = 'foto';
      });
    }
  }

  Future<void> _capturarVideo() async {
    await _solicitarPermisos();
    
    final archivo = await _evidenciaService.capturarVideo();
    if (archivo != null) {
      // Validar tamaño del video
      if (!_evidenciaService.validarTamano(archivo, maxMB: 100.0)) {
        _mostrarError('El video es demasiado grande (máx. 100MB)');
        return;
      }
      
      setState(() {
        _archivoSeleccionado = archivo;
        _tipoArchivo = 'video';
      });
    }
  }

  Future<void> _seleccionarArchivo(bool esVideo) async {
    final archivo = await _evidenciaService.seleccionarArchivo(esVideo: esVideo);
    if (archivo != null) {
      // Validar tamaño
      if (!_evidenciaService.validarTamano(archivo, maxMB: esVideo ? 100.0 : 50.0)) {
        _mostrarError('El archivo es demasiado grande');
        return;
      }
      
      setState(() {
        _archivoSeleccionado = archivo;
        _tipoArchivo = esVideo ? 'video' : 'foto';
      });
    }
  }

  Future<void> _subirEvidencia() async {
    if (_archivoSeleccionado == null) {
      _mostrarError('Selecciona una foto o video');
      return;
    }

    if (!_servidorDisponible) {
      _mostrarError('El servidor no está disponible');
      return;
    }

    setState(() {
      _isUploading = true;
    });

    try {
      final url = await _evidenciaService.subirEvidencia(
        archivo: _archivoSeleccionado!,
        envioId: widget.envioId,
        telefono: widget.telefono,
        tipoEvidencia: _tipoArchivo,
      );

      if (url != null) {
        // Evidencia subida exitosamente
        Navigator.pop(context, true);
        widget.onEvidenciaSubida?.call();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text('Evidencia ${_tipoArchivo == 'foto' ? 'foto' : 'video'} subida correctamente'),
              ],
            ),
            backgroundColor: const Color(0xFF00C853),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      } else {
        _mostrarError('Error al subir la evidencia');
      }
    } catch (e) {
      _mostrarError('Error de conexión: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(mensaje)),
          ],
        ),
        backgroundColor: const Color(0xFFFF5252),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String _formatearTamano(double mb) {
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 600),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF3A3A3A)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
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
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'Evidencia de Entrega',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context, false),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),

              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Estado del servidor
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _servidorDisponible 
                              ? const Color(0xFF00C853).withOpacity(0.1)
                              : const Color(0xFFFF5252).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _servidorDisponible 
                                ? const Color(0xFF00C853).withOpacity(0.3)
                                : const Color(0xFFFF5252).withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _servidorDisponible ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                              color: _servidorDisponible ? const Color(0xFF00C853) : const Color(0xFFFF5252),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _servidorDisponible ? 'Servidor conectado' : 'Servidor desconectado',
                              style: TextStyle(
                                color: _servidorDisponible ? const Color(0xFF00C853) : const Color(0xFFFF5252),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: _verificarServidor,
                              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF9E9E9E)),
                              tooltip: 'Verificar conexión',
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Información
                      const Text(
                        'Toma o selecciona una foto/video como evidencia de la entrega exitosa',
                        style: TextStyle(
                          color: Color(0xFFB0B0B0),
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 24),

                      // Opciones de captura
                      Row(
                        children: [
                          Expanded(
                            child: _buildOpcionCaptura(
                              icon: Icons.camera_alt_rounded,
                              titulo: 'Tomar Foto',
                              onTap: _capturarFoto,
                              color: const Color(0xFF00C853),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildOpcionCaptura(
                              icon: Icons.videocam_rounded,
                              titulo: 'Grabar Video',
                              onTap: _capturarVideo,
                              color: const Color(0xFFFF5722),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Opciones de selección
                      Row(
                        children: [
                          Expanded(
                            child: _buildOpcionCaptura(
                              icon: Icons.photo_library_rounded,
                              titulo: 'Seleccionar Foto',
                              onTap: () => _seleccionarArchivo(false),
                              color: const Color(0xFF6C5CE7),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildOpcionCaptura(
                              icon: Icons.video_library_rounded,
                              titulo: 'Seleccionar Video',
                              onTap: () => _seleccionarArchivo(true),
                              color: const Color(0xFF74B9FF),
                            ),
                          ),
                        ],
                      ),

                      // Vista previa del archivo seleccionado
                      if (_archivoSeleccionado != null) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A3A3A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _tipoArchivo == 'foto' ? Icons.image_rounded : Icons.videocam_rounded,
                                    color: const Color(0xFF74B9FF),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _tipoArchivo == 'foto' ? 'Foto seleccionada' : 'Video seleccionado',
                                      style: const TextStyle(
                                        color: Color(0xFFE0E0E0),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _archivoSeleccionado = null;
                                      });
                                    },
                                    icon: const Icon(Icons.delete_rounded, color: Color(0xFFFF5252)),
                                    tooltip: 'Eliminar',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    'Tamaño: ${_formatearTamano(_evidenciaService.obtenerTamanoArchivo(_archivoSeleccionado!))}',
                                    style: const TextStyle(
                                      color: Color(0xFF9E9E9E),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Botones de acción
              Container(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isUploading ? null : () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(color: Color(0xFF4A4A4A)),
                          foregroundColor: const Color(0xFFE0E0E0),
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00C853), Color(0xFF4CAF50)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton(
                          onPressed: _isUploading || _archivoSeleccionado == null || !_servidorDisponible
                              ? null
                              : _subirEvidencia,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isUploading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Text(
                                  'Subir Evidencia',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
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

  Widget _buildOpcionCaptura({
    required IconData icon,
    required String titulo,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isUploading ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 8),
                Text(
                  titulo,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}