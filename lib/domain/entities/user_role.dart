/// User roles supported by the attendance management application.
enum UserRole {
  student('student', 'Étudiant'),
  teacher('teacher', 'Enseignant'),
  director('director', 'Directeur');

  final String value;
  final String labelFr;

  const UserRole(this.value, this.labelFr);

  /// Parses a database role string into a [UserRole], defaulting to [UserRole.student].
  static UserRole fromString(String? rawRole) {
    switch (rawRole) {
      case 'teacher':
        return UserRole.teacher;
      case 'director':
        return UserRole.director;
      case 'student':
      default:
        return UserRole.student;
    }
  }
}

