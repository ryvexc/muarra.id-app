class Absensi {
  final DateTime? createdAt;

  const Absensi({this.createdAt});

  factory Absensi.fromJson(Map<String, dynamic> json) {
    return Absensi(
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class Staff {
  final String id;
  final String tenantId;
  final String branchId;
  final String roleId;
  final String name;
  final String email;
  final String phoneNumber;
  final String? branchName;
  final String? tenantName;
  final DateTime? createdAt;
  final Absensi? absensi;

  const Staff({
    required this.id,
    required this.tenantId,
    required this.branchId,
    required this.roleId,
    required this.name,
    required this.email,
    required this.phoneNumber,
    this.branchName,
    this.tenantName,
    this.createdAt,
    this.absensi,
  });

  factory Staff.fromJson(Map<String, dynamic> json) {
    final branch = json['branch'] as Map<String, dynamic>?;
    final tenant = json['tenant'] as Map<String, dynamic>?;

    return Staff(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      branchId: json['branch_id'].toString(),
      roleId: json['role_id'].toString(),
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'] ?? '',
      branchName: branch?['name'],
      tenantName: tenant?['name'],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      absensi: json['absensi'] != null
          ? Absensi.fromJson(json['absensi'] as Map<String, dynamic>)
          : null,
    );
  }
}
