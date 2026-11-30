/// Entity representing a school class (e.g. DSI3-A).
class ClassEntity {
  final String id;
  final String name;

  const ClassEntity({
    required this.id,
    required this.name,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ClassEntity && other.id == id && other.name == name;
  }

  @override
  int get hashCode => Object.hash(id, name);
}

