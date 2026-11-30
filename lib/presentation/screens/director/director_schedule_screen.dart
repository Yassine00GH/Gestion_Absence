import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/widgets/interactive_calendar_bar.dart';
import 'package:provider/provider.dart';

/// Interactive Timetable screen for the Director, allowing inspection of
/// sessions and attendance rolls across any class with day/week navigation.
class DirectorScheduleScreen extends StatefulWidget {
  final String? initialClassId;

  const DirectorScheduleScreen({super.key, this.initialClassId});

  @override
  State<DirectorScheduleScreen> createState() => _DirectorScheduleScreenState();
}

class _DirectorScheduleScreenState extends State<DirectorScheduleScreen> {
  String? _selectedClassId;
  DateTime _selectedDate = DateTime.now();
  bool _isWeekView = true;

  bool _isLoading = false;
  List<SessionEntity> _sessions = [];

  @override
  void initState() {
    super.initState();
    _selectedClassId = widget.initialClassId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final directorProvider = context.read<DirectorProvider>();
      if (_selectedClassId == null && directorProvider.classes.isNotEmpty) {
        setState(() {
          _selectedClassId = directorProvider.classes.first.id;
        });
      }
      if (_selectedClassId != null) {
        _fetchSessions();
      }
    });
  }

  DateTime _getMonday(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  Future<void> _fetchSessions() async {
    if (_selectedClassId == null) return;
    setState(() => _isLoading = true);
    final provider = context.read<DirectorProvider>();
    final results = await provider.loadClassSessions(_selectedClassId!);
    if (mounted) {
      setState(() {
        _sessions = results;
        _isLoading = false;
      });
    }
  }

  void _showSessionAttendances(SessionEntity session) async {
    final provider = context.read<DirectorProvider>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return FutureBuilder<List<AttendanceEntity>>(
          future: provider.loadSessionAttendances(session.id),
          builder: (ctx, snapshot) {
            final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.6,
              maxChildSize: 0.9,
              builder: (ctx, scrollController) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final attendances = snapshot.data ?? [];
                final presentCount = attendances.where((a) => a.status == 'present').length;
                final absentCount = attendances.where((a) => a.status == 'absent').length;
                final lateCount = attendances.where((a) => a.status == 'late').length;

                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            session.subjectName,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        Chip(label: Text(session.statusLabelFr)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Enseignant : ${session.teacherName ?? "Non assigné"} • ${dateFormat.format(session.startsAt)}',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Chip(
                          backgroundColor: Colors.green.shade100,
                          label: Text('$presentCount Présent(s)'),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          backgroundColor: Colors.red.shade100,
                          label: Text('$absentCount Absent(s)'),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          backgroundColor: Colors.orange.shade100,
                          label: Text('$lateCount En retard'),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Feuille d\'émargement',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (attendances.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: Text('Aucun émargement enregistré.')),
                      )
                    else
                      ...attendances.map((att) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              att.status == 'present'
                                  ? Icons.check_circle
                                  : att.status == 'late'
                                      ? Icons.access_time
                                      : Icons.cancel,
                              color: att.status == 'present'
                                  ? Colors.green
                                  : att.status == 'late'
                                      ? Colors.orange
                                      : Colors.red,
                            ),
                            title: Text(att.studentName ?? att.studentId),
                            subtitle: Text(
                              'Statut : ${att.statusLabelFr} • Déclaration : ${att.validationStatusLabelFr}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            isThreeLine: true,
                          ),
                        );
                      }),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DirectorProvider>();
    final classes = provider.classes;

    final dateFormat = DateFormat('dd/MM/yyyy');
    final timeFormat = DateFormat('HH:mm');

    // Filter sessions by week or day
    final List<SessionEntity> displayedSessions;
    if (_isWeekView) {
      final monday = _getMonday(_selectedDate);
      final startOfWeek = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
      final endOfWeek = startOfWeek.add(const Duration(days: 7));
      displayedSessions = _sessions.where((s) {
        return s.startsAt.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            s.startsAt.isBefore(endOfWeek);
      }).toList();
    } else {
      displayedSessions = _sessions.where((s) {
        return s.startsAt.year == _selectedDate.year &&
            s.startsAt.month == _selectedDate.month &&
            s.startsAt.day == _selectedDate.day;
      }).toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emploi du temps interactif'),
      ),
      body: Column(
        children: [
          // Class picker
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.grey.shade50,
            child: DropdownButtonFormField<String>(
              key: ValueKey(_selectedClassId),
              initialValue: _selectedClassId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Sélectionner une classe',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              items: classes.map((c) {
                return DropdownMenuItem<String>(
                  value: c.id,
                  child: Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedClassId = val);
                  _fetchSessions();
                }
              },
            ),
          ),
          InteractiveCalendarBar(
            selectedDate: _selectedDate,
            isWeekView: _isWeekView,
            onDateSelected: (d) => setState(() => _selectedDate = d),
            onViewModeChanged: (w) => setState(() => _isWeekView = w),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : displayedSessions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.event_busy, size: 56, color: Colors.grey),
                              const SizedBox(height: 12),
                              Text(
                                _isWeekView
                                    ? 'Aucune séance cette semaine pour cette classe.'
                                    : 'Aucune séance programmée ce jour.',
                                style: const TextStyle(fontSize: 15, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: displayedSessions.length,
                        itemBuilder: (ctx, index) {
                          final session = displayedSessions[index];
                          final formattedDate = dateFormat.format(session.startsAt);

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          session.subjectName,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Chip(
                                        label: Text(session.statusLabelFr),
                                        backgroundColor: session.isOpen
                                            ? Colors.green.shade100
                                            : session.isClosed
                                                ? Colors.grey.shade200
                                                : Colors.amber.shade100,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  if (session.teacherName != null) ...[
                                    Row(
                                      children: [
                                        const Icon(Icons.person_outline, size: 16),
                                        const SizedBox(width: 6),
                                        Text('Prof. ${session.teacherName!}'),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Row(
                                    children: [
                                      const Icon(Icons.access_time, size: 16),
                                      const SizedBox(width: 6),
                                      Text(
                                        '$formattedDate • ${timeFormat.format(session.startsAt)} - ${timeFormat.format(session.endsAt)}',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.visibility_outlined, size: 18),
                                    label: const Text('Consulter la feuille d\'émargement'),
                                    onPressed: () => _showSessionAttendances(session),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
