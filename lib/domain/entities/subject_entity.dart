/// Entity representing a course subject (e.g. Mobile Flutter).
class SubjectEntity {
  final String id;
  final String name;
  final String? code;

  const SubjectEntity({
    required this.id,
    required this.name,
    this.code,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SubjectEntity &&
        other.id == id &&
        other.name == name &&
        other.code == code;
  }

  @override
  int get hashCode => Object.hash(id, name, code);
}

