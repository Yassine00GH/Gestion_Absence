import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/core/services/csv_export_service.dart';
import 'package:projet_absence/core/services/geolocation_service.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';
import 'package:provider/provider.dart';

/// Screen for teachers to conduct roll call (mark attendance present/absent/late, open/close call, validate declarations).
class RollCallScreen extends StatefulWidget {
  final SessionEntity session;

  const RollCallScreen({super.key, required this.session});

  @override
  State<RollCallScreen> createState() => _RollCallScreenState();
}

class _RollCallScreenState extends State<RollCallScreen> {
  late SessionEntity _currentSession;
  double? _teacherLat;
  double? _teacherLng;

  @override
  void initState() {
    super.initState();
    _currentSession = widget.session;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<TeacherProvider>();
      p.loadRollCall(
        _currentSession.id,
        _currentSession.classId,
      );
      p.listenToLiveRollCall(_currentSession.id);
      _captureTeacherReferenceLocation();
    });
  }

  Future<void> _captureTeacherReferenceLocation() async {
    try {
      const geo = GeolocatorServiceImpl();
      final loc = await geo.getCurrentLocation();
      if (loc != null && mounted) {
        setState(() {
          _teacherLat = loc.lat;
          _teacherLng = loc.lng;
        });
      }
    } catch (_) {
      // Safe fallback in environments without GPS (e.g., widget tests)
    }
  }

  @override
  void dispose() {
    try {
      context.read<TeacherProvider>().stopLiveRollCall();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _toggleSessionStatus() async {
    final newStatus = _currentSession.isOpen ? 'closed' : 'open';
    final success = await context.read<TeacherProvider>().setSessionStatus(
          _currentSession.id,
          newStatus,
        );
    if (success && mounted) {
      setState(() {
        _currentSession = _currentSession.copyWith(status: newStatus);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'open'
                ? 'Appel ouvert ! Les étudiants peuvent pointer.'
                : 'Appel clôturé.',
          ),
        ),
      );
    }
  }

  Future<void> _exportCsv() async {
    try {
      final provider = context.read<TeacherProvider>();
      final students = provider.currentClassStudents;
      final attendances = provider.attendances;

      final items = students.map((s) {
        final a = attendances[s.id];
        return AttendanceExportItem(
          studentName: s.fullName,
          studentEmail: s.email,
          status: a?.status ?? 'absent',
          markedAt: a?.createdAt != null
              ? DateFormat('dd/MM/yyyy HH:mm').format(a!.createdAt!)
              : null,
          latitude: a?.lat,
          longitude: a?.lng,
          isSynced: true,
        );
      }).toList();

      final csvService = CsvExportService();
      final csvData = csvService.generateAttendanceCsv(
        sessionSubject: _currentSession.subjectName,
        className: _currentSession.className,
        items: items,
      );

      // 1. Copy to clipboard without blocking
      Clipboard.setData(ClipboardData(text: csvData)).catchError((_) {});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Export CSV généré et copié dans le presse-papiers !'),
            backgroundColor: Colors.green,
          ),
        );
      }

      // 2. Save file to device & share
      try {
        final filename =
            'appel_${_currentSession.className}_${_currentSession.startsAt.millisecondsSinceEpoch}.csv';
        final filePath = await csvService.saveCsvToDevice(csvData, filename);

        csvService.shareCsvFile(
          filePath,
          title: 'Rapport de présence - ${_currentSession.subjectName}',
          filename: filename,
        ).catchError((_) {});

        if (mounted) {
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.description, color: Colors.green),
                  SizedBox(width: 8),
                  Text('Rapport CSV généré'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fichier : $filename',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Emplacement :\n$filePath',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Le contenu est également copié dans votre presse-papiers.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.share),
                  label: const Text('Partager'),
                  onPressed: () {
                    csvService.shareCsvFile(
                      filePath,
                      title: 'Rapport de présence - ${_currentSession.subjectName}',
                      filename: filename,
                    );
                  },
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fermer'),
                ),
              ],
            ),
          );
        }
      } catch (_) {}
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeacherProvider>();
    final students = provider.currentClassStudents;
    final attendances = provider.attendances;

    final presentCount =
        attendances.values.where((a) => a.status == 'present').length;
    final absentCount =
        attendances.values.where((a) => a.status == 'absent').length;
    final lateCount =
        attendances.values.where((a) => a.status == 'late').length;

    final fraudReport = MiniAiService.analyzeSessionAnomalies(
      attendances: attendances,
      referenceLat: _teacherLat,
      referenceLng: _teacherLng,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Faire l\'appel'),
        actions: [
          IconButton(
            key: const Key('export_csv_button'),
            icon: const Icon(Icons.file_download),
            tooltip: 'Exporter en CSV',
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: provider.isLoading && students.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Session Header Card
                Card(
                  margin: const EdgeInsets.all(12),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _currentSession.subjectName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  Text(
                                    'Classe : ${_currentSession.className}',
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text(_currentSession.statusLabelFr),
                              backgroundColor: _currentSession.isOpen
                                  ? Colors.green.shade100
                                  : _currentSession.isClosed
                                      ? Colors.grey.shade200
                                      : Colors.amber.shade100,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildCountChip(
                              label: 'Présents',
                              count: presentCount,
                              color: Colors.green,
                            ),
                            _buildCountChip(
                              label: 'Absents',
                              count: absentCount,
                              color: Colors.red,
                            ),
                            _buildCountChip(
                              label: 'Retards',
                              count: lateCount,
                              color: Colors.orange,
                            ),
                          ],
                        ),
                        if (provider.unsyncedCount > 0) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.cloud_off,
                                  size: 18,
                                  color: Colors.amber.shade900,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${provider.unsyncedCount} pointage(s) hors-ligne',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    final count = await provider
                                        .syncOfflineAttendances(
                                      _currentSession.id,
                                    );
                                    if (context.mounted && count > 0) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '$count présence(s) synchronisée(s) !',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Synchroniser'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _toggleSessionStatus,
                          icon: Icon(
                            _currentSession.isOpen
                                ? Icons.lock
                                : Icons.lock_open,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _currentSession.isOpen
                                ? Colors.red.shade700
                                : Colors.green.shade700,
                            foregroundColor: Colors.white,
                          ),
                          label: Text(
                            _currentSession.isOpen
                                ? 'Clôturer l\'appel'
                                : 'Ouvrir l\'appel',
                          ),
                        ),
                        if (attendances.values.any((a) => a.isAutoDeclared)) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 16, color: Colors.orange),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Déclarations en attente de validation',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => provider
                                      .validateAllDeclarations(_currentSession.id),
                                  child: const Text('Tout valider'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (fraudReport.suspiciousCount > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.gpp_maybe,
                                    size: 18, color: Colors.red.shade700),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'IA Anti-Fraude GPS : ${fraudReport.suspiciousCount} pointage(s) suspect(s) détecté(s)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (fraudReport.verifiedCount > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.teal.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.teal.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.verified_user_outlined,
                                    size: 16, color: Colors.teal.shade700),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'IA Anti-Fraude GPS : ${fraudReport.verifiedCount} position(s) vérifiée(s) en salle',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.teal.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                // Students List
                Expanded(
                  child: students.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucun étudiant affecté à cette classe.',
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: students.length,
                          separatorBuilder: (_, index) =>
                              const Divider(height: 1),
                          itemBuilder: (ctx, index) {
                            final student = students[index];
                            final attendance = attendances[student.id];
                            final currentStatus = attendance?.status;
                            final gpsCheck =
                                fraudReport.resultsByStudent[student.id];

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    child: Text(
                                      student.fullName.isNotEmpty
                                          ? student.fullName[0].toUpperCase()
                                          : '?',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          student.fullName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          student.email,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                        if (attendance?.lat != null &&
                                            attendance?.lng != null) ...[
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.location_on,
                                                size: 12,
                                                color: Colors.blue,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                '${attendance!.lat!.toStringAsFixed(3)}, ${attendance.lng!.toStringAsFixed(3)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (attendance?.isAutoDeclared == true)
                                          Container(
                                            margin: const EdgeInsets.only(top: 3),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.amber.shade100,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'Auto-déclaré (en attente)',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.brown,
                                              ),
                                            ),
                                          )
                                        else if (attendance?.isValidated == true &&
                                            attendance?.formattedValidationDate != null)
                                          Text(
                                            'Validé (${attendance!.formattedValidationDate})',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.green.shade700,
                                            ),
                                          )
                                        else if (attendance?.isCorrected == true)
                                          Text(
                                            'Corrigé par l\'enseignant',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.blue.shade700,
                                            ),
                                          ),
                                        if (gpsCheck != null)
                                          Container(
                                            margin: const EdgeInsets.only(top: 3),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: gpsCheck.severity ==
                                                      GpsAnomalySeverity.high
                                                  ? Colors.red.shade100
                                                  : gpsCheck.severity ==
                                                          GpsAnomalySeverity
                                                              .medium
                                                      ? Colors.orange.shade100
                                                      : Colors.teal.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  gpsCheck.isSuspicious
                                                      ? Icons
                                                          .warning_amber_rounded
                                                      : Icons.verified_user,
                                                  size: 11,
                                                  color: gpsCheck.severity ==
                                                          GpsAnomalySeverity
                                                              .high
                                                      ? Colors.red.shade900
                                                      : gpsCheck.severity ==
                                                              GpsAnomalySeverity
                                                                  .medium
                                                          ? Colors
                                                              .orange.shade900
                                                          : Colors
                                                              .teal.shade800,
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    gpsCheck.badgeLabelFr,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: gpsCheck
                                                                  .severity ==
                                                              GpsAnomalySeverity
                                                                  .high
                                                          ? Colors.red.shade900
                                                          : gpsCheck.severity ==
                                                                  GpsAnomalySeverity
                                                                      .medium
                                                              ? Colors.orange
                                                                  .shade900
                                                              : Colors.teal
                                                                  .shade800,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  _buildAttendanceButton(
                                    key: Key('btn_present_${student.id}'),
                                    label: 'P',
                                    tooltip: 'Présent',
                                    isSelected: currentStatus == 'present',
                                    selectedColor: Colors.green,
                                    onTap: () => provider.markAttendance(
                                      sessionId: _currentSession.id,
                                      studentId: student.id,
                                      status: 'present',
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _buildAttendanceButton(
                                    key: Key('btn_absent_${student.id}'),
                                    label: 'A',
                                    tooltip: 'Absent',
                                    isSelected: currentStatus == 'absent',
                                    selectedColor: Colors.red,
                                    onTap: () => provider.markAttendance(
                                      sessionId: _currentSession.id,
                                      studentId: student.id,
                                      status: 'absent',
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _buildAttendanceButton(
                                    key: Key('btn_late_${student.id}'),
                                    label: 'R',
                                    tooltip: 'Retard',
                                    isSelected: currentStatus == 'late',
                                    selectedColor: Colors.orange,
                                    onTap: () => provider.markAttendance(
                                      sessionId: _currentSession.id,
                                      studentId: student.id,
                                      status: 'late',
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildCountChip({
    required String label,
    required int count,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceButton({
    required Key key,
    required String label,
    required String tooltip,
    required bool isSelected,
    required Color selectedColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? selectedColor : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? selectedColor : Colors.grey.shade400,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
