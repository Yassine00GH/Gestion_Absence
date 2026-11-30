import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/providers/student_provider.dart';
import 'package:projet_absence/presentation/widgets/interactive_calendar_bar.dart';
import 'package:provider/provider.dart';

/// Student Home Screen featuring Timetable, Absences Stats, and Justifications.
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<StudentProvider?>(context, listen: false)?.loadDashboard();
        final justif = Provider.of<JustificationProvider?>(context, listen: false);
        justif?.loadStudentJustifications();
        justif?.loadNotifications();
      }
    });
  }

  void _showNotificationsSheet(BuildContext context) {
    final justifProvider = Provider.of<JustificationProvider?>(context, listen: false);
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
                      child: Center(
                        child: Text('Aucune notification.'),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final studentProvider = Provider.of<StudentProvider?>(context);
    final profile = context.watch<AuthProvider>().currentProfile;

    if (studentProvider == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Espace Étudiant'),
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
          child: Text('Bienvenue, ${profile?.fullName ?? 'Étudiant'}'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Espace Étudiant'),
            if (profile != null)
              Text(
                profile.fullName,
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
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
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              studentProvider.loadDashboard();
              final justif = Provider.of<JustificationProvider?>(context, listen: false);
              justif?.loadStudentJustifications();
              justif?.loadNotifications();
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
      body: studentProvider.isLoading &&
              studentProvider.schedule.isEmpty &&
              studentProvider.subjectStats.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _currentIndex,
              children: [
                _ScheduleTab(profile: profile),
                const _AbsencesStatsTab(),
                _JustificationsTab(studentProvider: studentProvider),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
          if (index == 2) {
            Provider.of<JustificationProvider?>(context, listen: false)
                ?.loadStudentJustifications();
          } else if (index == 0) {
            Provider.of<StudentProvider?>(context, listen: false)
                ?.loadDashboard();
            Provider.of<JustificationProvider?>(context, listen: false)
                ?.loadStudentJustifications();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Emploi du temps',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Mes Absences',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Justificatifs',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TAB 1 : Emploi du temps & Pointage
// -----------------------------------------------------------------------------
class _ScheduleTab extends StatefulWidget {
  final dynamic profile;

  const _ScheduleTab({required this.profile});

  @override
  State<_ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<_ScheduleTab> {
  DateTime _selectedDate = DateTime.now();
  bool _isWeekView = true;

  DateTime _getMonday(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final schedule = provider.schedule;
    final timeFormat = DateFormat('HH:mm');
    final dateFormat = DateFormat('dd/MM/yyyy');

    if (widget.profile?.classId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline, size: 56, color: Colors.blue),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucune classe attribuée',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Veuillez contacter le directeur pour être affecté à votre classe et accéder à votre emploi du temps.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final List<SessionEntity> displayedSessions;
    if (_isWeekView) {
      final monday = _getMonday(_selectedDate);
      final startOfWeek = DateTime(monday.year, monday.month, monday.day, 0, 0, 0);
      final endOfWeek = startOfWeek.add(const Duration(days: 7));
      displayedSessions = schedule.where((s) {
        return s.startsAt.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            s.startsAt.isBefore(endOfWeek);
      }).toList();
    } else {
      displayedSessions = schedule.where((s) {
        return s.startsAt.year == _selectedDate.year &&
            s.startsAt.month == _selectedDate.month &&
            s.startsAt.day == _selectedDate.day;
      }).toList();
    }

    return Column(
      children: [
        InteractiveCalendarBar(
          selectedDate: _selectedDate,
          isWeekView: _isWeekView,
          onDateSelected: (d) => setState(() => _selectedDate = d),
          onViewModeChanged: (w) => setState(() => _isWeekView = w),
        ),
        const Divider(height: 1),
        Expanded(
          child: displayedSessions.isEmpty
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
                              ? 'Aucune séance cette semaine pour votre classe.'
                              : 'Aucune séance prévue ce jour.',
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
                    final attendance = provider.getAttendance(session.id);
                    final isPresent = attendance?.status == 'present';
                    final isLate = attendance?.status == 'late';
                    final isAbsent = attendance?.status == 'absent';
                    final justifProvider =
                        Provider.of<JustificationProvider?>(context);
                    final justif = (attendance != null && justifProvider != null)
                        ? justifProvider.studentJustifications
                            .where((j) => j.attendanceId == attendance.id)
                            .firstOrNull
                        : null;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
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
                            const SizedBox(height: 6),
                            if (session.teacherName != null) ...[
                              Row(
                                children: [
                                  const Icon(Icons.person_outline, size: 16),
                                  const SizedBox(width: 6),
                                  Text(session.teacherName!),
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
                            const SizedBox(height: 12),
                            if (session.isOpen) ...[
                              if (isPresent)
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: attendance?.isAutoDeclared == true
                                        ? Colors.amber.shade50
                                        : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: attendance?.isAutoDeclared == true
                                          ? Colors.amber.shade300
                                          : Colors.green.shade300,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        attendance?.isAutoDeclared == true
                                            ? Icons.pending_actions
                                            : Icons.check_circle,
                                        color: attendance?.isAutoDeclared == true
                                            ? Colors.amber.shade800
                                            : Colors.green,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        attendance?.isAutoDeclared == true
                                            ? 'Présence auto-déclarée (en attente)'
                                            : 'Présence validée',
                                        style: TextStyle(
                                          color: attendance?.isAutoDeclared == true
                                              ? Colors.amber.shade900
                                              : Colors.green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (isLate)
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.orange.shade300),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.access_time, color: Colors.orange),
                                      SizedBox(width: 8),
                                      Text(
                                        'En retard',
                                        style: TextStyle(
                                          color: Colors.orange,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (isAbsent)
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.red.shade300),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.cancel, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text(
                                        'Marqué Absent par l\'enseignant',
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade700,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.touch_app),
                                  label: const Text('Pointer ma présence'),
                                  onPressed: () async {
                                    final success =
                                        await provider.checkIn(session.id);
                                    if (context.mounted && !success) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            provider.errorMessage ??
                                                'Erreur lors du pointage.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                            ] else if (session.isClosed) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Chip(
                                    avatar: Icon(
                                      isPresent
                                          ? Icons.check_circle
                                          : isLate
                                              ? Icons.access_time
                                              : Icons.cancel,
                                      color: isPresent
                                          ? Colors.green
                                          : isLate
                                              ? Colors.orange
                                              : Colors.red,
                                      size: 18,
                                    ),
                                    label: Text(
                                      isPresent
                                          ? 'Présent'
                                          : isLate
                                              ? 'En retard'
                                              : 'Absent',
                                      style: TextStyle(
                                        color: isPresent
                                            ? Colors.green
                                            : isLate
                                                ? Colors.orange
                                                : Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (!isPresent && !isLate) ...[
                                    if (justif == null)
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          foregroundColor: Colors.deepPurple,
                                          side: const BorderSide(color: Colors.deepPurple),
                                        ),
                                        icon: const Icon(Icons.note_add_outlined, size: 16),
                                        label: const Text(
                                          'Justifier l\'absence',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                        onPressed: () {
                                          showStudentJustificationDialog(
                                            context,
                                            studentProvider: provider,
                                            initialAttendanceId: attendance?.id,
                                          );
                                        },
                                      )
                                    else if (justif.isPending)
                                      Chip(
                                        avatar: const Icon(Icons.hourglass_top, size: 14, color: Colors.brown),
                                        label: const Text('En attente prof', style: TextStyle(fontSize: 11)),
                                        backgroundColor: Colors.amber.shade100,
                                      )
                                    else if (justif.isAccepted || justif.isDirectorAccepted)
                                      Chip(
                                        avatar: const Icon(Icons.check_circle, size: 14, color: Colors.green),
                                        label: const Text('Absence justifiée', style: TextStyle(fontSize: 11)),
                                        backgroundColor: Colors.green.shade100,
                                      )
                                    else if (justif.isEscalated)
                                      Chip(
                                        avatar: const Icon(Icons.gavel, size: 14, color: Colors.deepOrange),
                                        label: const Text('Arbitrage direction', style: TextStyle(fontSize: 11)),
                                        backgroundColor: Colors.orange.shade100,
                                      )
                                    else if (justif.isDirectorRejected)
                                      Chip(
                                        avatar: const Icon(Icons.block, size: 14, color: Colors.red),
                                        label: const Text('Rejeté direction', style: TextStyle(fontSize: 11)),
                                        backgroundColor: Colors.red.shade100,
                                      )
                                    else if (justif.canEscalate)
                                      Chip(
                                        avatar: const Icon(Icons.cancel, size: 14, color: Colors.red),
                                        label: const Text('Refusé par prof', style: TextStyle(fontSize: 11)),
                                        backgroundColor: Colors.red.shade100,
                                      ),
                                  ],
                                ],
                              ),
                              if (!isPresent && !isLate && justif != null && justif.canEscalate) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.red.shade300),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 18),
                                          const SizedBox(width: 6),
                                          const Expanded(
                                            child: Text(
                                              'Justificatif refusé par l\'enseignant',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.red,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (justif.teacherComment != null && justif.teacherComment!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Motif : "${justif.teacherComment}"',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                            color: Colors.red.shade900,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.deepOrange.shade600,
                                          foregroundColor: Colors.white,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        icon: const Icon(Icons.gavel, size: 16),
                                        label: const Text('Contester ce refus auprès du directeur'),
                                        onPressed: () {
                                          if (justifProvider != null) {
                                            showEscalateJustificationDialog(
                                              context,
                                              justification: justif,
                                              justifProvider: justifProvider,
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// TAB 2 : Mes Absences & Taux d'absentéisme
// -----------------------------------------------------------------------------
class _AbsencesStatsTab extends StatelessWidget {
  const _AbsencesStatsTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final stats = provider.subjectStats;
    final overallRate = provider.overallAbsenceRate;
    final totalAbsences = provider.totalAbsences;
    final aiInsight = MiniAiService.predictPersonalInsight(
      subjectStats: stats,
      overallAbsenceRate: overallRate,
      totalAbsences: totalAbsences,
    );
    final Color aiColor = aiInsight.level == AiRiskLevel.high
        ? Colors.red.shade700
        : aiInsight.level == AiRiskLevel.moderate
            ? Colors.orange.shade800
            : Colors.teal.shade700;
    final Color aiBg = aiInsight.level == AiRiskLevel.high
        ? Colors.red.shade50
        : aiInsight.level == AiRiskLevel.moderate
            ? Colors.orange.shade50
            : Colors.teal.shade50;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: overallRate >= 20.0
                ? Colors.red.shade50
                : Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  Text(
                    'Taux d\'absence global',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$overallRate%',
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      color: overallRate >= 20.0
                          ? Colors.red.shade700
                          : Colors.blue.shade800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$totalAbsences absence${totalAbsences > 1 ? 's' : ''} au total',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Mini-AI Personal Insight Card
          Card(
            color: aiBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: aiColor.withAlpha(90)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 18, color: aiColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Conseil IA • ${aiInsight.headlineFr}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: aiColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (aiInsight.riskScore / 100.0).clamp(0.0, 1.0),
                    backgroundColor: Colors.white,
                    color: aiColor,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    aiInsight.adviceFr,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Absences par matière',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          if (stats.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Center(
                  child: Text('Aucune absence enregistrée pour le moment.'),
                ),
              ),
            )
          else
            ...stats.map((s) {
              final percent = s.absenceRatePercent;
              final isHigh = percent >= 20.0;

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              s.subjectName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Text(
                            '$percent%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isHigh ? Colors.red : Colors.grey.shade800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (percent / 100.0).clamp(0.0, 1.0),
                        backgroundColor: Colors.grey.shade200,
                        color: isHigh ? Colors.red : Colors.blue,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${s.absentCount} absence${s.absentCount > 1 ? 's' : ''} sur ${s.totalSessions} séance${s.totalSessions > 1 ? 's' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Escalade / Contestation vers la Direction
// -----------------------------------------------------------------------------
void showEscalateJustificationDialog(
  BuildContext context, {
  required JustificationEntity justification,
  required JustificationProvider justifProvider,
}) {
  showDialog<void>(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.gavel, color: Colors.deepOrange),
          SizedBox(width: 8),
          Expanded(child: Text('Contester le refus')),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vous contestez la décision de l\'enseignant. Cette demande sera directement transmise au Directeur pour un arbitrage final.',
            style: TextStyle(fontSize: 14),
          ),
          if (justification.teacherComment != null &&
              justification.teacherComment!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Motif du refus enseignant :',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    justification.teacherComment!,
                    style: TextStyle(fontSize: 12, color: Colors.red.shade900),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Souhaitez-vous soumettre ce litige à la Direction ?',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlgCtx).pop(),
          child: const Text('Annuler'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepOrange,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.gavel, size: 16),
          label: const Text('Confirmer l\'escalade'),
          onPressed: () async {
            Navigator.of(dlgCtx).pop();
            final ok =
                await justifProvider.escalateJustification(justification.id);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Réclamation transmise avec succès au directeur pour arbitrage !'
                        : (justifProvider.errorMessage ??
                            'Erreur lors de l\'escalade.'),
                  ),
                  backgroundColor:
                      ok ? Colors.green.shade700 : Colors.red.shade700,
                ),
              );
            }
          },
        ),
      ],
    ),
  );
}

// -----------------------------------------------------------------------------
// TAB 3 : Justificatifs
// -----------------------------------------------------------------------------
void showStudentJustificationDialog(
  BuildContext context, {
  required StudentProvider studentProvider,
  String? initialAttendanceId,
}) {
  final absentAttendances = studentProvider.myAttendances.values
      .where((a) => a.status == 'absent')
      .toList();

  if (absentAttendances.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Vous n\'avez aucune absence enregistrée à justifier.'),
      ),
    );
    return;
  }

  final reasonController = TextEditingController();
  String selectedAttendanceId = (initialAttendanceId != null &&
          absentAttendances.any((a) => a.id == initialAttendanceId))
      ? initialAttendanceId
      : absentAttendances.first.id;
  String? selectedFileName;
  List<int>? selectedFileBytes;

  final dateFormat = DateFormat('dd/MM/yyyy');
  final timeFormat = DateFormat('HH:mm');

  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Déposer un justificatif'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey(selectedAttendanceId),
                initialValue: selectedAttendanceId,
                decoration: const InputDecoration(
                  labelText: 'Absence concernée',
                  border: OutlineInputBorder(),
                ),
                isExpanded: true,
                items: absentAttendances.map((a) {
                  final session = studentProvider.schedule
                      .where((s) => s.id == a.sessionId)
                      .firstOrNull;
                  final subjectTitle = session?.subjectName ?? 'Séance';
                  final dateStr = session != null
                      ? '${dateFormat.format(session.startsAt)} (${timeFormat.format(session.startsAt)} - ${timeFormat.format(session.endsAt)})'
                      : a.sessionId.substring(0, 8);
                  return DropdownMenuItem(
                    value: a.id,
                    child: Text(
                      '$subjectTitle • $dateStr',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedAttendanceId = val);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motif (ex: Certificat médical, urgence)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pièce justificative (PDF ou Image) :',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              if (selectedFileName != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf, color: Colors.blue, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          selectedFileName!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setDialogState(() {
                            selectedFileName = null;
                            selectedFileBytes = null;
                          });
                        },
                      ),
                    ],
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Choisir un fichier (PDF / Image)'),
                      onPressed: () async {
                        try {
                          final List<PlatformFile> files =
                              await FilePicker.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
                          );
                          if (files.isNotEmpty) {
                            final file = files.first;
                            final bytes = await file.readAsBytes();
                            setDialogState(() {
                              selectedFileName = file.name;
                              selectedFileBytes = bytes;
                            });
                          }
                        } catch (_) {}
                      },
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      icon: const Icon(Icons.note_add_outlined, size: 16),
                      label: const Text(
                        'Ou insérer un exemple de certificat PDF',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () {
                        setDialogState(() {
                          selectedFileName = 'certificat_medical.pdf';
                          selectedFileBytes = [
                            0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34
                          ];
                        });
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) return;

              Navigator.of(ctx).pop();

              final justifProvider =
                  Provider.of<JustificationProvider?>(context, listen: false);
              if (justifProvider != null) {
                final success = await justifProvider.submitJustification(
                  attendanceId: selectedAttendanceId,
                  reason: reason,
                  fileBytes: selectedFileBytes,
                  fileName: selectedFileName,
                );

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Justificatif envoyé à l\'enseignant !'
                            : (justifProvider.errorMessage ?? 'Erreur lors de l\'envoi.'),
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Envoyer'),
          ),
        ],
      ),
    ),
  );
}

class _JustificationsTab extends StatelessWidget {
  final StudentProvider studentProvider;

  const _JustificationsTab({required this.studentProvider});

  void _showSubmitJustificationDialog(BuildContext context) {
    showStudentJustificationDialog(context, studentProvider: studentProvider);
  }

  @override
  Widget build(BuildContext context) {
    final justifProvider = Provider.of<JustificationProvider?>(context);
    final justifications = justifProvider?.studentJustifications ?? [];
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSubmitJustificationDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Justifier une absence'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await justifProvider?.loadStudentJustifications();
        },
        child: justifications.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.description_outlined,
                          size: 56, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        'Aucun justificatif déposé.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Cliquez sur "Justifier une absence" pour soumettre un certificat.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 80, top: 12, left: 12, right: 12),
                itemCount: justifications.length,
                itemBuilder: (ctx, index) {
                final item = justifications[index];
                final isAccepted = item.isAccepted || item.isDirectorAccepted;
                final isRejected = item.isRejected || item.isDirectorRejected;
                final isEscalated = item.isEscalated;

                Color chipBg = Colors.amber.shade100;
                Color chipFg = Colors.brown.shade800;
                if (isAccepted) {
                  chipBg = Colors.green.shade100;
                  chipFg = Colors.green.shade900;
                } else if (isRejected) {
                  chipBg = Colors.red.shade100;
                  chipFg = Colors.red.shade900;
                } else if (isEscalated) {
                  chipBg = Colors.orange.shade100;
                  chipFg = Colors.deepOrange.shade900;
                }

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.subjectName ?? 'Séance d\'absence',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(
                                item.statusLabelFr,
                                style: TextStyle(
                                  color: chipFg,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              backgroundColor: chipBg,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Mon motif : ${item.reason}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        if (item.filePath != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.attach_file,
                                  size: 14, color: Colors.blue),
                              const SizedBox(width: 4),
                              Text(
                                'Pièce jointe attachée',
                                style: TextStyle(
                                  color: Colors.blue.shade700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (item.teacherComment != null &&
                            item.teacherComment!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Motif du refus enseignant :',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.red,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.teacherComment!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (item.directorComment != null &&
                            item.directorComment!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isAccepted
                                  ? Colors.green.shade50
                                  : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isAccepted
                                    ? Colors.green.shade200
                                    : Colors.red.shade200,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Décision Direction :',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: isAccepted
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.directorComment!,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (item.canEscalate) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepOrange.shade600,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.gavel, size: 18),
                              label: const Text('Contester ce refus auprès du directeur'),
                              onPressed: () {
                                if (justifProvider != null) {
                                  showEscalateJustificationDialog(
                                    context,
                                    justification: item,
                                    justifProvider: justifProvider,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'Déposé le ${dateFormat.format(item.createdAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      ),
    );
  }
}
