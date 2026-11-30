import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';
import 'package:projet_absence/presentation/screens/teacher/roll_call_screen.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_absences_screen.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_justifications_screen.dart';
import 'package:projet_absence/presentation/widgets/interactive_calendar_bar.dart';
import 'package:provider/provider.dart';

/// Teacher Home Screen showing the teacher's sessions and assignments,
/// allowing session creation and opening roll call.
class TeacherHomeScreen extends StatefulWidget {
  const TeacherHomeScreen({super.key});

  @override
  State<TeacherHomeScreen> createState() => _TeacherHomeScreenState();
}

class _TeacherHomeScreenState extends State<TeacherHomeScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _isWeekView = true;

  DateTime _getMonday(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<TeacherProvider?>(context, listen: false)
            ?.loadSessionsAndAssignments();
        Provider.of<TeacherAbsenceProvider?>(context, listen: false)
            ?.loadMyTeacherAbsences();
        Provider.of<JustificationProvider?>(context, listen: false)
            ?.loadNotifications();
      }
    });
  }

  void _showNotificationsSheet(BuildContext context) {
    final justifProvider =
        Provider.of<JustificationProvider?>(context, listen: false);
    if (justifProvider == null) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Consumer<JustificationProvider>(
          builder: (ctx, provider, _) {
            final notifs = provider.notifications;
            final dateFormat = DateFormat('dd/MM HH:mm');

            return Container(
              padding: const EdgeInsets.all(16.0),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mes Notifications',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (notifs.isEmpty)
                    const Expanded(
                      child: Center(child: Text('Aucune notification.')),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: notifs.length,
                        separatorBuilder: (_, index) => const Divider(height: 1),
                        itemBuilder: (ctx, index) {
                          final n = notifs[index];
                          return ListTile(
                            leading: Icon(
                              n.isRead
                                  ? Icons.notifications_none
                                  : Icons.notifications_active,
                              color: n.isRead ? Colors.grey : Colors.blue,
                            ),
                            title: Text(
                              n.title,
                              style: TextStyle(
                                fontWeight: n.isRead
                                    ? FontWeight.normal
                                    : FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n.body),
                                const SizedBox(height: 2),
                                Text(
                                  dateFormat.format(n.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              if (!n.isRead) {
                                provider.markNotificationAsRead(n.id);
                              }
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDeleteSession(BuildContext context, SessionEntity session) {
    final teacherProvider = context.read<TeacherProvider>();
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.red),
            SizedBox(width: 8),
            Expanded(child: Text('Supprimer la séance')),
          ],
        ),
        content: Text(
          'Voulez-vous vraiment supprimer la séance "${session.subjectName}" (${session.className}) ?\n\nToutes les présences associées seront également supprimées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(dlgCtx).pop();
              final ok = await teacherProvider.deleteSession(session.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Séance supprimée avec succès.'
                          : (teacherProvider.errorMessage ??
                              'Erreur lors de la suppression.'),
                    ),
                    backgroundColor:
                        ok ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                );
              }
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  void _showCreateSessionDialog(BuildContext context) {
    final provider = context.read<TeacherProvider>();
    final assignments = provider.assignments;

    if (assignments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vous n\'avez aucune affectation. Demandez au directeur de vous affecter à une matière et une classe.',
          ),
        ),
      );
      return;
    }

    TeachingAssignmentEntity selectedAssignment = assignments.first;
    DateTime selectedDate = DateTime.now();
    TimeOfDay startTime = const TimeOfDay(hour: 8, minute: 30);
    TimeOfDay endTime = const TimeOfDay(hour: 10, minute: 30);
    String? validationError;
    bool isSubmitting = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dateFormat = DateFormat('dd/MM/yyyy');
          final timeFmt = DateFormat('HH:mm');

          return AlertDialog(
            title: const Text('Créer une séance'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (validationError != null) ...[
                    Container(
                      key: const Key('session_validation_error'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 18,
                            color: Colors.red.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              validationError!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.red.shade900,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  DropdownButtonFormField<TeachingAssignmentEntity>(
                    initialValue: selectedAssignment,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Matière & Classe',
                    ),
                    items: assignments.map((a) {
                      return DropdownMenuItem(
                        value: a,
                        child: Text(
                          '${a.subjectName} (${a.className})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          selectedAssignment = val;
                          validationError = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Date'),
                    subtitle: Text(dateFormat.format(selectedDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 120)),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = picked;
                          validationError = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Début'),
                          subtitle: Text(startTime.format(context)),
                          trailing: const Icon(Icons.access_time),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: startTime,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                startTime = picked;
                                validationError = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Fin'),
                          subtitle: Text(endTime.format(context)),
                          trailing: const Icon(Icons.access_time_filled),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: endTime,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                endTime = picked;
                                validationError = null;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                key: const Key('confirm_create_session_button'),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final startsAt = DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day,
                          startTime.hour,
                          startTime.minute,
                        );
                        final endsAt = DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day,
                          endTime.hour,
                          endTime.minute,
                        );

                        if (!endsAt.isAfter(startsAt)) {
                          setDialogState(() {
                            validationError =
                                'L\'heure de fin doit être postérieure à l\'heure de début.';
                          });
                          return;
                        }

                        final conflict = provider.findConflictingSession(
                          startsAt: startsAt,
                          endsAt: endsAt,
                        );
                        if (conflict != null) {
                          setDialogState(() {
                            validationError =
                                'Conflit d\'horaire : vous avez déjà "${conflict.subjectName}" (${conflict.className}) de ${timeFmt.format(conflict.startsAt)} à ${timeFmt.format(conflict.endsAt)}. Deux séances ne peuvent pas être programmées en même temps.';
                          });
                          return;
                        }

                        setDialogState(() {
                          isSubmitting = true;
                          validationError = null;
                        });

                        final ok = await provider.createSession(
                          classId: selectedAssignment.classId,
                          subjectId: selectedAssignment.subjectId,
                          startsAt: startsAt,
                          endsAt: endsAt,
                        );

                        if (!ctx.mounted) return;
                        if (ok) {
                          Navigator.of(ctx).pop();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Séance créée avec succès.'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } else {
                          setDialogState(() {
                            isSubmitting = false;
                            validationError = provider.errorMessage ??
                                'Impossible de créer la séance (conflit d\'horaire).';
                          });
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Créer'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teacherProvider = Provider.of<TeacherProvider?>(context);
    final profile = context.watch<AuthProvider>().currentProfile;

    if (teacherProvider == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Espace Enseignant'),
          actions: [
            IconButton(
              key: const Key('logout_button'),
              tooltip: 'Se déconnecter',
              icon: const Icon(Icons.logout),
              onPressed: () => context.read<AuthProvider>().signOut(),
            ),
          ],
        ),
        body: Center(
          child: Text('Bienvenue, ${profile?.fullName ?? 'Enseignant'}'),
        ),
      );
    }

    final sessions = teacherProvider.sessions;
    final timeFormat = DateFormat('HH:mm');
    final dateFormat = DateFormat('dd/MM/yyyy');

    final List<SessionEntity> displayedSessions;
    if (_isWeekView) {
      final monday = _getMonday(_selectedDate);
      final startOfWeek = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
      final endOfWeek = startOfWeek.add(const Duration(days: 7));
      displayedSessions = sessions.where((s) {
        return s.startsAt.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            s.startsAt.isBefore(endOfWeek);
      }).toList();
    } else {
      displayedSessions = sessions.where((s) {
        return s.startsAt.year == _selectedDate.year &&
            s.startsAt.month == _selectedDate.month &&
            s.startsAt.day == _selectedDate.day;
      }).toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Espace Enseignant'),
            if (profile != null)
              Text(
                profile.fullName,
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
          Consumer<TeacherAbsenceProvider?>(
            builder: (ctx, absProvider, _) {
              final count = absProvider?.teacherPendingToJustifyCount ?? 0;
              return IconButton(
                tooltip: 'Mes absences (24h)',
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  child: const Icon(Icons.event_busy_outlined),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TeacherAbsencesScreen(),
                    ),
                  );
                },
              );
            },
          ),
          Consumer<JustificationProvider?>(
            builder: (ctx, justifProvider, _) {
              final unread = justifProvider?.unreadNotificationsCount ?? 0;
              return IconButton(
                tooltip: 'Notifications',
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: () => _showNotificationsSheet(context),
              );
            },
          ),
          IconButton(
            tooltip: 'Justificatifs d\'absence',
            icon: const Icon(Icons.assignment_turned_in_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TeacherJustificationsScreen(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              teacherProvider.loadSessionsAndAssignments();
              Provider.of<TeacherAbsenceProvider?>(context, listen: false)
                  ?.loadMyTeacherAbsences();
              Provider.of<JustificationProvider?>(context, listen: false)
                  ?.loadNotifications();
            },
          ),
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateSessionDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle séance'),
      ),
      body: Column(
        children: [
          InteractiveCalendarBar(
            selectedDate: _selectedDate,
            isWeekView: _isWeekView,
            onDateSelected: (d) => setState(() => _selectedDate = d),
            onViewModeChanged: (w) => setState(() => _isWeekView = w),
          ),
          const Divider(height: 1),
          Expanded(
            child: teacherProvider.isLoading && sessions.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : displayedSessions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.event_busy, size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text(
                                _isWeekView
                                    ? 'Aucune séance programmée cette semaine.'
                                    : 'Aucune séance programmée pour ce jour.',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                teacherProvider.assignments.isEmpty
                                    ? 'Le directeur ne vous a pas encore affecté à une classe/matière.'
                                    : 'Cliquez sur "Nouvelle séance" pour planifier un cours.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(
                            bottom: 80, top: 12, left: 12, right: 12),
                        itemCount: displayedSessions.length,
                        itemBuilder: (ctx, index) {
                          final session = displayedSessions[index];
                          final formattedDate = dateFormat.format(session.startsAt);

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RollCallScreen(session: session),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            session.subjectName,
                                            style: const TextStyle(
                                              fontSize: 17,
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
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.people_outline, size: 18),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Classe : ${session.className}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.access_time, size: 18),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$formattedDate • ${timeFormat.format(session.startsAt)} - ${timeFormat.format(session.endsAt)}',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            icon: Icon(
                                              session.isOpen
                                                  ? Icons.how_to_reg
                                                  : session.isClosed
                                                      ? Icons.assignment_outlined
                                                      : Icons.lock_open,
                                              size: 16,
                                            ),
                                            label: Text(
                                              session.isOpen
                                                  ? 'Accéder à l\'appel'
                                                  : session.isClosed
                                                      ? 'Consulter le rapport d\'appel'
                                                      : 'Lancer l\'appel',
                                              style: const TextStyle(fontSize: 12),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      RollCallScreen(session: session),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          key: Key('delete_session_${session.id}'),
                                          tooltip: 'Supprimer la séance',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                          ),
                                          onPressed: () => _confirmDeleteSession(
                                            context,
                                            session,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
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
