/// Entity representing a student who has exceeded the configured absence threshold.
class ThresholdAlertEntity {
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String? className;
  final int unjustifiedAbsences;
  final int configuredThreshold;

  const ThresholdAlertEntity({
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    this.className,
    required this.unjustifiedAbsences,
    required this.configuredThreshold,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThresholdAlertEntity &&
          runtimeType == other.runtimeType &&
          studentId == other.studentId &&
          unjustifiedAbsences == other.unjustifiedAbsences;

  @override
  int get hashCode => studentId.hashCode ^ unjustifiedAbsences.hashCode;
}

