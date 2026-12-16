class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.verificationStatus = 'pending',
    this.suspended = false,
    this.savedSearches = const [],
  });

  final String uid;
  final String name;
  final String email;
  final String role;
  final String phone;
  final String verificationStatus;
  final bool suspended;
  final List<Map<String, dynamic>> savedSearches;

  bool get isLandlord => role == 'landlord';
  bool get isStudent => role == 'student';

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      name: (data['name'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      role: (data['role'] ?? 'student').toString(),
      phone: (data['phone'] ?? '').toString(),
      verificationStatus: (data['verificationStatus'] ?? 'pending').toString(),
      suspended: data['suspended'] == true,
      savedSearches: (data['savedSearches'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
    );
  }
}
