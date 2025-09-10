import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shipping_app_new/models/cliente_model.dart';
import 'package:shipping_app_new/services/auth_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class ClientesScreen extends StatefulWidget {
 const ClientesScreen({super.key});

 @override
 State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> with TickerProviderStateMixin {
 final AuthService _authService = AuthService();
 final DatabaseReference _clientesRef = FirebaseDatabase.instance.ref().child('clientes');
 final TextEditingController _busquedaController = TextEditingController();
 
 List<ClienteModel> _todosClientes = [];
 List<ClienteModel> _clientesFiltrados = [];
 bool _isLoading = true;
 
 late AnimationController _fadeController;
 late AnimationController _fabController;
 late Animation<double> _fadeAnimation;
 late Animation<double> _fabAnimation;

 @override
 void initState() {
   super.initState();
   _fadeController = AnimationController(
     duration: const Duration(milliseconds: 600),
     vsync: this,
   );
   _fabController = AnimationController(
     duration: const Duration(milliseconds: 400),
     vsync: this,
   );
   
   _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
     CurvedAnimation(parent: _fadeController, curve: Curves.easeOut)
   );
   _fabAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
     CurvedAnimation(parent: _fabController, curve: Curves.elasticOut)
   );
   
   _cargarClientes();
 }

 @override
 void dispose() {
   _busquedaController.dispose();
   _fadeController.dispose();
   _fabController.dispose();
   super.dispose();
 }

 void _cargarClientes() {
   _clientesRef.onValue.listen((event) {
     if (event.snapshot.exists) {
       final clientesMap = event.snapshot.value as Map<dynamic, dynamic>;
       final List<ClienteModel> clientesList = [];

       clientesMap.forEach((key, value) {
         final cliente = ClienteModel.fromMap(Map<String, dynamic>.from(value), key);
         clientesList.add(cliente);
       });

       clientesList.sort((a, b) => a.nombre.compareTo(b.nombre));

       setState(() {
         _todosClientes = clientesList;
         _filtrarClientes();
         _isLoading = false;
       });
       
       _fadeController.forward();
       _fabController.forward();
     } else {
       setState(() {
         _todosClientes = [];
         _clientesFiltrados = [];
         _isLoading = false;
       });
       _fadeController.forward();
     }
   });
 }

 void _filtrarClientes() {
   final busqueda = _busquedaController.text.toLowerCase();
   
   _clientesFiltrados = _todosClientes.where((cliente) {
     if (busqueda.isNotEmpty) {
       return cliente.nombre.toLowerCase().contains(busqueda) ||
              cliente.telefono.contains(busqueda) ||
              cliente.direccion.toLowerCase().contains(busqueda);
     }
     return true;
   }).toList();
 }

 Future<void> _mostrarFormularioCliente([ClienteModel? cliente]) async {
   final resultado = await showDialog<ClienteModel>(
     context: context,
     builder: (context) => _FormularioClienteDialog(
       cliente: cliente,
       authService: _authService,
     ),
   );

   if (resultado != null) {
     try {
       if (cliente == null) {
         final nuevoClienteRef = _clientesRef.push();
         await nuevoClienteRef.set(resultado.copyWith(id: nuevoClienteRef.key!).toMap());
         _mostrarSnackBar('Cliente creado exitosamente', const Color(0xFF00C853), Icons.check_circle);
       } else {
         await _clientesRef.child(cliente.id).update(resultado.toMap());
         _mostrarSnackBar('Cliente actualizado exitosamente', const Color(0xFF00C853), Icons.check_circle);
       }
     } catch (e) {
       _mostrarSnackBar('Error al guardar cliente: $e', const Color(0xFFFF5252), Icons.error);
     }
   }
 }

 Future<void> _llamarCliente(ClienteModel cliente) async {
   try {
     final Uri phoneUri = Uri(scheme: 'tel', path: cliente.telefono);
     if (await canLaunchUrl(phoneUri)) {
       await launchUrl(phoneUri);
     } else {
       _mostrarSnackBar('No se puede abrir la aplicación de teléfono', const Color(0xFFFF9800), Icons.warning);
     }
   } catch (e) {
     _mostrarSnackBar('Error al intentar llamar: $e', const Color(0xFFFF5252), Icons.error);
   }
 }

 Future<void> _abrirMaps(ClienteModel cliente) async {
   try {
     final String query = Uri.encodeComponent(cliente.direccion);
     final Uri mapsUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
     
     if (await canLaunchUrl(mapsUri)) {
       await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
     } else {
       _mostrarSnackBar('No se puede abrir Maps', const Color(0xFFFF9800), Icons.warning);
     }
   } catch (e) {
     _mostrarSnackBar('Error al abrir Maps: $e', const Color(0xFFFF5252), Icons.error);
   }
 }

 void _mostrarDetalleCliente(ClienteModel cliente) {
   showDialog(
     context: context,
     builder: (context) => _DetalleClienteDialog(
       cliente: cliente,
       onEditar: () {
         Navigator.pop(context);
         _mostrarFormularioCliente(cliente);
       },
       onLlamar: () => _llamarCliente(cliente),
       onAbrirMaps: () => _abrirMaps(cliente),
     ),
   );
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

 String _formatearFecha(DateTime fecha) {
   return DateFormat('dd/MM/yyyy').format(fecha);
 }

 @override
 Widget build(BuildContext context) {
   return Scaffold(
     backgroundColor: const Color(0xFF121212),
     appBar: AppBar(
       elevation: 0,
       backgroundColor: const Color(0xFF1F1F1F),
       title: const Text(
         'Gestión de Clientes',
         style: TextStyle(
           color: Color(0xFFE0E0E0),
           fontWeight: FontWeight.w700,
           fontSize: 20,
         ),
       ),
       iconTheme: const IconThemeData(color: Color(0xFFE0E0E0)),
       actions: [
         Container(
           margin: const EdgeInsets.only(right: 16),
           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
           decoration: BoxDecoration(
             color: const Color(0xFF6C5CE7).withOpacity(0.2),
             borderRadius: BorderRadius.circular(20),
             border: Border.all(color: const Color(0xFF6C5CE7).withOpacity(0.3)),
           ),
           child: Row(
             mainAxisSize: MainAxisSize.min,
             children: [
               Icon(
                 Icons.people_rounded,
                 color: const Color(0xFF6C5CE7),
                 size: 16,
               ),
               const SizedBox(width: 4),
               Text(
                 '${_todosClientes.length}',
                 style: const TextStyle(
                   color: Color(0xFF6C5CE7),
                   fontWeight: FontWeight.bold,
                   fontSize: 14,
                 ),
               ),
             ],
           ),
         ),
       ],
     ),
     
     body: Column(
       children: [
         // Header con estadísticas
         Container(
           decoration: const BoxDecoration(
             color: Color(0xFF1F1F1F),
             border: Border(bottom: BorderSide(color: Color(0xFF3A3A3A), width: 0.5)),
           ),
           padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
           child: Column(
             children: [
               // Estadística total
               Row(
                 children: [
                   Expanded(
                     child: _buildStatCard(
                       'Total Clientes', 
                       _todosClientes.length, 
                       const Color(0xFF6C5CE7),
                       Icons.people_rounded,
                     ),
                   ),
                 ],
               ),
               
               const SizedBox(height: 20),
               
               // Barra de búsqueda moderna
               Container(
                 decoration: BoxDecoration(
                   color: const Color(0xFF2A2A2A),
                   borderRadius: BorderRadius.circular(16),
                   border: Border.all(color: const Color(0xFF3A3A3A)),
                   boxShadow: [
                     BoxShadow(
                       color: Colors.black.withOpacity(0.3),
                       spreadRadius: 1,
                       blurRadius: 10,
                       offset: const Offset(0, 4),
                     ),
                   ],
                 ),
                 child: TextField(
                   controller: _busquedaController,
                   style: const TextStyle(fontSize: 16, color: Color(0xFFE0E0E0)),
                   decoration: InputDecoration(
                     hintText: 'Buscar por nombre, teléfono o dirección...',
                     hintStyle: const TextStyle(color: Color(0xFF9E9E9E)),
                     prefixIcon: Container(
                       margin: const EdgeInsets.all(12),
                       padding: const EdgeInsets.all(8),
                       decoration: BoxDecoration(
                         color: const Color(0xFF6C5CE7).withOpacity(0.2),
                         borderRadius: BorderRadius.circular(8),
                       ),
                       child: const Icon(Icons.search_rounded, color: Color(0xFF6C5CE7), size: 20),
                     ),
                     suffixIcon: _busquedaController.text.isNotEmpty
                         ? IconButton(
                             icon: const Icon(Icons.clear_rounded, color: Color(0xFF9E9E9E)),
                             onPressed: () {
                               _busquedaController.clear();
                               setState(() {
                                 _filtrarClientes();
                               });
                             },
                           )
                         : null,
                     border: OutlineInputBorder(
                       borderRadius: BorderRadius.circular(16),
                       borderSide: BorderSide.none,
                     ),
                     filled: true,
                     fillColor: const Color(0xFF2A2A2A),
                     contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                   ),
                   onChanged: (value) {
                     setState(() {
                       _filtrarClientes();
                     });
                   },
                 ),
               ),
             ],
           ),
         ),
         
         // Lista de clientes
         Expanded(
           child: _isLoading
               ? Center(
                   child: Column(
                     mainAxisAlignment: MainAxisAlignment.center,
                     children: [
                       Container(
                         padding: const EdgeInsets.all(20),
                         decoration: BoxDecoration(
                           color: const Color(0xFF2A2A2A),
                           borderRadius: BorderRadius.circular(16),
                           boxShadow: [
                             BoxShadow(
                               color: Colors.black.withOpacity(0.3),
                               blurRadius: 10,
                               offset: const Offset(0, 4),
                             ),
                           ],
                         ),
                         child: const CircularProgressIndicator(
                           color: Color(0xFF6C5CE7),
                           strokeWidth: 3,
                         ),
                       ),
                       const SizedBox(height: 16),
                       const Text(
                         'Cargando clientes...',
                         style: TextStyle(
                           color: Color(0xFFB0B0B0),
                           fontSize: 16,
                           fontWeight: FontWeight.w500,
                         ),
                       ),
                     ],
                   ),
                 )
               : _clientesFiltrados.isEmpty
                   ? _buildEstadoVacio()
                   : FadeTransition(
                       opacity: _fadeAnimation,
                       child: RefreshIndicator(
                         onRefresh: () async => _cargarClientes(),
                         color: const Color(0xFF6C5CE7),
                         backgroundColor: const Color(0xFF2A2A2A),
                         child: ListView.builder(
                           padding: const EdgeInsets.all(16),
                           itemCount: _clientesFiltrados.length,
                           itemBuilder: (context, index) {
                             return SlideTransition(
                               position: Tween<Offset>(
                                 begin: const Offset(1, 0),
                                 end: Offset.zero,
                               ).animate(CurvedAnimation(
                                 parent: _fadeController,
                                 curve: Interval(
                                   (index * 0.1).clamp(0.0, 1.0),
                                   ((index + 1) * 0.1).clamp(0.0, 1.0),
                                   curve: Curves.easeOut,
                                 ),
                               )),
                               child: _buildClienteCard(_clientesFiltrados[index], index),
                             );
                           },
                         ),
                       ),
                     ),
         ),
       ],
     ),
     
     floatingActionButton: ScaleTransition(
       scale: _fabAnimation,
       child: FloatingActionButton.extended(
         onPressed: () => _mostrarFormularioCliente(),
         backgroundColor: const Color(0xFF6C5CE7),
         foregroundColor: Colors.white,
         elevation: 8,
         heroTag: "add_client",
         icon: const Icon(Icons.person_add_rounded),
         label: const Text('Nuevo Cliente', style: TextStyle(fontWeight: FontWeight.w600)),
       ),
     ),
     floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
   );
 }

 Widget _buildStatCard(String titulo, int cantidad, Color color, IconData icon) {
   return Container(
     padding: const EdgeInsets.all(16),
     decoration: BoxDecoration(
       color: const Color(0xFF2A2A2A),
       borderRadius: BorderRadius.circular(16),
       border: Border.all(color: color.withOpacity(0.3), width: 1.5),
       boxShadow: [
         BoxShadow(
           color: color.withOpacity(0.2),
           spreadRadius: 1,
           blurRadius: 8,
           offset: const Offset(0, 2),
         ),
       ],
     ),
     child: Column(
       children: [
         Container(
           padding: const EdgeInsets.all(8),
           decoration: BoxDecoration(
             color: color.withOpacity(0.2),
             borderRadius: BorderRadius.circular(12),
           ),
           child: Icon(icon, color: color, size: 20),
         ),
         const SizedBox(height: 8),
         Text(
           cantidad.toString(),
           style: TextStyle(
             fontSize: 20,
             fontWeight: FontWeight.bold,
             color: color,
           ),
         ),
         const SizedBox(height: 2),
         Text(
           titulo,
           style: TextStyle(
             fontSize: 12,
             color: const Color(0xFFB0B0B0),
             fontWeight: FontWeight.w600,
           ),
           textAlign: TextAlign.center,
         ),
       ],
     ),
   );
 }

 Widget _buildEstadoVacio() {
   final bool hayClientes = _todosClientes.isNotEmpty;
   final String mensaje = hayClientes
       ? 'No se encontraron clientes'
       : 'No hay clientes registrados';
   
   final String submensaje = hayClientes
       ? 'Prueba con otra búsqueda'
       : 'Toca el botón + para agregar el primer cliente';

   return Center(
     child: FadeTransition(
       opacity: _fadeAnimation,
       child: Container(
         margin: const EdgeInsets.all(32),
         padding: const EdgeInsets.all(32),
         decoration: BoxDecoration(
           color: const Color(0xFF2A2A2A),
           borderRadius: BorderRadius.circular(20),
           boxShadow: [
             BoxShadow(
               color: Colors.black.withOpacity(0.3),
               spreadRadius: 1,
               blurRadius: 10,
               offset: const Offset(0, 4),
             ),
           ],
         ),
         child: Column(
           mainAxisSize: MainAxisSize.min,
           children: [
             Container(
               padding: const EdgeInsets.all(20),
               decoration: BoxDecoration(
                 color: const Color(0xFF3A3A3A),
                 borderRadius: BorderRadius.circular(20),
               ),
               child: Icon(
                 hayClientes ? Icons.search_off_rounded : Icons.people_outline_rounded,
                 size: 64,
                 color: const Color(0xFF6C5CE7),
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
           ],
         ),
       ),
     ),
   );
 }

 Widget _buildClienteCard(ClienteModel cliente, int index) {
   return Container(
     margin: const EdgeInsets.only(bottom: 12),
     decoration: BoxDecoration(
       color: const Color(0xFF2A2A2A),
       borderRadius: BorderRadius.circular(16),
       border: Border.all(color: const Color(0xFF3A3A3A)),
       boxShadow: [
         BoxShadow(
           color: Colors.black.withOpacity(0.3),
           spreadRadius: 1,
           blurRadius: 10,
           offset: const Offset(0, 2),
         ),
       ],
     ),
     child: Material(
       color: Colors.transparent,
       child: InkWell(
         onTap: () => _mostrarDetalleCliente(cliente),
         borderRadius: BorderRadius.circular(16),
         child: Padding(
           padding: const EdgeInsets.all(16),
           child: Row(
             children: [
               // Avatar moderno
               Hero(
                 tag: 'cliente_${cliente.id}',
                 child: Container(
                   width: 54,
                   height: 54,
                   decoration: BoxDecoration(
                     borderRadius: BorderRadius.circular(16),
                     gradient: LinearGradient(
                       colors: [const Color(0xFF6C5CE7), const Color(0xFF74B9FF)],
                     ),
                     boxShadow: [
                       BoxShadow(
                         color: const Color(0xFF6C5CE7).withOpacity(0.3),
                         spreadRadius: 1,
                         blurRadius: 8,
                         offset: const Offset(0, 2),
                       ),
                     ],
                   ),
                   child: Center(
                     child: Text(
                       cliente.iniciales,
                       style: const TextStyle(
                         color: Colors.white,
                         fontWeight: FontWeight.bold,
                         fontSize: 16,
                       ),
                     ),
                   ),
                 ),
               ),
               
               const SizedBox(width: 16),
               
               // Información principal
               Expanded(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       cliente.nombre,
                       style: const TextStyle(
                         fontSize: 16,
                         fontWeight: FontWeight.w700,
                         color: Color(0xFFE0E0E0),
                       ),
                     ),
                     const SizedBox(height: 6),
                     
                     Row(
                       children: [
                         Container(
                           padding: const EdgeInsets.all(4),
                           decoration: BoxDecoration(
                             color: const Color(0xFF00C853).withOpacity(0.2),
                             borderRadius: BorderRadius.circular(6),
                           ),
                           child: const Icon(
                             Icons.phone_rounded,
                             size: 12,
                             color: Color(0xFF00C853),
                           ),
                         ),
                         const SizedBox(width: 6),
                         Text(
                           cliente.telefono,
                           style: const TextStyle(
                             fontSize: 14,
                             color: Color(0xFFB0B0B0),
                             fontWeight: FontWeight.w500,
                           ),
                         ),
                       ],
                     ),
                     const SizedBox(height: 4),
                     
                     Row(
                       children: [
                         Container(
                           padding: const EdgeInsets.all(4),
                           decoration: BoxDecoration(
                             color: const Color(0xFF74B9FF).withOpacity(0.2),
                             borderRadius: BorderRadius.circular(6),
                           ),
                           child: const Icon(
                             Icons.location_on_rounded,
                             size: 12,
                             color: Color(0xFF74B9FF),
                           ),
                         ),
                         const SizedBox(width: 6),
                         Expanded(
                           child: Text(
                             cliente.direccion,
                             style: const TextStyle(
                               fontSize: 13,
                               color: Color(0xFF9E9E9E),
                             ),
                             maxLines: 1,
                             overflow: TextOverflow.ellipsis,
                           ),
                         ),
                       ],
                     ),
                     
                     if (cliente.totalEnvios > 0) ...[
                       const SizedBox(height: 8),
                       Container(
                         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                         decoration: BoxDecoration(
                           color: const Color(0xFF6C5CE7).withOpacity(0.2),
                           borderRadius: BorderRadius.circular(8),
                         ),
                         child: Row(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             const Icon(
                               Icons.local_shipping_rounded,
                               size: 14,
                               color: Color(0xFF6C5CE7),
                             ),
                             const SizedBox(width: 4),
                             Text(
                               '${cliente.totalEnvios} envío${cliente.totalEnvios != 1 ? "s" : ""}',
                               style: const TextStyle(
                                 fontSize: 11,
                                 color: Color(0xFF6C5CE7),
                                 fontWeight: FontWeight.w600,
                               ),
                             ),
                             if (cliente.fechaUltimoEnvio != null) ...[
                               Text(
                                 ' • ${_formatearFecha(cliente.fechaUltimoEnvio!)}',
                                 style: TextStyle(
                                   fontSize: 11,
                                   color: const Color(0xFF6C5CE7).withOpacity(0.7),
                                 ),
                               ),
                             ],
                           ],
                         ),
                       ),
                     ],
                   ],
                 ),
               ),
               
               const SizedBox(width: 12),
               
               // Acciones rápidas
               Column(
                 children: [
                   Container(
                     decoration: BoxDecoration(
                       color: const Color(0xFF00C853).withOpacity(0.2),
                       borderRadius: BorderRadius.circular(12),
                     ),
                     child: IconButton(
                       icon: const Icon(Icons.phone_rounded, color: Color(0xFF00C853), size: 20),
                       onPressed: () => _llamarCliente(cliente),
                       tooltip: 'Llamar',
                       padding: const EdgeInsets.all(8),
                     ),
                   ),
                   const SizedBox(height: 8),
                   Container(
                     decoration: BoxDecoration(
                       color: const Color(0xFF74B9FF).withOpacity(0.2),
                       borderRadius: BorderRadius.circular(12),
                     ),
                     child: IconButton(
                       icon: const Icon(Icons.edit_rounded, color: Color(0xFF74B9FF), size: 20),
                       onPressed: () => _mostrarFormularioCliente(cliente),
                       tooltip: 'Editar',
                       padding: const EdgeInsets.all(8),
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

// Dialog para formulario de cliente
class _FormularioClienteDialog extends StatefulWidget {
 final ClienteModel? cliente;
 final AuthService authService;

 const _FormularioClienteDialog({
   this.cliente,
   required this.authService,
 });

 @override
 State<_FormularioClienteDialog> createState() => _FormularioClienteDialogState();
}

class _FormularioClienteDialogState extends State<_FormularioClienteDialog> with TickerProviderStateMixin {
 final _formKey = GlobalKey<FormState>();
 final _nombreController = TextEditingController();
 final _direccionController = TextEditingController();
 final _telefonoController = TextEditingController();
 final _direccionAlternativaController = TextEditingController();
 final _notasController = TextEditingController();
 
 final bool _isLoading = false;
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
   
   if (widget.cliente != null) {
     _nombreController.text = widget.cliente!.nombre;
     _direccionController.text = widget.cliente!.direccion;
     _telefonoController.text = widget.cliente!.telefono;
     _direccionAlternativaController.text = widget.cliente!.direccionAlternativa ?? '';
     _notasController.text = widget.cliente!.notas ?? '';
   }
   
   _animationController.forward();
 }

 @override
 void dispose() {
   _nombreController.dispose();
   _direccionController.dispose();
   _telefonoController.dispose();
   _direccionAlternativaController.dispose();
   _notasController.dispose();
   _animationController.dispose();
   super.dispose();
 }

 void _guardar() {
   if (!_formKey.currentState!.validate()) return;

   final user = widget.authService.currentUser;
   if (user == null) return;

   final cliente = ClienteModel(
     id: widget.cliente?.id ?? '',
     nombre: _nombreController.text.trim(),
     direccion: _direccionController.text.trim(),
     telefono: _telefonoController.text.trim(),
     direccionAlternativa: _direccionAlternativaController.text.trim().isEmpty 
         ? null 
         : _direccionAlternativaController.text.trim(),
     notas: _notasController.text.trim().isEmpty 
         ? null 
         : _notasController.text.trim(),
     fechaCreacion: widget.cliente?.fechaCreacion ?? DateTime.now(),
     fechaUltimoEnvio: widget.cliente?.fechaUltimoEnvio,
     totalEnvios: widget.cliente?.totalEnvios ?? 0,
     creadoPor: widget.cliente?.creadoPor ?? user.uid,
     activo: true,
   );

   Navigator.pop(context, cliente);
 }

 Widget _buildModernTextField({
   required TextEditingController controller,
   required String label,
   required IconData icon,
   String? hint,
   bool obscureText = false,
   int maxLines = 1,
   int? maxLength,
   TextInputType? keyboardType,
   TextCapitalization textCapitalization = TextCapitalization.none,
   String? Function(String?)? validator,
 }) {
   return TextFormField(
     controller: controller,
     obscureText: obscureText,
     maxLines: maxLines,
     maxLength: maxLength,
     keyboardType: keyboardType,
     textCapitalization: textCapitalization,
     validator: validator,
     style: const TextStyle(
       fontSize: 16,
       fontWeight: FontWeight.w500,
       color: Color(0xFFE0E0E0),
     ),
     decoration: InputDecoration(
       labelText: label,
       hintText: hint,
       prefixIcon: Container(
         margin: const EdgeInsets.only(left: 12, right: 8),
         child: Icon(icon, color: const Color(0xFF6C5CE7)),
       ),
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
       labelStyle: const TextStyle(
         color: Color(0xFF9E9E9E),
         fontWeight: FontWeight.w500,
       ),
       hintStyle: const TextStyle(
         color: Color(0xFF707070),
         fontSize: 14,
       ),
       errorStyle: const TextStyle(
         color: Color(0xFFFF5252),
         fontSize: 12,
       ),
       contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
     ),
   );
 }

 @override
 Widget build(BuildContext context) {
   final bool esEdicion = widget.cliente != null;
   
   return ScaleTransition(
     scale: _scaleAnimation,
     child: Dialog(
       backgroundColor: Colors.transparent,
       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
       child: Container(
         constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
         decoration: BoxDecoration(
           borderRadius: BorderRadius.circular(24),
           color: const Color(0xFF2A2A2A),
           border: Border.all(color: const Color(0xFF3A3A3A)),
         ),
         child: Column(
           mainAxisSize: MainAxisSize.min,
           children: [
             // Header con gradiente
             Container(
               padding: const EdgeInsets.all(24),
               decoration: const BoxDecoration(
                 gradient: LinearGradient(
                   colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                 ),
                 borderRadius: BorderRadius.only(
                   topLeft: Radius.circular(24),
                   topRight: Radius.circular(24),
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
                     child: Icon(
                       esEdicion ? Icons.edit_rounded : Icons.person_add_rounded,
                       color: Colors.white,
                       size: 24,
                     ),
                   ),
                   const SizedBox(width: 16),
                   Expanded(
                     child: Text(
                       esEdicion ? 'Editar Cliente' : 'Nuevo Cliente',
                       style: const TextStyle(
                         color: Colors.white,
                         fontSize: 20,
                         fontWeight: FontWeight.bold,
                       ),
                     ),
                   ),
                 ],
               ),
             ),
             
             // Formulario
             Flexible(
               child: Form(
                 key: _formKey,
                 child: SingleChildScrollView(
                   padding: const EdgeInsets.all(24),
                   child: Column(
                     children: [
                       _buildModernTextField(
                         controller: _nombreController,
                         label: 'Nombre completo *',
                         icon: Icons.person_outline_rounded,
                         textCapitalization: TextCapitalization.words,
                         validator: (value) {
                           if (value == null || value.trim().isEmpty) {
                             return 'El nombre es obligatorio';
                           }
                           if (value.trim().length < 2) {
                             return 'Mínimo 2 caracteres';
                           }
                           return null;
                         },
                       ),
                       
                       const SizedBox(height: 16),
                       
                       _buildModernTextField(
                         controller: _telefonoController,
                         label: 'Teléfono *',
                         icon: Icons.phone_outlined,
                         keyboardType: TextInputType.phone,
                         validator: (value) {
                           if (value == null || value.trim().isEmpty) {
                             return 'El teléfono es obligatorio';
                           }
                           final phoneRegex = RegExp(r'^[\d\s\-\+\(\)]+$');
                           if (!phoneRegex.hasMatch(value.trim())) {
                             return 'Formato de teléfono inválido';
                           }
                           return null;
                         },
                       ),
                       
                       const SizedBox(height: 16),
                       
                       _buildModernTextField(
                         controller: _direccionController,
                         label: 'Dirección principal *',
                         icon: Icons.location_on_outlined,
                         maxLines: 2,
                         textCapitalization: TextCapitalization.words,
                         validator: (value) {
                           if (value == null || value.trim().isEmpty) {
                             return 'La dirección es obligatoria';
                           }
                           if (value.trim().length < 10) {
                             return 'Dirección muy corta';
                           }
                           return null;
                         },
                       ),
                       
                       const SizedBox(height: 16),
                       
                       _buildModernTextField(
                         controller: _direccionAlternativaController,
                         label: 'Dirección alternativa (opcional)',
                         icon: Icons.add_location_outlined,
                         maxLines: 2,
                         textCapitalization: TextCapitalization.words,
                       ),
                       
                       const SizedBox(height: 16),
                       
                       _buildModernTextField(
                         controller: _notasController,
                         label: 'Notas adicionales (opcional)',
                         icon: Icons.note_outlined,
                         hint: 'Instrucciones especiales, horarios, etc.',
                         maxLines: 3,
                         maxLength: 200,
                         textCapitalization: TextCapitalization.sentences,
                       ),
                     ],
                   ),
                 ),
               ),
             ),
             
             // Botones
             Container(
               padding: const EdgeInsets.all(24),
               child: Row(
                 children: [
                   Expanded(
                     child: OutlinedButton(
                       onPressed: _isLoading ? null : () => Navigator.pop(context),
                       style: OutlinedButton.styleFrom(
                         padding: const EdgeInsets.symmetric(vertical: 16),
                         shape: RoundedRectangleBorder(
                           borderRadius: BorderRadius.circular(12),
                         ),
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
                     child: Container(
                       decoration: BoxDecoration(
                         gradient: const LinearGradient(
                           colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                         ),
                         borderRadius: BorderRadius.circular(12),
                       ),
                       child: ElevatedButton(
                         onPressed: _isLoading ? null : _guardar,
                         style: ElevatedButton.styleFrom(
                           backgroundColor: Colors.transparent,
                           shadowColor: Colors.transparent,
                           padding: const EdgeInsets.symmetric(vertical: 16),
                           shape: RoundedRectangleBorder(
                             borderRadius: BorderRadius.circular(12),
                           ),
                         ),
                         child: _isLoading
                             ? const SizedBox(
                                 width: 20,
                                 height: 20,
                                 child: CircularProgressIndicator(
                                   strokeWidth: 2,
                                   valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                 ),
                               )
                             : Text(
                                 esEdicion ? 'Actualizar' : 'Crear',
                                 style: const TextStyle(
                                   fontWeight: FontWeight.w600,
                                   color: Colors.white,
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
}

// Dialog para detalle del cliente
class _DetalleClienteDialog extends StatelessWidget {
 final ClienteModel cliente;
 final VoidCallback onEditar;
 final VoidCallback onLlamar;
 final VoidCallback onAbrirMaps;

 const _DetalleClienteDialog({
   required this.cliente,
   required this.onEditar,
   required this.onLlamar,
   required this.onAbrirMaps,
 });

 @override
 Widget build(BuildContext context) {
   return Dialog(
     backgroundColor: Colors.transparent,
     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
     child: Container(
       constraints: const BoxConstraints(maxWidth: 450, maxHeight: 700),
       decoration: BoxDecoration(
         borderRadius: BorderRadius.circular(24),
         color: const Color(0xFF2A2A2A),
         border: Border.all(color: const Color(0xFF3A3A3A)),
       ),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         mainAxisSize: MainAxisSize.min,
         children: [
           // Header con gradiente
           Container(
             padding: const EdgeInsets.all(24),
             decoration: const BoxDecoration(
               gradient: LinearGradient(
                 colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
               ),
               borderRadius: BorderRadius.only(
                 topLeft: Radius.circular(24),
                 topRight: Radius.circular(24),
               ),
             ),
             child: Row(
               children: [
                 Hero(
                   tag: 'cliente_${cliente.id}',
                   child: Container(
                     width: 60,
                     height: 60,
                     decoration: BoxDecoration(
                       color: Colors.white.withOpacity(0.2),
                       borderRadius: BorderRadius.circular(16),
                       border: Border.all(color: Colors.white.withOpacity(0.3)),
                     ),
                     child: Center(
                       child: Text(
                         cliente.iniciales,
                         style: const TextStyle(
                           color: Colors.white,
                           fontWeight: FontWeight.bold,
                           fontSize: 20,
                         ),
                       ),
                     ),
                   ),
                 ),
                 const SizedBox(width: 16),
                 Expanded(
                   child: Text(
                     cliente.nombre,
                     style: const TextStyle(
                       color: Colors.white,
                       fontSize: 20,
                       fontWeight: FontWeight.bold,
                     ),
                   ),
                 ),
                 IconButton(
                   onPressed: () => Navigator.pop(context),
                   icon: const Icon(Icons.close_rounded, color: Colors.white),
                 ),
               ],
             ),
           ),
           
           // Contenido
           Flexible(
             child: SingleChildScrollView(
               padding: const EdgeInsets.all(24),
               child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   // Información de contacto
                   _buildInfoTile(
                     icon: Icons.phone_outlined,
                     titulo: 'Teléfono',
                     contenido: cliente.telefono,
                     onTap: onLlamar,
                     accion: Container(
                       padding: const EdgeInsets.all(8),
                       decoration: BoxDecoration(
                         color: const Color(0xFF00C853).withOpacity(0.2),
                         borderRadius: BorderRadius.circular(8),
                       ),
                       child: const Icon(Icons.call_rounded, color: Color(0xFF00C853), size: 16),
                     ),
                   ),
                   
                   _buildInfoTile(
                     icon: Icons.location_on_outlined,
                     titulo: 'Dirección principal',
                     contenido: cliente.direccion,
                     onTap: onAbrirMaps,
                     accion: Container(
                       padding: const EdgeInsets.all(8),
                       decoration: BoxDecoration(
                         color: const Color(0xFF74B9FF).withOpacity(0.2),
                         borderRadius: BorderRadius.circular(8),
                       ),
                       child: const Icon(Icons.map_rounded, color: Color(0xFF74B9FF), size: 16),
                     ),
                   ),
                   
                   if (cliente.direccionAlternativa != null)
                     _buildInfoTile(
                       icon: Icons.add_location_outlined,
                       titulo: 'Dirección alternativa',
                       contenido: cliente.direccionAlternativa!,
                       onTap: () async {
                         final String query = Uri.encodeComponent(cliente.direccionAlternativa!);
                         final Uri mapsUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
                         if (await canLaunchUrl(mapsUri)) {
                           await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
                         }
                       },
                       accion: Container(
                         padding: const EdgeInsets.all(8),
                         decoration: BoxDecoration(
                           color: const Color(0xFF74B9FF).withOpacity(0.2),
                           borderRadius: BorderRadius.circular(8),
                         ),
                         child: const Icon(Icons.map_rounded, color: Color(0xFF74B9FF), size: 16),
                       ),
                     ),
                   
                   // Estadísticas
                   if (cliente.totalEnvios > 0) ...[
                     const SizedBox(height: 20),
                     Container(
                       width: double.infinity,
                       padding: const EdgeInsets.all(16),
                       decoration: BoxDecoration(
                         color: const Color(0xFF6C5CE7).withOpacity(0.1),
                         borderRadius: BorderRadius.circular(16),
                         border: Border.all(
                           color: const Color(0xFF6C5CE7).withOpacity(0.3),
                         ),
                       ),
                       child: Row(
                         children: [
                           Container(
                             padding: const EdgeInsets.all(12),
                             decoration: BoxDecoration(
                               color: const Color(0xFF6C5CE7).withOpacity(0.2),
                               borderRadius: BorderRadius.circular(12),
                             ),
                             child: const Icon(
                               Icons.local_shipping_rounded,
                               color: Color(0xFF6C5CE7),
                               size: 24,
                             ),
                           ),
                           const SizedBox(width: 16),
                           Expanded(
                             child: Column(
                               crossAxisAlignment: CrossAxisAlignment.start,
                               children: [
                                 Text(
                                   '${cliente.totalEnvios} envío${cliente.totalEnvios != 1 ? "s" : ""} realizados',
                                   style: const TextStyle(
                                     fontWeight: FontWeight.w700,
                                     color: Color(0xFF6C5CE7),
                                     fontSize: 16,
                                   ),
                                 ),
                                 if (cliente.fechaUltimoEnvio != null) ...[
                                   const SizedBox(height: 4),
                                   Text(
                                     'Último envío: ${DateFormat('dd/MM/yyyy').format(cliente.fechaUltimoEnvio!)}',
                                     style: TextStyle(
                                       fontSize: 13,
                                       color: const Color(0xFF6C5CE7).withOpacity(0.8),
                                     ),
                                   ),
                                 ],
                               ],
                             ),
                           ),
                         ],
                       ),
                     ),
                   ],
                   
                   // Notas
                   if (cliente.notas != null) ...[
                     const SizedBox(height: 20),
                     Container(
                       width: double.infinity,
                       padding: const EdgeInsets.all(16),
                       decoration: BoxDecoration(
                         color: const Color(0xFF3A3A3A),
                         borderRadius: BorderRadius.circular(16),
                         border: Border.all(color: const Color(0xFF4A4A4A)),
                       ),
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Row(
                             children: [
                               Container(
                                 padding: const EdgeInsets.all(8),
                                 decoration: BoxDecoration(
                                   color: const Color(0xFF5A5A5A),
                                   borderRadius: BorderRadius.circular(8),
                                 ),
                                 child: const Icon(
                                   Icons.note_outlined,
                                   color: Color(0xFFB0B0B0),
                                   size: 16,
                                 ),
                               ),
                               const SizedBox(width: 8),
                               const Text(
                                 'Notas:',
                                 style: TextStyle(
                                   fontWeight: FontWeight.w700,
                                   color: Color(0xFFE0E0E0),
                                   fontSize: 14,
                                 ),
                               ),
                             ],
                           ),
                           const SizedBox(height: 12),
                           Text(
                             cliente.notas!,
                             style: const TextStyle(
                               fontSize: 14, 
                               height: 1.4,
                               color: Color(0xFFB0B0B0),
                             ),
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
             padding: const EdgeInsets.all(24),
             child: Container(
               width: double.infinity,
               decoration: BoxDecoration(
                 gradient: const LinearGradient(
                   colors: [Color(0xFF6C5CE7), Color(0xFF74B9FF)],
                 ),
                 borderRadius: BorderRadius.circular(12),
               ),
               child: ElevatedButton.icon(
                 onPressed: onEditar,
                 icon: const Icon(Icons.edit_outlined, color: Colors.white),
                 label: const Text(
                   'Editar Cliente',
                   style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                 ),
                 style: ElevatedButton.styleFrom(
                   backgroundColor: Colors.transparent,
                   shadowColor: Colors.transparent,
                   padding: const EdgeInsets.symmetric(vertical: 16),
                   shape: RoundedRectangleBorder(
                     borderRadius: BorderRadius.circular(12),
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

 Widget _buildInfoTile({
   required IconData icon,
   required String titulo,
   required String contenido,
   VoidCallback? onTap,
   Widget? accion,
 }) {
   return Container(
     margin: const EdgeInsets.only(bottom: 16),
     child: Material(
       color: Colors.transparent,
       child: InkWell(
         onTap: onTap,
         borderRadius: BorderRadius.circular(12),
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
                 padding: const EdgeInsets.all(8),
                 decoration: BoxDecoration(
                   color: const Color(0xFF5A5A5A),
                   borderRadius: BorderRadius.circular(8),
                 ),
                 child: Icon(icon, color: const Color(0xFFB0B0B0), size: 20),
               ),
               const SizedBox(width: 16),
               Expanded(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       titulo,
                       style: const TextStyle(
                         fontSize: 12,
                         fontWeight: FontWeight.w600,
                         color: Color(0xFF9E9E9E),
                       ),
                     ),
                     const SizedBox(height: 4),
                     Text(
                       contenido,
                       style: const TextStyle(
                         fontSize: 15,
                         fontWeight: FontWeight.w600,
                         height: 1.3,
                         color: Color(0xFFE0E0E0),
                       ),
                     ),
                   ],
                 ),
               ),
               if (accion != null) ...[
                 const SizedBox(width: 12),
                 accion,
               ],
             ],
           ),
         ),
       ),
     ),
   );
 }
}