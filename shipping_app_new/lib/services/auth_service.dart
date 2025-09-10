import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Stream del usuario actual
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Usuario actual
  User? get currentUser => _auth.currentUser;

  // Verificar si hay usuario logueado
  bool get isLoggedIn => currentUser != null;

  // Login con email y contraseña
  Future<UserModel?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (result.user != null) {
        // Obtener datos del usuario desde la base de datos
        return await getUserData(result.user!.uid);
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Error inesperado: $e';
    }
  }

  // Registro de nuevo usuario
  Future<UserModel?> createUserWithEmailAndPassword({
    required String email,
    required String password,
    required String nombre,
  }) async {
    try {
      final UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (result.user != null) {
        // Crear perfil del usuario en la base de datos
        final userModel = UserModel(
          id: result.user!.uid,
          nombre: nombre.trim(),
          email: email.trim(),
        );

        await _database.child('usuarios').child(result.user!.uid).set(userModel.toMap());
        
        return userModel;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Error inesperado: $e';
    }
  }

 // Obtener datos del usuario
Future<UserModel?> getUserData(String uid) async {
  try {
    final snapshot = await _database.child('usuarios').child(uid).get();
    
    if (snapshot.exists) {
      // ✅ SOLUCIÓN - Convertir LinkedMap a Map<String, dynamic>
      final data = Map<String, dynamic>.from(snapshot.value as Map);
      return UserModel.fromMap(data, uid);
    }
    return null;
  } catch (e) {
    throw 'Error al obtener datos del usuario: $e';
  }
}

  // Actualizar datos del usuario
  Future<void> updateUserData(UserModel user) async {
    try {
      await _database.child('usuarios').child(user.id).update(user.toMap());
    } catch (e) {
      throw 'Error al actualizar usuario: $e';
    }
  }

  // Cerrar sesión
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw 'Error al cerrar sesión: $e';
    }
  }

  // Resetear contraseña
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Error inesperado: $e';
    }
  }

  // Manejar excepciones de Firebase Auth
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No existe una cuenta con este email';
      case 'wrong-password':
        return 'Contraseña incorrecta';
      case 'email-already-in-use':
        return 'Ya existe una cuenta con este email';
      case 'weak-password':
        return 'La contraseña es muy débil';
      case 'invalid-email':
        return 'Email inválido';
      case 'too-many-requests':
        return 'Demasiados intentos. Intenta más tarde';
      case 'network-request-failed':
        return 'Error de conexión. Verifica tu internet';
      default:
        return 'Error de autenticación: ${e.message}';
    }
  }
}