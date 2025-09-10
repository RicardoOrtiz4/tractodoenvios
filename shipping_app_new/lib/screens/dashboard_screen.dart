import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shipping_app_new/models/envio_model.dart';
import 'package:shipping_app_new/services/auth_service.dart';
import 'package:shipping_app_new/screens/crear_envio_screen.dart';
import 'package:shipping_app_new/screens/detalle_envio_screen.dart';
import 'package:shipping_app_new/screens/reportes_screen.dart';
import 'package:shipping_app_new/screens/perfil_screen.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _authService = AuthService();
  final DatabaseReference _enviosRef = FirebaseDatabase.instance.ref().child('envios');
  
  List<EnvioModel> _todosEnvios = [];
  List<EnvioModel> _enviosDelDia = [];
  TipoEnvio? _filtroTipo;
  EstadoEnvio? _filtroEstado;
  bool _isLoading = true;
  
  DateTime _fechaSeleccionada = DateTime.now();
  bool _esHoy = true;

  @override
  void initState() {
    super.initState();
    _cargarEnvios();
  }

  void _cargarEnvios() {
    _enviosRef.onValue.listen((event) {
      if (event.snapshot.exists) {
        final enviosMap = event.snapshot.value as Map<dynamic, dynamic>;
        final List<EnvioModel> enviosList = [];

        enviosMap.forEach((key, value) {
          final envio = EnvioModel.fromMap(Map<String, dynamic>.from(value), key);
          enviosList.add(envio);
        });

        enviosList.sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));

        setState(() {
          _todosEnvios = enviosList;
          _filtrarEnviosPorFecha();
          _isLoading = false;
        });
      } else {
        setState(() {
          _todosEnvios = [];
          _enviosDelDia = [];
          _isLoading = false;
        });
      }
    });
  }

  void _filtrarEnviosPorFecha() {
    _enviosDelDia = _todosEnvios.where((envio) {
      return _esMismoDia(envio.fechaCreacion, _fechaSeleccionada);
    }).toList();
  }

  bool _esMismoDia(DateTime fecha1, DateTime fecha2) {
    return fecha1.year == fecha2.year &&
           fecha1.month == fecha2.month &&
           fecha1.day == fecha2.day;
  }

  void _cambiarDia(int dias) {
    setState(() {
      _fechaSeleccionada = _fechaSeleccionada.add(Duration(days: dias));
      _esHoy = _esMismoDia(_fechaSeleccionada, DateTime.now());
      _filtrarEnviosPorFecha();
      _limpiarFiltros();
    });
  }

  void _irAHoy() {
    setState(() {
      _fechaSeleccionada = DateTime.now();
      _esHoy = true;
      _filtrarEnviosPorFecha();
      _limpiarFiltros();
    });
  }

  List<EnvioModel> get _enviosFiltrados {
    List<EnvioModel> filtered = List.from(_enviosDelDia);

    // Filtrar por tipo
    if (_filtroTipo != null) {
      filtered = filtered.where((envio) => envio.tipoEnvio == _filtroTipo).toList();
    }

    // Filtrar por estado
    if (_filtroEstado != null) {
      filtered = filtered.where((envio) => envio.estado == _filtroEstado).toList();
    }

    return filtered;
  }

  void _limpiarFiltros() {
    setState(() {
      _filtroTipo = null;
      _filtroEstado = null;
    });
  }

  int get _pendientesCount => _enviosDelDia.where((e) => e.estado == EstadoEnvio.pendiente).length;
  int get _enviadosCount => _enviosDelDia.where((e) => e.estado == EstadoEnvio.enviado).length;
  int get _entregadosCount => _enviosDelDia.where((e) => e.estado == EstadoEnvio.entregado).length;
  int get _totalCount => _enviosDelDia.length;

  Future<void> _llamarCliente(String telefono) async {
    try {
      final Uri phoneUri = Uri(scheme: 'tel', path: telefono);
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al llamar: $e'),
          backgroundColor: const Color(0xFFFF5252),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool puedeEditar = _esHoy;
    final String tituloFecha = _esHoy 
        ? 'Envíos Hoy'
        : 'Envíos ${DateFormat('dd/MM/yyyy').format(_fechaSeleccionada)}';

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        title: Row(
          children: [
            Text(
              tituloFecha,
              style: const TextStyle(
                color: Color(0xFFE0E0E0),
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            if (!_isLoading) ...[
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _totalCount > 0 ? const Color(0xFF6C5CE7) : const Color(0xFF4A4A4A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_totalCount total',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!_esHoy)
            IconButton(
              icon: const Icon(Icons.today_rounded, color: Color(0xFF74B9FF)),
              tooltip: 'Ir a hoy',
              onPressed: _irAHoy,
            ),
          
          PopupMenuButton<String>(
            color: const Color(0xFF2A2A2A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'reportes',
                child: Row(
                  children: [
                    Icon(Icons.assessment_rounded, color: Color(0xFF74B9FF)),
                    SizedBox(width: 12),
                    Text('Reportes', style: TextStyle(color: Color(0xFFE0E0E0))),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'perfil',
                child: Row(
                  children: [
                    Icon(Icons.person_rounded, color: Color(0xFF00C853)),
                    SizedBox(width: 12),
                    Text('Mi Perfil', style: TextStyle(color: Color(0xFFE0E0E0))),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, color: Color(0xFFFF5252)),
                    SizedBox(width: 12),
                    Text('Cerrar Sesión', style: TextStyle(color: Color(0xFFFF5252))),
                  ],
                ),
              ),
            ],
            onSelected: (value) async {
              switch (value) {
                case 'reportes':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ReportesScreen()),
                  );
                  break;
                case 'perfil':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const PerfilScreen()),
                  );
                  break;
                case 'logout':
                  await _authService.signOut();
                  if (mounted) {
                    Navigator.of(context).pushReplacementNamed('/login');
                  }
                  break;
              }
            },
          ),
        ],
      ),
      
      body: Column(
        children: [
          // Control de navegación por días
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _esHoy ? const Color(0xFF2A2A2A) : const Color(0xFF1F1F1F),
              border: Border(bottom: BorderSide(color: const Color(0xFF3A3A3A).withOpacity(0.5))),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _cambiarDia(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                  tooltip: 'Día anterior',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF3A3A3A),
                    foregroundColor: const Color(0xFFE0E0E0),
                  ),
                ),
                
                Expanded(
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                          _esHoy ? 'HOY' : DateFormat('EEEE', 'es_ES').format(_fechaSeleccionada).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _esHoy ? const Color(0xFF74B9FF) : const Color(0xFFB0B0B0),
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('dd MMM yyyy', 'es_ES').format(_fechaSeleccionada),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _esHoy ? const Color(0xFF74B9FF) : const Color(0xFFE0E0E0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                IconButton(
                  onPressed: _esMismoDia(_fechaSeleccionada, DateTime.now()) 
                      ? null 
                      : () => _cambiarDia(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'Día siguiente',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF3A3A3A),
                    foregroundColor: const Color(0xFFE0E0E0),
                    disabledBackgroundColor: const Color(0xFF2A2A2A),
                    disabledForegroundColor: const Color(0xFF5A5A5A),
                  ),
                ),
              ],
            ),
          ),

          // Advertencia para días pasados
          if (!_esHoy)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFFF9800).withOpacity(0.15),
              child: const Row(
                children: [
                  Icon(Icons.history_rounded, color: Color(0xFFFF9800)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Viendo historial - Solo lectura',
                      style: TextStyle(
                        color: Color(0xFFFF9800),
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Resumen de estados
          if (!_isLoading && _enviosDelDia.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatCard('Total', _totalCount, const Color(0xFF6C5CE7)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('Pendientes', _pendientesCount, const Color(0xFFFF9800)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('Enviados', _enviadosCount, const Color(0xFF74B9FF)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('Entregados', _entregadosCount, const Color(0xFF00C853)),
                  ),
                ],
              ),
            ),

          // Filtros
          if (!_isLoading && _enviosDelDia.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text('Filtrar: ', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFFB0B0B0))),
                    const SizedBox(width: 8),
                    
                    // Filtro por estado
                    FilterChip(
                      label: const Text('Todos'),
                      selected: _filtroEstado == null && _filtroTipo == null,
                      onSelected: (_) => _limpiarFiltros(),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFF74B9FF).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroEstado == null && _filtroTipo == null
                            ? const Color(0xFF74B9FF)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroEstado == null && _filtroTipo == null
                            ? const Color(0xFF74B9FF)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    
                    FilterChip(
                      label: const Text('Pendientes'),
                      selected: _filtroEstado == EstadoEnvio.pendiente,
                      onSelected: (_) => _setFiltroEstado(EstadoEnvio.pendiente),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFFFF9800).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroEstado == EstadoEnvio.pendiente 
                            ? const Color(0xFFFF9800)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroEstado == EstadoEnvio.pendiente
                            ? const Color(0xFFFF9800)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    
                    FilterChip(
                      label: const Text('Enviados'),
                      selected: _filtroEstado == EstadoEnvio.enviado,
                      onSelected: (_) => _setFiltroEstado(EstadoEnvio.enviado),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFF74B9FF).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroEstado == EstadoEnvio.enviado 
                            ? const Color(0xFF74B9FF)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroEstado == EstadoEnvio.enviado
                            ? const Color(0xFF74B9FF)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    
                    FilterChip(
                      label: const Text('Entregados'),
                      selected: _filtroEstado == EstadoEnvio.entregado,
                      onSelected: (_) => _setFiltroEstado(EstadoEnvio.entregado),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFF00C853).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroEstado == EstadoEnvio.entregado 
                            ? const Color(0xFF00C853)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroEstado == EstadoEnvio.entregado
                            ? const Color(0xFF00C853)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(width: 16),
                    
                    // Filtro por tipo
                    FilterChip(
                      label: const Text('Embarques'),
                      selected: _filtroTipo == TipoEnvio.embarque,
                      onSelected: (_) => _setFiltroTipo(TipoEnvio.embarque),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFF6C5CE7).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroTipo == TipoEnvio.embarque 
                            ? const Color(0xFF6C5CE7)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroTipo == TipoEnvio.embarque
                            ? const Color(0xFF6C5CE7)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    
                    FilterChip(
                      label: const Text('Contraentregas'),
                      selected: _filtroTipo == TipoEnvio.contraentrega,
                      onSelected: (_) => _setFiltroTipo(TipoEnvio.contraentrega),
                      backgroundColor: const Color(0xFF2A2A2A),
                      selectedColor: const Color(0xFF6C757D).withOpacity(0.2),
                      labelStyle: TextStyle(
                        color: _filtroTipo == TipoEnvio.contraentrega 
                            ? const Color(0xFF6C757D)
                            : const Color(0xFFE0E0E0),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _filtroTipo == TipoEnvio.contraentrega
                            ? const Color(0xFF6C757D)
                            : const Color(0xFF4A4A4A).withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Lista de envíos
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF74B9FF),
                      strokeWidth: 3,
                    ),
                  )
                : _enviosFiltrados.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        color: const Color(0xFF74B9FF),
                        backgroundColor: const Color(0xFF2A2A2A),
                        onRefresh: () async => _cargarEnvios(),
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _enviosFiltrados.length,
                          itemBuilder: (context, index) {
                            final envio = _enviosFiltrados[index];
                            return _buildEnvioCard(envio, puedeEditar);
                          },
                        ),
                      ),
          ),
        ],
      ),

      // Botón flotante solo visible para hoy
      floatingActionButton: _esHoy ? FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const CrearEnvioScreen(),
            ),
          );
        },
        backgroundColor: const Color(0xFF74B9FF),
        foregroundColor: Colors.white,
        elevation: 6,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo Envío', style: TextStyle(fontWeight: FontWeight.w600)),
      ) : null,
    );
  }

  void _setFiltroTipo(TipoEnvio? tipo) {
    setState(() {
      _filtroTipo = _filtroTipo == tipo ? null : tipo;
    });
  }

  void _setFiltroEstado(EstadoEnvio? estado) {
    setState(() {
      _filtroEstado = _filtroEstado == estado ? null : estado;
    });
  }

  Widget _buildStatCard(String titulo, int cantidad, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          FittedBox(
            child: Text(
              cantidad.toString(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 10,
                color: color.withOpacity(0.8),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    String mensaje;
    String submensaje;
    IconData icono;
    
    if (_filtroTipo != null || _filtroEstado != null) {
      mensaje = 'No hay envíos con este filtro';
      submensaje = 'Prueba con otro filtro o limpia los filtros actuales';
      icono = Icons.filter_list_off_rounded;
    } else {
      mensaje = _esHoy ? 'No hay envíos para hoy' : 'No hay envíos en esta fecha';
      submensaje = _esHoy ? 'Toca el botón + para crear el primer envío' : 'Selecciona otra fecha';
      icono = _esHoy ? Icons.local_shipping_outlined : Icons.history_rounded;
    }
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF74B9FF).withOpacity(0.2),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                icono,
                size: 48,
                color: const Color(0xFF74B9FF),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              mensaje,
              style: const TextStyle(
                fontSize: 18,
                color: Color(0xFFE0E0E0),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              submensaje,
              style: const TextStyle(
                color: Color(0xFFB0B0B0),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            if (_filtroTipo != null || _filtroEstado != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _limpiarFiltros,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C5CE7),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Limpiar filtros'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEnvioCard(EnvioModel envio, bool puedeEditar) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFF2A2A2A),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: envio.colorTarjeta.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => DetalleEnvioScreen(
                envio: envio,
                soloLectura: !puedeEditar,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [
                envio.colorTarjeta.withOpacity(0.1),
                Colors.transparent,
              ],
              stops: const [0.0, 0.7],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header del card con tipo de envío y estado
                Row(
                  children: [
                    // Indicador de tipo de envío
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: envio.colorTarjeta,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: envio.colorTarjeta.withOpacity(0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        envio.etiquetaTipo,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // Indicadores visuales con mejor contraste
                    if (envio.indicadores.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A3A3A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF74B9FF).withOpacity(0.3),
                          ),
                        ),
                        child: Text(
                          envio.indicadores,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF74B9FF),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    
                    const Spacer(),
                    
                    // Estado del envío con mejor visibilidad
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: envio.estado.color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: envio.estado.color.withOpacity(0.6), width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: envio.estado.color,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: envio.estado.color.withOpacity(0.5),
                                  blurRadius: 3,
                               ),
                             ],
                           ),
                         ),
                         const SizedBox(width: 6),
                         Text(
                           envio.estado.displayName,
                           style: TextStyle(
                             fontSize: 12,
                             color: envio.estado.color,
                             fontWeight: FontWeight.w800,
                           ),
                         ),
                       ],
                     ),
                   ),
                   
                   if (!puedeEditar) ...[
                     const SizedBox(width: 8),
                     const Icon(Icons.history_rounded, size: 16, color: Color(0xFFB0B0B0)),
                   ],
                 ],
               ),
               
               const SizedBox(height: 12),
               
               // Información principal
               Row(
                 children: [
                   Expanded(
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         // Teléfono
                         Row(
                           children: [
                             const Icon(Icons.phone_rounded, size: 16, color: Color(0xFF00C853)),
                             const SizedBox(width: 6),
                             Text(
                               envio.telefono,
                               style: const TextStyle(
                                 color: Color(0xFFE0E0E0),
                                 fontWeight: FontWeight.w600,
                                 fontSize: 16,
                               ),
                             ),
                           ],
                         ),
                         const SizedBox(height: 6),
                         
                         // Dirección
                         Row(
                           children: [
                             Icon(
                               envio.esOcurre ? Icons.business_rounded : Icons.location_on_rounded, 
                               size: 16, 
                               color: const Color(0xFF74B9FF)
                             ),
                             const SizedBox(width: 6),
                             Expanded(
                               child: Text(
                                 envio.direccion,
                                 style: const TextStyle(
                                   color: Color(0xFFB0B0B0),
                                   fontSize: 14,
                                 ),
                                 maxLines: 1,
                                 overflow: TextOverflow.ellipsis,
                               ),
                             ),
                           ],
                         ),
                         const SizedBox(height: 6),
                         
                         // Descripción
                         Text(
                           envio.descripcion,
                           style: const TextStyle(
                             color: Color(0xFF9E9E9E),
                             fontSize: 13,
                           ),
                           maxLines: 2,
                           overflow: TextOverflow.ellipsis,
                         ),
                       ],
                     ),
                   ),
                   
                   // Botón de llamar
                   Container(
                     decoration: BoxDecoration(
                       color: const Color(0xFF00C853).withOpacity(0.2),
                       borderRadius: BorderRadius.circular(12),
                     ),
                     child: IconButton(
                       icon: const Icon(Icons.call_rounded, color: Color(0xFF00C853), size: 20),
                       onPressed: () => _llamarCliente(envio.telefono),
                       tooltip: 'Llamar',
                     ),
                   ),
                 ],
               ),
               
               const SizedBox(height: 8),
               
               // Footer con fecha
               Row(
                 children: [
                   Icon(Icons.access_time_rounded, size: 12, color: const Color(0xFF9E9E9E)),
                   const SizedBox(width: 4),
                   Text(
                     'Creado: ${DateFormat('dd/MM HH:mm').format(envio.fechaCreacion)}',
                     style: const TextStyle(
                       fontSize: 11,
                       color: Color(0xFF9E9E9E),
                     ),
                   ),
                 ],
               ),
             ],
           ),
         ),
       ),
     ),
   );
 }

}