import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shipping_app_new/models/envio_model.dart';
import 'package:shipping_app_new/services/auth_service.dart';
import 'package:url_launcher/url_launcher.dart';

class CrearEnvioScreen extends StatefulWidget {
  const CrearEnvioScreen({super.key});

  @override
  State<CrearEnvioScreen> createState() => _CrearEnvioScreenState();
}

class _CrearEnvioScreenState extends State<CrearEnvioScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final DatabaseReference _enviosRef = FirebaseDatabase.instance.ref().child('envios');
  
  // Controladores de texto
  final _telefonoController = TextEditingController();
  final _direccionController = TextEditingController();
  final _descripcionController = TextEditingController();
  final _notasController = TextEditingController();
  
  // Variables del formulario
  TipoEnvio _tipoEnvio = TipoEnvio.contraentrega;
  Paqueteria? _paqueteriaSeleccionada;
  bool _esOcurre = false;
  bool _requiereFactura = false;
  bool _isLoading = false;
  
  // Controladores de animación
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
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
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut)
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
    _telefonoController.dispose();
    _direccionController.dispose();
    _descripcionController.dispose();
    _notasController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> _llamarCliente() async {
    if (_telefonoController.text.isEmpty) return;
    
    try {
      final Uri phoneUri = Uri(scheme: 'tel', path: _telefonoController.text);
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        _mostrarSnackBar('No se puede abrir la aplicación de teléfono', const Color(0xFFFF9800), Icons.warning);
      }
    } catch (e) {
      _mostrarSnackBar('Error al intentar llamar: $e', const Color(0xFFFF5252), Icons.error);
    }
  }

  Future<void> _guardarEnvio() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Validar que si es embarque tenga paquetería seleccionada
    if (_tipoEnvio == TipoEnvio.embarque && _paqueteriaSeleccionada == null) {
      _mostrarSnackBar('Selecciona una paquetería para el embarque', const Color(0xFFFF9800), Icons.warning);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw 'Usuario no autenticado';
      }

      final nuevoEnvioRef = _enviosRef.push();
      final envio = EnvioModel(
        id: nuevoEnvioRef.key!,
        tipoEnvio: _tipoEnvio,
        telefono: _telefonoController.text.trim(),
        direccion: _direccionController.text.trim(),
        esOcurre: _tipoEnvio == TipoEnvio.embarque ? _esOcurre : false, // Solo para embarque
        descripcion: _descripcionController.text.trim(),
        paqueteria: _paqueteriaSeleccionada,
        requiereFactura: _requiereFactura,
        fechaCreacion: DateTime.now(),
        creadoPor: user.uid,
        notas: _notasController.text.trim().isEmpty 
            ? null 
            : _notasController.text.trim(),
      );

      await nuevoEnvioRef.set(envio.toMap());

      if (mounted) {
        _mostrarSnackBar('Envío creado exitosamente', const Color(0xFF00C853), Icons.check_circle);
        
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            Navigator.of(context).pop();
          }
        });
      }
      
    } catch (e) {
      if (mounted) {
        _mostrarSnackBar('Error al crear el envío: $e', const Color(0xFFFF5252), Icons.error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _mostrarSnackBar(String mensaje, Color color, IconData icon) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(mensaje, style: const TextStyle(fontWeight: FontWeight.w500))),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Widget _buildModernTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isLoading,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      validator: validator,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xFFE0E0E0)),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Container(
          margin: const EdgeInsets.only(left: 12, right: 8),
          child: Icon(icon, color: const Color(0xFF6C5CE7)),
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFF3A3A3A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF4A4A4A), width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF4A4A4A), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF6C5CE7), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFF5252), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFF5252), width: 2),
        ),
        labelStyle: const TextStyle(color: Color(0xFF9E9E9E), fontWeight: FontWeight.w500),
        hintStyle: const TextStyle(color: Color(0xFF707070), fontSize: 14),
        errorStyle: const TextStyle(color: Color(0xFFFF5252), fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  Widget _buildTipoEnvioSelector() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C5CE7).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.local_shipping_rounded, color: Color(0xFF6C5CE7), size: 20),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Tipo de Envío',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE0E0E0),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _buildTipoEnvioOption(
                    TipoEnvio.contraentrega,
                    'Contraentrega',
                    'Entrega directa al cliente',
                    Icons.person_pin_circle_rounded,
                    const Color(0xFF6C757D),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildTipoEnvioOption(
                    TipoEnvio.embarque,
                    'Embarque',
                    'Envío por paquetería',
                    Icons.inventory_2_rounded,
                    const Color(0xFF6C5CE7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildTipoEnvioOption(TipoEnvio tipo, String titulo, String descripcion, IconData icono, Color color) {
    final isSelected = _tipoEnvio == tipo;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _tipoEnvio = tipo;
          if (tipo == TipoEnvio.contraentrega) {
            _paqueteriaSeleccionada = null;
            _requiereFactura = false;
            _esOcurre = false; // Resetear ocurre cuando se selecciona contraentrega
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : const Color(0xFF3A3A3A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : const Color(0xFF4A4A4A),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected ? color.withOpacity(0.2) : const Color(0xFF4A4A4A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icono, 
                color: isSelected ? color : const Color(0xFF9E9E9E),
                size: 28,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              titulo,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isSelected ? color : const Color(0xFFE0E0E0),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              descripcion,
              style: TextStyle(
                fontSize: 11,
                color: isSelected ? color.withOpacity(0.8) : const Color(0xFF9E9E9E),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaqueteriaSelector() {
    if (_tipoEnvio != TipoEnvio.embarque) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        const Text(
          'Paquetería *',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE0E0E0),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF3A3A3A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF4A4A4A)),
          ),
          child: DropdownButtonHideUnderline(
            child: ButtonTheme(
              alignedDropdown: true,
              child: DropdownButton<Paqueteria>(
                isExpanded: true,
                value: _paqueteriaSeleccionada,
                hint: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Selecciona una paquetería',
                    style: TextStyle(color: Color(0xFF9E9E9E)),
                  ),
                ),
                dropdownColor: const Color(0xFF2A2A2A),
                items: Paqueteria.values.map((paqueteria) {
                  return DropdownMenuItem<Paqueteria>(
                    value: paqueteria,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: paqueteria.color,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            paqueteria.displayName,
                            style: const TextStyle(color: Color(0xFFE0E0E0)),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (Paqueteria? newValue) {
                  setState(() {
                    _paqueteriaSeleccionada = newValue;
                  });
                },
                style: const TextStyle(color: Color(0xFFE0E0E0)),
                iconEnabledColor: const Color(0xFF6C5CE7),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCheckboxSection() {
    return Column(
      children: [
        const SizedBox(height: 24),
        // Solo mostrar "Ocurre" si es embarque
        if (_tipoEnvio == TipoEnvio.embarque)
          _buildModernCheckbox(
            value: _esOcurre,
            title: 'Dirección es "Ocurre" 🏢',
            subtitle: 'El cliente recogerá en sucursal',
            onChanged: (value) => setState(() => _esOcurre = value),
          ),
        
        if (_tipoEnvio == TipoEnvio.embarque) ...[
          const SizedBox(height: 16),
          _buildModernCheckbox(
            value: _requiereFactura,
            title: 'Requiere Factura 🧾',
            subtitle: 'Se necesita facturar el envío',
            onChanged: (value) => setState(() => _requiereFactura = value),
          ),
        ],
      ],
    );
  }

  Widget _buildModernCheckbox({
    required bool value,
    required String title,
    required String subtitle,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: value ? const Color(0xFF6C5CE7).withOpacity(0.1) : const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: value ? const Color(0xFF6C5CE7).withOpacity(0.3) : const Color(0xFF3A3A3A),
        ),
      ),
      child: CheckboxListTile(
        value: value,
        onChanged: (bool? newValue) => onChanged(newValue ?? false),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: value ? const Color(0xFF6C5CE7) : const Color(0xFFE0E0E0),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 13,
            color: value ? const Color(0xFF6C5CE7).withOpacity(0.8) : const Color(0xFF9E9E9E),
          ),
        ),
        activeColor: const Color(0xFF6C5CE7),
        checkColor: Colors.white,
        controlAffinity: ListTileControlAffinity.leading,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1F1F1F),
        title: const Text(
          'Nuevo Envío',
          style: TextStyle(
            color: Color(0xFFE0E0E0),
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFFE0E0E0)),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.help_outline_rounded, color: Color(0xFFE0E0E0)),
              onPressed: () {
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
                            color: const Color(0xFF6C5CE7).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.help_outline_rounded, color: Color(0xFF6C5CE7)),
                        ),
                        const SizedBox(width: 12),
                        const Text('Ayuda', style: TextStyle(color: Color(0xFFE0E0E0))),
                      ],
                    ),
                    content: const Text(
                      'Tipos de envío:\n\n'
                      '• Contraentrega: Entrega directa al cliente\n'
                      '• Embarque: Envío por paquetería\n\n'
                      'Indicadores (solo para embarque):\n'
                      '• 🏢 Ocurre: Cliente recoge en sucursal\n'
                      '• 🧾 Factura: Requiere facturación del envio',
                      style: TextStyle(height: 1.5, color: Color(0xFFB0B0B0)),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Entendido', style: TextStyle(color: Color(0xFF6C5CE7))),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header informativo
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C5CE7).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6C5CE7).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.info_outline_rounded, color: Color(0xFF6C5CE7), size: 24),
                          ),
                          const SizedBox(width: 16),
                          const Expanded(
                            child: Text(
                              'Selecciona el tipo de envío y completa la información requerida',
                              style: TextStyle(
                                color: Color(0xFF6C5CE7),
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 32),

                    // Selector de tipo de envío
                    _buildTipoEnvioSelector(),
                    
                    const SizedBox(height: 24),

                    // Campo teléfono
                    _buildModernTextField(
                      controller: _telefonoController,
                      label: 'Teléfono del cliente *',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      hint: '+52 55 1234 5678',
                      suffixIcon: _telefonoController.text.isNotEmpty
                          ? Container(
                              margin: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00C853).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.call_rounded, color: Color(0xFF00C853), size: 20),
                                onPressed: _llamarCliente,
                                tooltip: 'Llamar',
                              ),
                            )
                          : null,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'El teléfono es obligatorio';
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 24),

                    // Campo dirección
                    _buildModernTextField(
                      controller: _direccionController,
                      label: 'Dirección *',
                      icon: Icons.location_on_outlined,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.words,
                      hint: 'Calle, número, colonia, ciudad...',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'La dirección es obligatoria';
                        }
                        return null;
                      },
                    ),
                    
                    // Selector de paquetería (solo para embarque)
                    _buildPaqueteriaSelector(),
                    
                    const SizedBox(height: 24),

                    // Campo descripción
                    _buildModernTextField(
                      controller: _descripcionController,
                      label: 'Descripción del envío *',
                      icon: Icons.inventory_outlined,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      hint: 'Describe qué se va a enviar...',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'La descripción es obligatoria';
                        }
                        return null;
                      },
                    ),
                    
                    // Checkboxes
                    _buildCheckboxSection(),
                    
                    const SizedBox(height: 24),

                    // Campo notas adicionales
                    _buildModernTextField(
                      controller: _notasController,
                      label: 'Notas adicionales (opcional)',
                      icon: Icons.note_outlined,
                      hint: 'Instrucciones especiales, horarios, etc.',
                      maxLines: 3,
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    
                    const SizedBox(height: 40),

                    // Botones de acción
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              side: const BorderSide(color: Color(0xFF4A4A4A)),
                              foregroundColor: const Color(0xFFE0E0E0),
                            ),
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        
                        const SizedBox(width: 16),
                        
                        Expanded(
                          flex: 2,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: _tipoEnvio == TipoEnvio.embarque && _paqueteriaSeleccionada != null
                                    ? [_paqueteriaSeleccionada!.color, _paqueteriaSeleccionada!.color.withOpacity(0.8)]
                                    : [const Color(0xFF6C5CE7), const Color(0xFF74B9FF)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: (_tipoEnvio == TipoEnvio.embarque && _paqueteriaSeleccionada != null
                                      ? _paqueteriaSeleccionada!.color
                                      : const Color(0xFF6C5CE7)).withOpacity(0.4),
                                  spreadRadius: 1,
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _guardarEnvio,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : Icon(
                                      _tipoEnvio == TipoEnvio.embarque 
                                          ? Icons.inventory_2_rounded 
                                          : Icons.person_pin_circle_rounded,
                                      color: Colors.white,
                                    ),
                              label: Text(
                                _isLoading 
                                    ? 'Creando...' 
                                    : 'Crear ${_tipoEnvio.displayName}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}