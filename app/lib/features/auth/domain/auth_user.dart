class Rt {
  const Rt({
    required this.id,
    required this.name,
    required this.kelurahan,
    required this.poskoName,
  });

  final int id;
  final String name;
  final String kelurahan;
  final String poskoName;
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.phone,
    required this.name,
    required this.role,
    required this.rt,
    required this.needsProfile,
  });

  final int id;
  final String phone;
  final String name;

  /// warga, mitra_antar, penjual, atau admin.
  final String role;
  final Rt? rt;
  final bool needsProfile;
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AuthUser user;
}
