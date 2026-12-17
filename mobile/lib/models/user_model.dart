class UserModel {
  final int id;
  final String name;
  final String email;
  final String? phoneNumber;
  final String? avatar;
  final String role; // 'user', 'petugas', 'admin'

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.phoneNumber,
    this.avatar,
    this.role = 'user',
  });

  bool get isUser => role == 'user';
  bool get isPetugas => role == 'petugas';
  bool get isAdmin => role == 'admin';

  String get roleLabel {
    switch (role) {
      case 'petugas':
        return 'Petugas Kampus';
      case 'admin':
        return 'Administrator';
      case 'user':
      default:
        return 'Pengguna Kampus';
    }
  }

  UserModel copyWith({
    String? name,
    String? phoneNumber,
    String? avatar,
    String? role,
  }) {
    return UserModel(
      id: id,
      name: name ?? this.name,
      email: email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatar: avatar ?? this.avatar,
      role: role ?? this.role,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'],
      avatar: json['avatar'],
      role: (json['role'] ?? 'user').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone_number': phoneNumber,
      'avatar': avatar,
      'role': role,
    };
  }
}
