import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../models/envio_model.dart';

class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> with TickerProviderStateMixin {
  final DatabaseReference _enviosRef = FirebaseDatabase.instance.ref().child('envios');
  final DatabaseReference _reportesRef = FirebaseDatabase.instance.ref().child('reportes_diarios');
  
  late TabController _tabController;
  
  // Para reporte manual
  DateTime _fechaInicio = DateTime.now().subtract(const Duration(days: 7));
  DateTime _fechaFin = DateTime.now();
  List<EnvioModel> _envios = [];
  bool _isLoading = false;

  // Para reportes automáticos
  List<ReporteAutomatico> _reportesAutomaticos = [];
  bool _isLoadingReportes = true;

  // Controladores de animación
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initializeAnimations();
    _cargarDatos();
    _cargarReportesAutomaticos();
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
    _tabController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await _enviosRef.get();
      
      if (snapshot.exists) {
        final enviosMap = snapshot.value as Map<dynamic, dynamic>;
        final List<EnvioModel> todosEnvios = [];

        enviosMap.forEach((key, value) {
          final envio = EnvioModel.fromMap(Map<String, dynamic>.from(value), key);
          todosEnvios.add(envio);
        });

        final enviosFiltrados = todosEnvios.where((envio) {
          return envio.fechaCreacion.isAfter(_fechaInicio.subtract(const Duration(days: 1))) &&
                 envio.fechaCreacion.isBefore(_fechaFin.add(const Duration(days: 1)));
        }).toList();

        enviosFiltrados.sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));

        setState(() {
          _envios = enviosFiltrados;
        });
      } else {
        setState(() {
          _envios = [];
        });
      }
    } catch (e) {
      _mostrarSnackBar('Error al cargar datos: $e', const Color(0xFFFF5252));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _cargarReportesAutomaticos() async {
    setState(() {
      _isLoadingReportes = true;
    });

    try {
      final snapshot = await _reportesRef.get();
      
      if (snapshot.exists) {
        final reportesMap = snapshot.value as Map<dynamic, dynamic>;
        final List<ReporteAutomatico> reportesList = [];

        reportesMap.forEach((key, value) {
          final reporteData = Map<String, dynamic>.from(value);
          final reporte = ReporteAutomatico.fromMap(reporteData, key);
          reportesList.add(reporte);
        });

        reportesList.sort((a, b) => b.fecha.compareTo(a.fecha));

        setState(() {
          _reportesAutomaticos = reportesList;
        });
      } else {
        setState(() {
          _reportesAutomaticos = [];
        });
      }
    } catch (e) {
      _mostrarSnackBar('Error al cargar reportes automáticos: $e', const Color(0xFFFF5252));
    } finally {
      setState(() {
        _isLoadingReportes = false;
      });
    }
  }

  Future<void> _seleccionarFechaInicio() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechaInicio,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: const Color(0xFF6C5CE7),
              onPrimary: Colors.white,
              surface: const Color(0xFF2A2A2A),
              onSurface: const Color(0xFFE0E0E0),
            ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF2A2A2A)),
          ),
          child: child!,
        );
      },
    );

    if (fecha != null && fecha != _fechaInicio) {
      setState(() {
        _fechaInicio = fecha;
        if (_fechaInicio.isAfter(_fechaFin)) {
          _fechaFin = _fechaInicio;
        }
      });
      await _cargarDatos();
    }
  }

  Future<void> _seleccionarFechaFin() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechaFin,
      firstDate: _fechaInicio,
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: const Color(0xFF6C5CE7),
              onPrimary: Colors.white,
              surface: const Color(0xFF2A2A2A),
              onSurface: const Color(0xFFE0E0E0),
            ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF2A2A2A)),
          ),
          child: child!,
        );
      },
    );

    if (fecha != null && fecha != _fechaFin) {
      setState(() {
        _fechaFin = fecha;
      });
      await _cargarDatos();
    }
  }

  Future<void> _generarPDFReporteManual() async {
    if (_envios.isEmpty) {
      _mostrarSnackBar('No hay datos para generar el reporte', const Color(0xFFFF9800));
      return;
    }

    try {
      final pdf = pw.Document();
      final dateFormat = DateFormat('dd/MM/yyyy');

      // Estadísticas
      final totalEnvios = _envios.length;
      final pendientes = _envios.where((e) => e.estado == EstadoEnvio.pendiente).length;
      final enviados = _envios.where((e) => e.estado == EstadoEnvio.enviado).length;
      final entregados = _envios.where((e) => e.estado == EstadoEnvio.entregado).length;
      final embarques = _envios.where((e) => e.tipoEnvio == TipoEnvio.embarque).length;
      final contraentregas = _envios.where((e) => e.tipoEnvio == TipoEnvio.contraentrega).length;
      
      // Estadísticas por paquetería
      final enviosPorPaqueteria = <Paqueteria, int>{};
      for (final envio in _envios) {
        if (envio.paqueteria != null) {
          enviosPorPaqueteria[envio.paqueteria!] = 
              (enviosPorPaqueteria[envio.paqueteria!] ?? 0) + 1;
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              // Header
              pw.Container(
                alignment: pw.Alignment.center,
                child: pw.Column(
                  children: [
                    pw.Text(
                      'TracTodo Envíos - Reporte Manual',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Período: ${dateFormat.format(_fechaInicio)} - ${dateFormat.format(_fechaFin)}',
                      style: pw.TextStyle(fontSize: 16, color: PdfColors.blue),
                    ),
                    pw.Text(
                      'Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                      style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
                    ),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 24),
              
              // Resumen general
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Resumen General',
                      style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                      children: [
                        _buildEstadisticaPDF('Total', totalEnvios, PdfColors.blue),
                        _buildEstadisticaPDF('Pendientes', pendientes, PdfColors.orange),
                        _buildEstadisticaPDF('Enviados', enviados, PdfColors.blue),
                        _buildEstadisticaPDF('Entregados', entregados, PdfColors.green),
                      ],
                    ),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 16),
              
              // Resumen por tipo
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Por Tipo de Envío',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                      children: [
                        _buildEstadisticaPDF('Embarques', embarques, PdfColors.deepPurple),
                        _buildEstadisticaPDF('Contraentregas', contraentregas, PdfColors.grey),
                      ],
                    ),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 16),
              
              // Estadísticas por paquetería
              if (enviosPorPaqueteria.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Por Paquetería',
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 12),
                      ...enviosPorPaqueteria.entries.map((entry) =>
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 4),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('${entry.key.displayName}:', style: pw.TextStyle(fontSize: 12)),
                              pw.Text('${entry.value} envíos', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 16),
              ],
              
              // Lista detallada
              pw.Text(
                'Detalle de Envíos',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              
              ..._envios.take(50).map((envio) => // Limitar a 50 para no sobrecargar el PDF
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 8),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${envio.telefono} - ${envio.tipoEnvio.displayName}',
                            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.Text(
                            envio.estado.displayName,
                            style: pw.TextStyle(fontSize: 10, color: PdfColors.blue),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(envio.descripcion, style: pw.TextStyle(fontSize: 10)),
                      pw.Text(envio.direccion, style: pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
                      if (envio.paqueteria != null)
                        pw.Text('Paquetería: ${envio.paqueteria!.displayName}', style: pw.TextStyle(fontSize: 10)),
                      if (envio.indicadores.isNotEmpty)
                        pw.Text('Indicadores: ${envio.indicadores}', style: pw.TextStyle(fontSize: 10)),
                      pw.Text(
                        'Creado: ${DateFormat('dd/MM/yyyy HH:mm').format(envio.fechaCreacion)}',
                        style: pw.TextStyle(fontSize: 9, color: PdfColors.grey),
                      ),
                    ],
                  ),
                ),
              ),
              
              if (_envios.length > 50)
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'Mostrando los primeros 50 envíos de ${_envios.length} total.',
                    style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                  ),
                ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'TracTodo_Reporte_${DateFormat('dd-MM-yyyy_al_dd-MM-yyyy').format(_fechaInicio)}_${DateFormat('dd-MM-yyyy').format(_fechaFin)}',
      );
    } catch (e) {
      _mostrarSnackBar('Error al generar PDF: $e', const Color(0xFFFF5252));
    }
  }

  Future<void> _generarPDFReporteAutomatico(ReporteAutomatico reporte) async {
    try {
      final pdf = pw.Document();
      final dateFormat = DateFormat('dd/MM/yyyy');
      final timeFormat = DateFormat('dd/MM/yyyy HH:mm');

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              pw.Container(
                alignment: pw.Alignment.center,
                child: pw.Column(
                  children: [
                    pw.Text(
                      'TracTodo Envíos - Reporte Diario Automático',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Fecha: ${dateFormat.format(reporte.fecha)}',
                      style: pw.TextStyle(fontSize: 18, color: PdfColors.blue),
                    ),
                    pw.Text(
                      'Generado automáticamente: ${timeFormat.format(reporte.timestamp)}',
                      style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
                    ),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 24),
              
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Resumen del Día',
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                      children: [
                        _buildEstadisticaPDF('Total', reporte.totalEnvios, PdfColors.blue),
                        _buildEstadisticaPDF('Pendientes', reporte.pendientes, PdfColors.orange),
                        _buildEstadisticaPDF('Enviados', reporte.enviados, PdfColors.blue),
                        _buildEstadisticaPDF('Entregados', reporte.entregados, PdfColors.green),
                      ],
                    ),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 24),
              
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.green50,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Reporte Automático Diario',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green800,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      '• Este reporte se generó automáticamente a las 00:00h del día siguiente',
                      style: pw.TextStyle(fontSize: 12),
                    ),
                    pw.Text(
                      '• Contiene el estado final de todos los envíos del día',
                      style: pw.TextStyle(fontSize: 12),
                    ),
                    pw.Text(
                      '• Para más detalles, revisar el sistema el ${dateFormat.format(reporte.fecha)}',
                      style: pw.TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'TracTodo_Reporte_Auto_${DateFormat('dd-MM-yyyy').format(reporte.fecha)}',
      );
    } catch (e) {
      _mostrarSnackBar('Error al generar PDF: $e', const Color(0xFFFF5252));
    }
  }

  pw.Widget _buildEstadisticaPDF(String titulo, int valor, PdfColor color) {
    return pw.Column(
      children: [
        pw.Text(
          valor.toString(),
          style: pw.TextStyle(
            fontSize: 24,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
        pw.Text(
          titulo,
          style: pw.TextStyle(fontSize: 12),
        ),
      ],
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

  String _formatearFecha(DateTime fecha) {
    return DateFormat('dd/MM/yyyy').format(fecha);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            _buildModernAppBar(isTablet),
            _buildModernTabBar(),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF121212),
                ),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildReporteManual(),
                        _buildReportesAutomaticos(),
                      ],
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

  Widget _buildModernAppBar(bool isTablet) {
    return Container(
      padding: EdgeInsets.all(isTablet ? 20 : 16),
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
            child: Text(
              'Reportes',
              style: TextStyle(
                fontSize: isTablet ? 24 : 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFE0E0E0),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernTabBar() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF3A3A3A)),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: const Color(0xFFB0B0B0),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        tabs: const [
          Tab(
            icon: Icon(Icons.date_range_rounded),
            text: 'Reporte Manual',
          ),
          Tab(
            icon: Icon(Icons.auto_awesome_rounded),
            text: 'Reportes Automáticos',
          ),
        ],
      ),
    );
  }

  Widget _buildReporteManual() {
    final totalEnvios = _envios.length;
    final pendientes = _envios.where((e) => e.estado == EstadoEnvio.pendiente).length;
    final enviados = _envios.where((e) => e.estado == EstadoEnvio.enviado).length;
    final entregados = _envios.where((e) => e.estado == EstadoEnvio.entregado).length;

    return Column(
      children: [
        const SizedBox(height: 16),
        _buildModernDateSelector(),
        
        if (!_isLoading && _envios.isNotEmpty) _buildModernStats(totalEnvios, pendientes, enviados, entregados),
        
        Expanded(
          child: _isLoading
              ? _buildLoadingState('Cargando datos del reporte...')
              : _envios.isEmpty
                  ? _buildEmptyState(
                      Icons.assessment_outlined,
                      'No hay envíos en este período',
                      'Selecciona un rango de fechas diferente'
                    )
                  : _buildEnviosList(),
        ),
      ],
    );
  }

  Widget _buildModernDateSelector() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C5CE7).withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Período del Reporte',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE0E0E0),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: IconButton(
                  icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
                  onPressed: _generarPDFReporteManual,
                  tooltip: 'Generar PDF',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildDateButton('Desde', _fechaInicio, _seleccionarFechaInicio)),
              const SizedBox(width: 16),
              Expanded(child: _buildDateButton('Hasta', _fechaFin, _seleccionarFechaFin)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateButton(String label, DateTime fecha, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
              child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF3A3A3A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF4A4A4A)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF6C5CE7).withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.calendar_today_rounded, size: 18, color: Color(0xFF6C5CE7)),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF9E9E9E),
                  ),
                ),
                Text(
                  _formatearFecha(fecha),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFE0E0E0),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernStats(int totalEnvios, int pendientes, int enviados, int entregados) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: Container(
              margin: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estadísticas del Período',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE0E0E0),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: _buildModernStatCard('Total', totalEnvios, const Color(0xFF6C5CE7))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildModernStatCard('Pendientes', pendientes, const Color(0xFFFF9800))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildModernStatCard('Enviados', enviados, const Color(0xFF74B9FF))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildModernStatCard('Entregados', entregados, const Color(0xFF00C853))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModernStatCard(String titulo, int cantidad, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(minHeight: 90),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            child: Text(
              cantidad.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            child: Text(
              titulo,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFB0B0B0),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnviosList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _envios.length,
      itemBuilder: (context, index) {
        final envio = _envios[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 300 + (index * 50)),
          tween: Tween<double>(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(
                opacity: value,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: envio.colorTarjeta.withOpacity(0.3), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        spreadRadius: 0,
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: envio.colorTarjeta,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                envio.etiquetaTipo,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (envio.indicadores.isNotEmpty) ...[
                              Text(
                                envio.indicadores,
                                style: const TextStyle(fontSize: 11),
                              ),
                              const SizedBox(width: 8),
                            ],
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: envio.estado.color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: envio.estado.color.withOpacity(0.4)),
                              ),
                              child: Text(
                                envio.estado.displayName,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: envio.estado.color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${envio.telefono} - ${envio.descripcion}',
                          style: const TextStyle(
                            color: Color(0xFFE0E0E0),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          envio.direccion,
                          style: const TextStyle(
                            color: Color(0xFFB0B0B0),
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Creado: ${_formatearFecha(envio.fechaCreacion)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReportesAutomaticos() {
    return Column(
      children: [
        const SizedBox(height: 16),
        _buildAutoReportsHeader(),
        
        Expanded(
          child: _isLoadingReportes
              ? _buildLoadingState('Cargando reportes automáticos...')
              : _reportesAutomaticos.isEmpty
                  ? _buildEmptyState(
                      Icons.auto_awesome_outlined,
                      'No hay reportes automáticos aún',
                      'Los reportes se generan automáticamente cada día a medianoche'
                    )
                  : _buildReportesAutosList(),
        ),
      ],
    );
  }

  Widget _buildAutoReportsHeader() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF00C853).withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00C853).withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF00C853).withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00C853), size: 24),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reportes Diarios Automáticos',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE0E0E0),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Generados automáticamente cada día a medianoche con el estado final de todos los envíos.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFFB0B0B0),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportesAutosList() {
    return RefreshIndicator(
      color: const Color(0xFF6C5CE7),
      backgroundColor: const Color(0xFF2A2A2A),
      onRefresh: _cargarReportesAutomaticos,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _reportesAutomaticos.length,
        itemBuilder: (context, index) {
          final reporte = _reportesAutomaticos[index];
          return TweenAnimationBuilder<double>(
            duration: Duration(milliseconds: 300 + (index * 50)),
            tween: Tween<double>(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, 20 * (1 - value)),
                child: Opacity(
                  opacity: value,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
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
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _mostrarDetalleReporte(reporte),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF00C853), Color(0xFF4CAF50)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.assessment_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Reporte ${_formatearFecha(reporte.fecha)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Color(0xFFE0E0E0),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        _buildMiniStat('Total', reporte.totalEnvios, const Color(0xFF6C5CE7)),
                                        const SizedBox(width: 12),
                                        _buildMiniStat('Entregados', reporte.entregados, const Color(0xFF00C853)),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(reporte.timestamp)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF9E9E9E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: IconButton(
                                      icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
                                      tooltip: 'Generar PDF',
                                      onPressed: () => _generarPDFReporteAutomatico(reporte),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6C5CE7).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Color(0xFF6C5CE7),
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildMiniStat(String titulo, int valor, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$titulo: $valor',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState(String mensaje) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6C5CE7)),
              strokeWidth: 3,
            ),
            const SizedBox(height: 16),
            Text(
              mensaje,
              style: const TextStyle(
                color: Color(0xFF6C5CE7),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(IconData icon, String titulo, String subtitulo) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                icon,
                size: 64,
                color: const Color(0xFF6C5CE7),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 18,
                color: Color(0xFFE0E0E0),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitulo,
              style: const TextStyle(
                color: Color(0xFFB0B0B0),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarDetalleReporte(ReporteAutomatico reporte) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 600),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00C853), Color(0xFF4CAF50)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.assessment_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reporte del ${_formatearFecha(reporte.fecha)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE0E0E0),
                          ),
                        ),
                        const Text(
                          'Generado automáticamente',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFFE0E0E0)),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF3A3A3A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildDialogStatCard('Total', reporte.totalEnvios, const Color(0xFF6C5CE7)),
                        _buildDialogStatCard('Entregados', reporte.entregados, const Color(0xFF00C853)),
                      ],
                    ),
                    if (reporte.pendientes > 0 || reporte.enviados > 0) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          if (reporte.pendientes > 0)
                            _buildDialogStatCard('Pendientes', reporte.pendientes, const Color(0xFFFF9800)),
                          if (reporte.enviados > 0)
                            _buildDialogStatCard('Enviados', reporte.enviados, const Color(0xFF74B9FF)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C853).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00C853).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.check_circle_rounded, color: Color(0xFF00C853), size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Reporte generado automáticamente',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF00C853),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              SizedBox(
                width: double.infinity,
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _generarPDFReporteAutomatico(reporte);
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: const Text('Generar PDF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

  Widget _buildDialogStatCard(String titulo, int cantidad, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            cantidad.toString(),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// Modelo actualizado para reportes automáticos
class ReporteAutomatico {
  final String id;
  final DateTime fecha;
  final int totalEnvios;
  final int pendientes;
  final int enviados;
  final int entregados; // Cambiado de 'finalizados' a 'entregados'
  final DateTime timestamp;

  ReporteAutomatico({
    required this.id,
    required this.fecha,
    required this.totalEnvios,
    required this.pendientes,
    required this.enviados,
    required this.entregados,
    required this.timestamp,
  });

  factory ReporteAutomatico.fromMap(Map<String, dynamic> map, String id) {
    return ReporteAutomatico(
      id: id,
      fecha: DateTime.parse(map['fecha']),
      totalEnvios: map['total_envios'] ?? 0,
      pendientes: map['pendientes'] ?? 0,
      enviados: map['enviados'] ?? 0,
      entregados: map['entregados'] ?? map['finalizados'] ?? 0, // Compatibilidad hacia atrás
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}