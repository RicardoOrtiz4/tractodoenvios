import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shipping_app_new/models/envio_model.dart';
import 'package:shipping_app_new/screens/evidencia_dialogo.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

class DetalleEnvioScreen extends StatefulWidget {
  final EnvioModel envio;
  final bool soloLectura;

  const DetalleEnvioScreen({
    super.key,
    required this.envio,
    this.soloLectura = false,
  });

  @override
  State<DetalleEnvioScreen> createState() => _DetalleEnvioScreenState();
}

class _DetalleEnvioScreenState extends State<DetalleEnvioScreen> with TickerProviderStateMixin {
  final DatabaseReference _enviosRef = FirebaseDatabase.instance.ref().child('envios');
  late EnvioModel _envio;
  bool _isUpdating = false;

  // Controladores de animación
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _envio = widget.envio;
    _initializeAnimations();
    _escucharCambios();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut)
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));
    
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _escucharCambios() {
    _enviosRef.child(_envio.id).onValue.listen((event) {
      if (event.snapshot.exists && mounted) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        setState(() {
          _envio = EnvioModel.fromMap(data, _envio.id);
        });
      }
    });
  }

  // Reemplazar el método _cambiarEstado en detalle_envio_screen.dart
Future<void> _cambiarEstado(EstadoEnvio nuevoEstado) async {
  if (_isUpdating) return;

  // Si va a cambiar a "entregado", solicitar evidencia primero
  if (nuevoEstado == EstadoEnvio.entregado) {
    final evidenciaSubida = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => EvidenciaDialog(
        envioId: _envio.id,
        telefono: _envio.telefono,
      ),
    );

    // Si no se subió evidencia, cancelar el cambio de estado
    if (evidenciaSubida != true) {
      _mostrarSnackBar(
        'Se requiere evidencia para marcar como entregado',
        const Color(0xFFFF9800),
      );
      return;
    }
  }

  setState(() {
    _isUpdating = true;
  });

  try {
    final now = DateTime.now();
    Map<String, dynamic> updates = {
      'estado': nuevoEstado.toString(),
    };

    switch (nuevoEstado) {
      case EstadoEnvio.enviado:
        updates['fecha_enviado'] = now.toIso8601String();
        break;
      case EstadoEnvio.entregado:
        if (_envio.fechaEnviado == null) {
          updates['fecha_enviado'] = now.toIso8601String();
        }
        updates['fecha_entregado'] = now.toIso8601String();
        break;
      case EstadoEnvio.pendiente:
        updates['fecha_enviado'] = null;
        updates['fecha_entregado'] = null;
        break;
    }

    await _enviosRef.child(_envio.id).update(updates);

    if (mounted) {
      _mostrarSnackBar(
        'Estado cambiado a ${nuevoEstado.displayName}',
        const Color(0xFF00C853),
      );
    }
  } catch (e) {
    if (mounted) {
      _mostrarSnackBar(
        'Error al cambiar estado: $e', 
        const Color(0xFFFF5252),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isUpdating = false;
      });
    }
  }
}

  Future<void> _llamarCliente() async {
    try {
      final Uri phoneUri = Uri(scheme: 'tel', path: _envio.telefono);
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        _mostrarSnackBar(
          'No se puede abrir la aplicación de teléfono', 
          const Color(0xFFFF9800),
        );
      }
    } catch (e) {
      _mostrarSnackBar(
        'Error al intentar llamar: $e', 
        const Color(0xFFFF5252),
      );
    }
  }

  Future<void> _abrirMaps() async {
    try {
      final String query = Uri.encodeComponent(_envio.direccion);
      final Uri mapsUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
      
      if (await canLaunchUrl(mapsUri)) {
        await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
      } else {
        _mostrarSnackBar(
          'No se puede abrir Maps', 
          const Color(0xFFFF9800),
        );
      }
    } catch (e) {
      _mostrarSnackBar(
        'Error al abrir Maps: $e', 
        const Color(0xFFFF5252),
      );
    }
  }

  void _mostrarDialogoNotas() {
    final notasController = TextEditingController(text: _envio.notas ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.note_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Notas del Envío', style: TextStyle(color: Color(0xFFE0E0E0))),
          ],
        ),
        content: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3)),
            color: const Color(0xFF3A3A3A),
          ),
          child: TextField(
            controller: notasController,
            maxLines: 4,
            maxLength: 500,
            style: const TextStyle(color: Color(0xFFE0E0E0)),
            decoration: const InputDecoration(
              hintText: 'Agregar notas o comentarios...',
              hintStyle: TextStyle(color: Color(0xFF9E9E9E)),
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(16),
              counterStyle: TextStyle(color: Color(0xFF9E9E9E)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ElevatedButton(
              onPressed: () async {
                try {
                  await _enviosRef.child(_envio.id).update({
                    'notas': notasController.text.trim().isEmpty
                        ? null
                        : notasController.text.trim(),
                  });
                  
                  if (mounted) {
                    Navigator.pop(context);
                    _mostrarSnackBar(
                      'Notas actualizadas', 
                      const Color(0xFF00C853),
                    );
                  }
                } catch (e) {
                  _mostrarSnackBar(
                    'Error al guardar notas: $e', 
                    const Color(0xFFFF5252),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
              ),
              child: const Text('Guardar', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarConfirmacionEliminacion() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFF5252).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_rounded, color: Color(0xFFFF5252), size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Eliminar Envío', style: TextStyle(color: Color(0xFFE0E0E0))),
          ],
        ),
        content: Text(
          '¿Estás seguro de que quieres eliminar este envío?',
          style: const TextStyle(color: Color(0xFFB0B0B0)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFF5252),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ElevatedButton(
              onPressed: () async {
                try {
                  await _enviosRef.child(_envio.id).remove();
                  if (mounted) {
                    Navigator.pop(context);
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Envío eliminado'),
                        backgroundColor: const Color(0xFFFF5252),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        margin: const EdgeInsets.all(16),
                      ),
                    );
                  }
                } catch (e) {
                  _mostrarSnackBar(
                    'Error al eliminar envío: $e', 
                    const Color(0xFFFF5252),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
              ),
              child: const Text('Eliminar', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarSnackBar(String mensaje, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _formatearFechaHora(DateTime fecha) {
    return DateFormat('dd/MM/yyyy HH:mm').format(fecha);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            _buildModernAppBar(),
            
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildModernTipoCard(),
                          const SizedBox(height: 20),
                          _buildModernSeccionInfo('Información de Contacto', [
                            _buildModernInfoTile(
                              icon: Icons.phone_rounded,
                              titulo: 'Teléfono',
                              contenido: _envio.telefono,
                              onTap: _llamarCliente,
                              trailing: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00C853).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.call_rounded, color: Color(0xFF00C853), size: 18),
                              ),
                              color: const Color(0xFF00C853),
                            ),
                            _buildModernInfoTile(
                              icon: _envio.esOcurre ? Icons.business_rounded : Icons.location_on_rounded,
                              titulo: _envio.esOcurre ? 'Dirección (Ocurre) 🏢' : 'Dirección',
                              contenido: _envio.direccion,
                              onTap: _abrirMaps,
                              trailing: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF74B9FF).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.map_rounded, color: Color(0xFF74B9FF), size: 18),
                              ),
                              color: const Color(0xFF74B9FF),
                            ),
                          ]),
                          
                          const SizedBox(height: 20),
                          
                          _buildModernSeccionInfo('Información del Envío', [
                            _buildModernInfoTile(
                              icon: Icons.inventory_rounded,
                              titulo: 'Descripción',
                              contenido: _envio.descripcion,
                              color: const Color(0xFFFF9800),
                            ),
                            if (_envio.tipoEnvio == TipoEnvio.embarque && _envio.paqueteria != null)
                              _buildModernInfoTile(
                                icon: Icons.local_shipping_rounded,
                                titulo: 'Paquetería',
                                contenido: _envio.paqueteria!.displayName,
                                color: _envio.paqueteria!.color,
                              ),
                            if (_envio.requiereFactura)
                              _buildModernInfoTile(
                                icon: Icons.receipt_rounded,
                                titulo: 'Facturación 🧾',
                                contenido: 'Requiere factura',
                                color: const Color(0xFF9C27B0),
                              ),
                          ]),
                          
                          const SizedBox(height: 20),
                          
                          _buildTiemposSection(),
                          
                          const SizedBox(height: 20),
                          
                          if (_envio.notas?.isNotEmpty == true)
                            _buildNotasSection(),
                          
                          const SizedBox(height: 32),
                          
                          if (!widget.soloLectura) _buildModernBotonesAccion(),
                          
                          if (widget.soloLectura) _buildSoloLecturaInfo(),
                          
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernAppBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF1F1F1F),
        border: Border(bottom: BorderSide(color: Color(0xFF3A3A3A), width: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFFE0E0E0)),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          
          const SizedBox(width: 16),
          
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _envio.telefono,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE0E0E0),
                  ),
                ),
                Text(
                  _envio.tipoEnvio.displayName,
                  style: TextStyle(
                    fontSize: 14,
                    color: _envio.colorTarjeta,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          
          if (widget.soloLectura) ...[
            Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF5A5A5A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'HISTORIAL',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: Icon(
                Icons.note_rounded,
                color: _envio.notas?.isNotEmpty == true 
                  ? const Color(0xFFFF9800)
                  : const Color(0xFFE0E0E0),
              ),
              tooltip: widget.soloLectura ? 'Notas (solo lectura)' : 'Notas',
              onPressed: widget.soloLectura ? null : _mostrarDialogoNotas,
            ),
          ),
          
          if (!widget.soloLectura)
            Container(
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: Color(0xFFE0E0E0)),
                color: const Color(0xFF2A2A2A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'eliminar',
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF5252).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.delete_rounded, color: Color(0xFFFF5252), size: 18),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Eliminar', 
                            style: TextStyle(
                              color: Color(0xFFFF5252), 
                              fontWeight: FontWeight.w500
                            )
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                onSelected: (value) {
                  if (value == 'eliminar') {
                    _mostrarConfirmacionEliminacion();
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildModernTipoCard() {
    Color color = _envio.colorTarjeta;
    String texto = _envio.estado.displayName;
    IconData icono = Icons.pending_rounded;

    switch (_envio.estado) {
      case EstadoEnvio.pendiente:
        icono = Icons.pending_rounded;
        break;
      case EstadoEnvio.enviado:
        icono = Icons.local_shipping_rounded;
        break;
      case EstadoEnvio.entregado:
        icono = Icons.check_circle_rounded;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            spreadRadius: 2,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: color, size: 32),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  Text(
                    _envio.etiquetaTipo,
                    style: TextStyle(
                      fontSize: 14,
                      color: color.withOpacity(0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_envio.indicadores.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _envio.indicadores,
                style: TextStyle(
                  fontSize: 16,
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModernSeccionInfo(String titulo, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE0E0E0),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF3A3A3A)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                spreadRadius: 0,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildModernInfoTile({
    required IconData icon,
    required String titulo,
    required String contenido,
    required Color color,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withOpacity(0.1),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Color(0xFF9E9E9E),
          ),
        ),
        subtitle: Text(
          contenido,
          style: TextStyle(
            fontSize: 16,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: trailing,
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _buildTiemposSection() {
    return _buildModernSeccionInfo('Tiempos del Envío', [
      _buildModernInfoTile(
        icon: Icons.add_circle_rounded,
        titulo: 'Fecha de creación',
        contenido: _formatearFechaHora(_envio.fechaCreacion),
        color: const Color(0xFF00C853),
      ),
      if (_envio.fechaEnviado != null)
        _buildModernInfoTile(
          icon: Icons.local_shipping_rounded,
          titulo: 'Fecha de envío',
          contenido: _formatearFechaHora(_envio.fechaEnviado!),
          color: const Color(0xFF6C5CE7),
        ),
      if (_envio.fechaEntregado != null)
        _buildModernInfoTile(
          icon: Icons.check_circle_rounded,
          titulo: 'Fecha de entrega',
          contenido: _formatearFechaHora(_envio.fechaEntregado!),
          color: const Color(0xFF00C853),
        ),
    ]);
  }

  Widget _buildNotasSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Notas',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE0E0E0),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF6C5CE7).withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C5CE7).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.note_rounded, color: Color(0xFF6C5CE7), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _envio.notas!,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFFE0E0E0),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildModernBotonesAccion() {
    List<Widget> botones = [];

    switch (_envio.estado) {
      case EstadoEnvio.pendiente:
        botones.add(
          Expanded(
            child: _buildGradientButton(
              onPressed: _isUpdating ? null : () => _cambiarEstado(EstadoEnvio.enviado),
              icon: Icons.local_shipping_rounded,
              label: 'Marcar como Enviado',
              gradient: LinearGradient(colors: [_envio.colorTarjeta, _envio.colorTarjeta.withOpacity(0.8)]),
            ),
          ),
        );
        break;
        
      case EstadoEnvio.enviado:
        botones.addAll([
          Expanded(
            child: _buildOutlineButton(
              onPressed: _isUpdating ? null : () => _cambiarEstado(EstadoEnvio.pendiente),
              icon: Icons.undo_rounded,
              label: 'Volver a Pendiente',
              color: const Color(0xFFFF9800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildGradientButton(
              onPressed: _isUpdating ? null : () => _cambiarEstado(EstadoEnvio.entregado),
              icon: Icons.check_circle_rounded,
              label: 'Marcar Entregado',
              gradient: const LinearGradient(colors: [Color(0xFF00C853), Color(0xFF4CAF50)]),
            ),
          ),
        ]);
        break;
        
      case EstadoEnvio.entregado:
        botones.add(
          Expanded(
            child: _buildOutlineButton(
              onPressed: _isUpdating ? null : () => _cambiarEstado(EstadoEnvio.enviado),
              icon: Icons.undo_rounded,
              label: 'Volver a Enviado',
              color: const Color(0xFF6C5CE7),
            ),
          ),
        );
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Acciones',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE0E0E0),
          ),
        ),
        const SizedBox(height: 16),
        if (_isUpdating)
          const Center(
            child: Column(
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6C5CE7)),
                  strokeWidth: 3,
                ),
                SizedBox(height: 16),
                Text(
                  'Actualizando estado...',
                  style: TextStyle(
                    color: Color(0xFF6C5CE7),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else
          Row(children: botones),
      ],
    );
  }

  Widget _buildGradientButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required LinearGradient gradient,
  }) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        gradient: onPressed != null ? gradient : const LinearGradient(colors: [Color(0xFF424242), Color(0xFF616161)]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: onPressed != null ? [
          BoxShadow(
            color: gradient.colors.first.withOpacity(0.4),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ] : null,
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildOutlineButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 2),
      ),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildSoloLecturaInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF5A5A5A)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF5A5A5A),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.info_outline_rounded, color: Color(0xFFB0B0B0), size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Este envío es del historial y no puede ser modificado',
              style: TextStyle(
                color: Color(0xFFB0B0B0),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }}