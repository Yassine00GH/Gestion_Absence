import 'package:flutter/material.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:projet_absence/presentation/screens/director/director_ai_assistant_screen.dart';
import 'package:projet_absence/presentation/screens/director/director_audit_screen.dart';
import 'package:projet_absence/presentation/screens/director/director_schedule_screen.dart';
import 'package:projet_absence/presentation/screens/director/director_teacher_absences_screen.dart';
import 'package:provider/provider.dart';

/// Director Home Screen with 3 main management tabs:
/// 1. Classes & Matières
/// 2. Affectations enseignants
/// 3. Gestion des comptes & affectation des étudiants
class DirectorHomeScreen extends StatefulWidget {
  const DirectorHomeScreen({super.key});

  @override
  State<DirectorHomeScreen> createState() => _DirectorHomeScreenState();
}

class _DirectorHomeScreenState extends State<DirectorHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<DirectorProvider?>(context, listen: false)?.loadAll();
        Provider.of<JustificationProvider?>(context, listen: false)
            ?.loadDirectorEscalatedJustifications();
        Provider.of<TeacherAbsenceProvider?>(context, listen: false)
            ?.loadAllTeacherAbsences();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final directorProvider = Provider.of<DirectorProvider?>(context);
    final justifProvider = Provider.of<JustificationProvider?>(context);
    final teacherAbsenceProvider = Provider.of<TeacherAbsenceProvider?>(context);
    final profile = context.watch<AuthProvider>().currentProfile;
    final pendingAccountsCount = directorProvider == null
        ? 0
        : directorProvider.profiles.where((p) => !p.isActive).length;

    if (directorProvider == null) {
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Espace Directeur'),
              if (profile != null)
                Text(
                  profile.fullName,
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
          actions: [
            IconButton(
              key: const Key('logout_button'),
              tooltip: 'Se déconnecter',
              icon: const Icon(Icons.logout),
              onPressed: () => context.read<AuthProvider>().signOut(),
            ),
          ],
        ),
        body: const Center(child: Text('Administration')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Espace Directeur'),
            if (profile != null)
              Text(
                profile.fullName,
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Absences enseignants',
            icon: (teacherAbsenceProvider?.directorActionCount ?? 0) > 0
                ? Badge(
                    label: Text('${teacherAbsenceProvider!.directorActionCount}'),
                    child: const Icon(Icons.person_off_outlined),
                  )
                : const Icon(Icons.person_off_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DirectorTeacherAbsencesScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Emploi du temps',
            icon: const Icon(Icons.calendar_month),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DirectorScheduleScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Journal d\'audit',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DirectorAuditScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<DirectorProvider>().loadAll();
              Provider.of<JustificationProvider?>(context, listen: false)
                  ?.loadDirectorEscalatedJustifications();
              Provider.of<TeacherAbsenceProvider?>(context, listen: false)
                  ?.loadAllTeacherAbsences();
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
      body: directorProvider.isLoading &&
              directorProvider.classes.isEmpty &&
              directorProvider.profiles.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Chargement des données administratives...'),
                ],
              ),
            )
          : IndexedStack(
              index: _currentIndex,
              children: const [
                _ClassesAndSubjectsTab(),
                _TeachingAssignmentsTab(),
                _AccountsManagementTab(),
                _ArbitrationTab(),
                _StatisticsAndAlertsTab(),
              ],
            ),
      floatingActionButton: _currentIndex == 1
          ? null
          : FloatingActionButton.extended(
              heroTag: 'director_ai_fab',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DirectorAiAssistantScreen(),
                ),
              ),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Assistant IA'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
          if (index == 3) {
            Provider.of<JustificationProvider?>(context, listen: false)
                ?.loadDirectorEscalatedJustifications();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Classes',
          ),
          const NavigationDestination(
            icon: Icon(Icons.assignment_ind_outlined),
            selectedIcon: Icon(Icons.assignment_ind),
            label: 'Affectations',
          ),
          NavigationDestination(
            icon: pendingAccountsCount > 0
                ? Badge(
                    label: Text('$pendingAccountsCount'),
                    child: const Icon(Icons.manage_accounts_outlined),
                  )
                : const Icon(Icons.manage_accounts_outlined),
            selectedIcon: const Icon(Icons.manage_accounts),
            label: 'Comptes',
          ),
          NavigationDestination(
            icon: justifProvider != null &&
                    justifProvider.directorEscalatedCount > 0
                ? Badge(
                    label: Text('${justifProvider.directorEscalatedCount}'),
                    child: const Icon(Icons.gavel_outlined),
                  )
                : const Icon(Icons.gavel_outlined),
            selectedIcon: const Icon(Icons.gavel),
            label: 'Arbitrage',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Stats',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TAB 1 : Classes & Matières
// -----------------------------------------------------------------------------
class _ClassesAndSubjectsTab extends StatelessWidget {
  const _ClassesAndSubjectsTab();

  void _showAddClassDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle Classe'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Nom de la classe (ex: DSI3-C)',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.of(ctx).pop();
                await context.read<DirectorProvider>().createClass(name);
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  void _showAddSubjectDialog(BuildContext context) {
    final nameController = TextEditingController();
    final codeController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle Matière'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Nom de la matière (ex: Intelligence Artificielle)',
              ),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeController,
              decoration: const InputDecoration(
                labelText: 'Code (optionnel, ex: IA-M1)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                Navigator.of(ctx).pop();
                await context.read<DirectorProvider>().createSubject(
                      name: name,
                      code: codeController.text.trim(),
                    );
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DirectorProvider>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Classes
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Classes (${provider.classes.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.add),
                        tooltip: 'Ajouter une classe',
                        onPressed: () => _showAddClassDialog(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (provider.classes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text('Aucune classe enregistrée.'),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: provider.classes.map((cls) {
                        return InputChip(
                          avatar: const Icon(Icons.calendar_month, size: 16),
                          label: Text(cls.name),
                          tooltip: 'Consulter l\'emploi du temps de ${cls.name}',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DirectorScheduleScreen(initialClassId: cls.id),
                            ),
                          ),
                          deleteIcon: const Icon(Icons.close, size: 18),
                          onDeleted: () => provider.deleteClass(cls.id),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Section Matières
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Matières (${provider.subjects.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.add),
                        tooltip: 'Ajouter une matière',
                        onPressed: () => _showAddSubjectDialog(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (provider.subjects.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text('Aucune matière enregistrée.'),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: provider.subjects.length,
                      separatorBuilder: (_, index) => const Divider(height: 1),
                      itemBuilder: (ctx, index) {
                        final subject = provider.subjects[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(subject.name),
                          subtitle: subject.code != null
                              ? Text('Code : ${subject.code}')
                              : null,
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () => provider.deleteSubject(subject.id),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TAB 2 : Affectations Enseignants <-> Matières/Classes
// -----------------------------------------------------------------------------
class _TeachingAssignmentsTab extends StatelessWidget {
  const _TeachingAssignmentsTab();

  void _showAddAssignmentDialog(BuildContext context) {
    final provider = context.read<DirectorProvider>();
    final teachers = provider.profiles
        .where((p) => p.role == UserRole.teacher && p.isActive)
        .toList();
    final subjects = provider.subjects;
    final classes = provider.classes;

    if (teachers.isEmpty || subjects.isEmpty || classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vous devez avoir au moins un enseignant actif, une matière et une classe.',
          ),
        ),
      );
      return;
    }

    String selectedTeacherId = teachers.first.id;
    String selectedSubjectId = subjects.first.id;
    String selectedClassId = classes.first.id;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nouvelle Affectation'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedTeacherId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Enseignant'),
                  items: teachers.map((t) {
                    return DropdownMenuItem(
                      value: t.id,
                      child: Text(
                        t.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedTeacherId = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedSubjectId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Matière'),
                  items: subjects.map((s) {
                    return DropdownMenuItem(
                      value: s.id,
                      child: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedSubjectId = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedClassId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Classe'),
                  items: classes.map((c) {
                    return DropdownMenuItem(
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
                      setDialogState(() => selectedClassId = val);
                    }
                  },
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
                Navigator.of(ctx).pop();
                await context
                    .read<DirectorProvider>()
                    .createTeachingAssignment(
                      teacherId: selectedTeacherId,
                      subjectId: selectedSubjectId,
                      classId: selectedClassId,
                    );
              },
              child: const Text('Affecter'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DirectorProvider>();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddAssignmentDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Affecter'),
      ),
      body: provider.assignments.isEmpty
          ? const Center(
              child: Text(
                'Aucune affectation d\'enseignant.\nCliquez sur "Affecter" pour en créer une.',
                textAlign: TextAlign.center,
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80, top: 12, left: 12, right: 12),
              itemCount: provider.assignments.length,
              itemBuilder: (ctx, index) {
                final a = provider.assignments[index];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.co_present),
                    ),
                    title: Text(
                      a.teacherName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${a.subjectName} • Classe : ${a.className}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => provider.deleteTeachingAssignment(a.id),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// TAB 3 : Gestion des Comptes (Rôle, Statut Actif, Affectation Étudiant -> Classe)
// -----------------------------------------------------------------------------
class _AccountsManagementTab extends StatefulWidget {
  const _AccountsManagementTab();

  @override
  State<_AccountsManagementTab> createState() => _AccountsManagementTabState();
}

class _AccountsManagementTabState extends State<_AccountsManagementTab> {
  UserRole? _filterRole;
  bool _onlyPendingActivation = false;

  void _showAssignClassDialog(BuildContext context, String studentId, String currentClassId) {
    final classes = context.read<DirectorProvider>().classes;
    String? selected = currentClassId.isEmpty ? (classes.isNotEmpty ? classes.first.id : null) : currentClassId;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Affecter à une classe'),
          content: DropdownButtonFormField<String?>(
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Classe'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'Aucune classe',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ...classes.map(
                (c) => DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (val) {
              setDialogState(() => selected = val);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await context.read<DirectorProvider>().assignStudentToClass(
                      studentId: studentId,
                      classId: selected,
                    );
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DirectorProvider>();
    final currentUserId = context.watch<AuthProvider>().currentProfile?.id;

    final pendingCount = provider.profiles.where((p) => !p.isActive).length;
    final filtered = provider.profiles.where((p) {
      if (_onlyPendingActivation && p.isActive) return false;
      if (_filterRole != null && p.role != _filterRole) return false;
      return true;
    }).toList();

    return Column(
      children: [
        // Role & activation filter chips (horizontally scrollable to avoid overflow)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Tous'),
                selected: _filterRole == null && !_onlyPendingActivation,
                onSelected: (_) => setState(() {
                  _filterRole = null;
                  _onlyPendingActivation = false;
                }),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text('En attente ($pendingCount)'),
                selected: _onlyPendingActivation,
                onSelected: (sel) => setState(() {
                  _onlyPendingActivation = sel;
                  if (sel) _filterRole = null;
                }),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Étudiants'),
                selected: _filterRole == UserRole.student && !_onlyPendingActivation,
                onSelected: (_) => setState(() {
                  _onlyPendingActivation = false;
                  _filterRole = UserRole.student;
                }),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Enseignants'),
                selected: _filterRole == UserRole.teacher && !_onlyPendingActivation,
                onSelected: (_) => setState(() {
                  _onlyPendingActivation = false;
                  _filterRole = UserRole.teacher;
                }),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('Aucun compte trouvé.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, index) {
                    final profile = filtered[index];
                    final isSelf = profile.id == currentUserId;
                    final className = provider.classes
                        .where((c) => c.id == profile.classId)
                        .map((c) => c.name)
                        .firstOrNull;

                    return Card(
                      shape: !profile.isActive
                          ? RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.orange.shade300),
                            )
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!profile.isActive) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: Colors.orange.shade300),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.hourglass_top,
                                        size: 14,
                                        color: Colors.orange.shade900),
                                    const SizedBox(width: 4),
                                    Text(
                                      'En attente d\'activation (connexion bloquée)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profile.fullName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      Text(
                                        profile.email,
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Chip(
                                  label: Text(profile.role.labelFr),
                                  backgroundColor: profile.role == UserRole.student
                                      ? Colors.blue.shade50
                                      : profile.role == UserRole.teacher
                                          ? Colors.green.shade50
                                          : Colors.purple.shade50,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (profile.role == UserRole.student) ...[
                              Row(
                                children: [
                                  Text(
                                    'Classe : ${className ?? 'Non affecté'}',
                                    style: const TextStyle(fontWeight: FontWeight.w500),
                                  ),
                                  const Spacer(),
                                  TextButton.icon(
                                    icon: const Icon(Icons.edit, size: 16),
                                    label: const Text('Changer classe'),
                                    onPressed: () => _showAssignClassDialog(
                                      context,
                                      profile.id,
                                      profile.classId ?? '',
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(),
                            ],
                            Row(
                              children: [
                                Text(profile.isActive ? 'Actif' : 'Désactivé'),
                                Switch(
                                  value: profile.isActive,
                                  onChanged: isSelf
                                      ? null
                                      : (val) {
                                          provider.toggleUserStatus(
                                            userId: profile.id,
                                            isActive: val,
                                          );
                                        },
                                ),
                                const Spacer(),
                                if (!isSelf && profile.role != UserRole.director)
                                  OutlinedButton(
                                    onPressed: () {
                                      final nextRole = profile.role == UserRole.student
                                          ? UserRole.teacher
                                          : UserRole.student;
                                      provider.updateUserRole(
                                        userId: profile.id,
                                        newRole: nextRole,
                                      );
                                    },
                                    child: Text(
                                      profile.role == UserRole.student
                                          ? 'Promouvoir Enseignant'
                                          : 'Passer Étudiant',
                                    ),
                                  ),
                              ],
                            ),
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
// TAB 5 : Statistiques & Alertes de seuil
// -----------------------------------------------------------------------------
class _StatisticsAndAlertsTab extends StatelessWidget {
  const _StatisticsAndAlertsTab();

  void _showEditThresholdDialog(BuildContext context, int currentThreshold) {
    final controller = TextEditingController(text: currentThreshold.toString());
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifier le seuil d\'alerte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Définissez le nombre d\'absences non justifiées à partir duquel un étudiant passe en alerte critique :',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Seuil d\'absences',
                suffixText: 'absences',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = int.tryParse(controller.text.trim());
              if (val != null && val > 0) {
                Navigator.pop(ctx);
                final success = await context
                    .read<DirectorProvider>()
                    .setAbsenceThreshold(val);
                if (context.mounted && success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Nouveau seuil d\'alerte fixé à $val absences.'),
                    ),
                  );
                }
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DirectorProvider>();
    final threshold = provider.absenceThreshold;
    final alerts = provider.thresholdAlerts;
    final selectedClassFilter = provider.selectedClassFilter;
    final selectedPeriod = provider.selectedPeriod;

    // Filter alerts by class if specified
    final filteredAlerts = selectedClassFilter == null || selectedClassFilter.isEmpty
        ? alerts
        : alerts.where((a) {
            final cls = provider.classes
                .where((c) => c.id == selectedClassFilter)
                .firstOrNull;
            return cls != null && a.className == cls.name;
          }).toList();

    final filteredStats = provider.filteredGlobalStats;

    final aiPredictions = MiniAiService.predictStudentRisks(
      globalStats: filteredStats,
      thresholdAlerts: filteredAlerts,
      absenceThreshold: threshold,
    );

    final avgRate = filteredStats.isEmpty
        ? 0.0
        : (filteredStats.fold<double>(
                0.0,
                (sum, item) =>
                    sum + ((item['absence_rate_percent'] as num?)?.toDouble() ?? 0.0),
              ) /
              filteredStats.length);

    return RefreshIndicator(
      onRefresh: () => provider.loadStatsAndAlerts(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Filter section: Period & Class
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune, size: 20, color: Colors.blue),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Filtres d\'analyse (Période & Classe)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (selectedClassFilter != null || selectedPeriod != 'all')
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            provider.setClassFilter(null);
                            provider.setPeriod('all');
                          },
                          child: const Text(
                            'Réinitialiser',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'all',
                        label: Text(
                          'Toutes dates',
                          style: TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: 'month',
                        label: Text(
                          'Ce mois-ci',
                          style: TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: 'semester',
                        label: Text(
                          'Ce semestre',
                          style: TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {selectedPeriod},
                    onSelectionChanged: (set) {
                      if (set.isNotEmpty) provider.setPeriod(set.first);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    key: ValueKey(selectedClassFilter),
                    initialValue: selectedClassFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Classe analysée',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          'Toutes les classes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...provider.classes.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) => provider.setClassFilter(val),
                  ),
                ],
              ),
            ),
          ),

          // KPI Metrics Summary
          Padding(
            padding: const EdgeInsets.only(bottom: 14.0),
            child: Row(
              children: [
                Expanded(
                  child: Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          const Text('Modules', style: TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            '${filteredStats.length}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Card(
                    color: avgRate > 20 ? Colors.red.shade50 : Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          const Text('Taux moyen', style: TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            '${avgRate.toStringAsFixed(1)} %',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: avgRate > 20 ? Colors.red : Colors.green.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Card(
                    color: filteredAlerts.isNotEmpty ? Colors.orange.shade50 : Colors.grey.shade100,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          const Text('En alerte', style: TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            '${filteredAlerts.length}',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: filteredAlerts.isNotEmpty ? Colors.deepOrange : Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Threshold configuration card
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Icon(
                    Icons.notification_important,
                    size: 36,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Seuil d\'alerte d\'absences',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color:
                                Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Alerte dès $threshold absences non justifiées',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer
                                .withAlpha(204),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _showEditThresholdDialog(context, threshold),
                    child: const Text('Modifier'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Alert header
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Étudiants en alerte critique (${filteredAlerts.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Alerts list or empty state
          if (filteredAlerts.isEmpty)
            Card(
              elevation: 0,
              color: Colors.green.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.green.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline,
                        color: Colors.green.shade700, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Aucun étudiant n\'a dépassé le seuil de $threshold absences non justifiées. La situation est conforme.',
                        style: TextStyle(
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredAlerts.map(
              (alert) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.red.shade300),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.red.shade100,
                    child: Text(
                      alert.studentName.isNotEmpty
                          ? alert.studentName[0].toUpperCase()
                          : 'E',
                      style: TextStyle(
                        color: Colors.red.shade900,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    alert.studentName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Classe : ${alert.className ?? "Non assignée"}\n${alert.studentEmail}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  isThreeLine: true,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${alert.unjustifiedAbsences} abs.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          const SizedBox(height: 24),

          // Mini-AI Predictive Risk Section
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Prédictions IA — Risque d\'élimination (${aiPredictions.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (aiPredictions.isEmpty)
            Card(
              elevation: 0,
              color: Colors.deepPurple.shade50,
              child: const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Aucune donnée d\'absence suffisante pour calculer les prédictions IA.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            )
          else
            ...aiPredictions.take(6).map((pred) {
              final Color accent = pred.level == AiRiskLevel.high
                  ? Colors.red
                  : pred.level == AiRiskLevel.moderate
                      ? Colors.orange.shade800
                      : Colors.green.shade700;
              final Color bg = pred.level == AiRiskLevel.high
                  ? Colors.red.shade50
                  : pred.level == AiRiskLevel.moderate
                      ? Colors.orange.shade50
                      : Colors.green.shade50;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: accent.withAlpha(80)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${pred.studentName} (${pred.className})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${pred.levelLabelFr} • ${pred.riskScore}%',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (pred.riskScore / 100.0).clamp(0.0, 1.0),
                        backgroundColor: Colors.grey.shade200,
                        color: accent,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        pred.summaryFr,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 24),

          // Global stats section
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: Colors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Vue globale des absences (${filteredStats.length} modules)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (filteredStats.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Aucune statistique disponible pour les critères sélectionnés.'),
              ),
            )
          else
            ...filteredStats.map((item) {
              final subjectName = (item['subject_name'] as String?) ?? 'Matière';
              final className = (item['class_name'] as String?) ?? 'Classe';
              final rate = (item['absence_rate_percent'] as num?)?.toDouble() ?? 0.0;
              final absentCount = (item['absent_count'] as num?)?.toInt() ?? 0;
              final totalSessions = (item['total_sessions'] as num?)?.toInt() ?? 0;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              subjectName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              '$rate %',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: rate > 20
                                    ? Colors.red.shade900
                                    : Colors.green.shade900,
                              ),
                            ),
                            backgroundColor: rate > 20
                                ? Colors.red.shade100
                                : Colors.green.shade100,
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Classe : $className • $absentCount absence(s) sur $totalSessions séance(s)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (rate / 100.0).clamp(0.0, 1.0),
                        backgroundColor: Colors.grey.shade200,
                        color: rate > 20 ? Colors.red : Colors.blue,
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
// TAB 4 : Arbitrage des réclamations contestées
// -----------------------------------------------------------------------------
class _ArbitrationTab extends StatelessWidget {
  const _ArbitrationTab();

  void _showArbitrationDialog({
    required BuildContext context,
    required JustificationEntity item,
    required bool accept,
    required JustificationProvider justifProvider,
  }) {
    final commentCtrl = TextEditingController();
    final actionLabel =
        accept ? 'Accepter (Justifier l\'absence)' : 'Rejeter définitivement';

    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(actionLabel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              accept
                  ? "Vous allez accepter la réclamation pour ${item.studentName ?? 'cet étudiant'}. L'absence sera marquée comme justifiée."
                  : "Vous confirmez le rejet définitif de la réclamation pour ${item.studentName ?? 'cet étudiant'}.",
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: commentCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Commentaire de la direction (optionnel)',
                hintText: 'Ex: Dérogation accordée après vérification...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accept ? Colors.green.shade700 : Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final comment = commentCtrl.text.trim();
              Navigator.of(dlgCtx).pop();
              final ok = await justifProvider.directorReviewJustification(
                justificationId: item.id,
                accept: accept,
                studentId: item.studentId,
                directorComment: comment.isNotEmpty ? comment : null,
                sessionInfo: item.subjectName,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (accept
                              ? 'Réclamation acceptée par la direction.'
                              : 'Réclamation rejetée.')
                          : (justifProvider.errorMessage ??
                              'Erreur lors de l\'arbitrage.'),
                    ),
                  ),
                );
              }
            },
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final justifProvider = Provider.of<JustificationProvider?>(context);
    final list = justifProvider?.directorEscalatedJustifications ?? [];

    return RefreshIndicator(
      onRefresh: () async {
        await justifProvider?.loadDirectorEscalatedJustifications();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Icon(Icons.gavel, color: Colors.deepOrange),
              const SizedBox(width: 8),
              Text(
                'Réclamations en arbitrage (${list.length})',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Décisions en dernier ressort sur les absences contestées par les étudiants suite à un refus enseignant.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          if (justifProvider?.isLoading ?? false)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: CircularProgressIndicator(),
              ),
            )
          else if (list.isEmpty)
            Card(
              elevation: 0,
              color: Colors.grey.shade100,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: const Padding(
                padding: EdgeInsets.all(32.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline,
                        size: 56, color: Colors.green),
                    SizedBox(height: 12),
                    Text(
                      'Aucun litige en attente',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Toutes les contestations d\'absences ont été arbitrées.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            )
          else
            ...list.map((item) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.deepOrange.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.studentName ?? 'Étudiant',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                if (item.subjectName != null)
                                  Text(
                                    'Matière : ${item.subjectName}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          Chip(
                            label: const Text(
                              'Escaladé',
                              style: TextStyle(
                                color: Colors.deepOrange,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            backgroundColor: Colors.orange.shade50,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Motif de l\'étudiant :',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(item.reason,
                                style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      if (item.teacherComment != null &&
                          item.teacherComment!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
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
                                  fontSize: 13,
                                  color: Colors.red.shade900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (item.filePath != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.attach_file,
                                size: 16, color: Colors.blue),
                            const SizedBox(width: 4),
                            Text(
                              'Pièce justificative fournie',
                              style: TextStyle(
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Rejeter'),
                            onPressed: () => _showArbitrationDialog(
                              context: context,
                              item: item,
                              accept: false,
                              justifProvider: justifProvider!,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Accepter (Justifier)'),
                            onPressed: () => _showArbitrationDialog(
                              context: context,
                              item: item,
                              accept: true,
                              justifProvider: justifProvider!,
                            ),
                          ),
                        ],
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

