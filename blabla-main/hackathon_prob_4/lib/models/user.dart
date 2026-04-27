class AppUser {
  final String id;
  final String email;
  final String name;
  final String role; // student, staff, admin
  final String department;
  final String? studentId;
  final String? program;

  AppUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.department,
    this.studentId,
    this.program,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'role': role,
      'department': department,
      'studentId': studentId,
      'program': program,
    };
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    return AppUser(
      id: id,
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      role: map['role'] ?? 'student',
      department: map['department'] ?? '',
      studentId: map['studentId'],
      program: map['program'],
    );
  }
}
