class UserModel {
  final String id;
  final String nombre;
  final String email;
  final String? fcmToken;

  UserModel({
    required this.id,
    required this.nombre,
    required this.email,
    this.fcmToken,
  });

  // Convertir de Map (Firebase) a UserModel
  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      nombre: map['nombre'] ?? '',
      email: map['email'] ?? '',
      fcmToken: map['fcm_token'],
    );
  }

  // Convertir de UserModel a Map (para Firebase)
  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'email': email,
      'fcm_token': fcmToken,
    };
  }

  // Crear copia con modificaciones
  UserModel copyWith({
    String? id,
    String? nombre,
    String? email,
    String? fcmToken,
  }) {
    return UserModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      email: email ?? this.email,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }
}