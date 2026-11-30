import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:provider/provider.dart';

/// Director screen for managing teacher absences, reviewing justifications
/// submitted within the 24-hour deadline, and enforcing salary financial penalties.
class DirectorTeacherAbsencesScreen extends StatefulWidget {
  const DirectorTeacherAbsencesScreen({super.key});

  @override
  State<DirectorTeacherAbsencesScreen> createState() =>
      _DirectorTeacherAbsencesScreenState();
}

class _DirectorTeacherAbsencesScreenState
    extends State<DirectorTeacherAbsencesScreen> {
  String _filter = 'all'; // 'all', 'unjustified', 'pending', 'penalized', 'accepted'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<TeacherAbsenceProvider?>(context, listen: false)
            ?.loadAllTeacherAbsences();
      }
    });
  }

  void _showRecordAbsenceDialog(BuildContext context) {
    final directorProvider = context.read<DirectorProvider>();
    final absenceProvider = context.read<TeacherAbsenceProvider>();
    final teachers = directorProvider.profiles
        .where((p) => p.role == UserRole.teacher)
        .toList();

    if (teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucun enseignant enregistré dans la base.'),
        ),
      );
      return;
    }

    String selectedTeacherId = teachers.first.id;
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();
    final penaltyCtrl = TextEditingController(text: '50');
    final noteCtrl = TextEditingController();
    final dateFormat = DateFormat('dd/MM/yyyy');

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Signaler une absence enseignant'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Text(
                    'L\'enseignant disposera de 24 heures pour justifier son absence, faute de quoi la retenue financière sur salaire sera appliquée.',
                    style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedTeacherId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Enseignant'),
                  items: teachers
                      .map(
                        (t) => DropdownMenuItem<String>(
                          value: t.id,
                          child: Text(
                            '${t.fullName} (${t.email})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedTeacherId = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Date', style: TextStyle(fontSize: 13)),
                        subtitle: Text(dateFormat.format(selectedDate)),
                        trailing: const Icon(Icons.calendar_today, size: 18),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate:
                                DateTime.now().subtract(const Duration(days: 30)),
                            lastDate: DateTime.now().add(const Duration(days: 7)),
                          );
                          if (picked != null) {
                            setDialogState(() => selectedDate = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Heure', style: TextStyle(fontSize: 13)),
                        subtitle: Text(selectedTime.format(context)),
                        trailing: const Icon(Icons.access_time, size: 18),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setDialogState(() => selectedTime = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: penaltyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Montant sanction financière (DT)',
                    suffixText: 'DT',
                    helperText: 'Retenue sur salaire si non justifiée sous 24h',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Remarque / Séance manquée (optionnel)',
                    hintText: 'Ex: Cours Flutter 08h30 non assuré',
                  ),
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
                final amount =
                    double.tryParse(penaltyCtrl.text.trim().replaceAll(',', '.')) ??
                        50.0;
                final fullDate = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  selectedTime.hour,
                  selectedTime.minute,
                );
                Navigator.of(ctx).pop();
                final ok = await absenceProvider.recordTeacherAbsence(
                  teacherId: selectedTeacherId,
                  absenceDate: fullDate,
                  penaltyAmount: amount < 0 ? 0 : amount,
                  directorComment: noteCtrl.text.trim(),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Absence enseignant enregistrée (délai 24h lancé).'
                            : (absenceProvider.errorMessage ??
                                'Erreur lors de l\'enregistrement.'),
                      ),
                      backgroundColor:
                          ok ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  );
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  void _showReviewDialog(
    BuildContext context, {
    required TeacherAbsenceEntity item,
    required bool accept,
  }) {
    final commentCtrl = TextEditingController();
    final penaltyCtrl =
        TextEditingController(text: item.penaltyAmount.toStringAsFixed(0));
    final absenceProvider = context.read<TeacherAbsenceProvider>();

    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          accept
              ? 'Accepter le justificatif'
              : 'Refuser & appliquer la sanction',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              accept
                  ? 'Le justificatif de ${item.teacherName ?? 'cet enseignant'} sera validé sans aucune retenue sur salaire.'
                  : 'Le refus entraînera une sanction financière sur le salaire de ${item.teacherName ?? 'cet enseignant'}.',
              style: const TextStyle(fontSize: 13),
            ),
            if (!accept) ...[
              const SizedBox(height: 12),
              TextField(
                controller: penaltyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Montant retenue sur salaire (DT)',
                  suffixText: 'DT',
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: commentCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Commentaire direction (optionnel)',
                hintText: 'Ex: Certificat conforme / Document insuffisant...',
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
              final amount =
                  double.tryParse(penaltyCtrl.text.trim().replaceAll(',', '.')) ??
                      item.penaltyAmount;
              Navigator.of(dlgCtx).pop();
              final ok = await absenceProvider.reviewTeacherJustification(
                absenceId: item.id,
                accept: accept,
                teacherId: item.teacherId,
                penaltyAmount: accept ? 0 : amount,
                directorComment: commentCtrl.text.trim(),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (accept
                              ? 'Justificatif accepté (aucune sanction).'
                              : 'Justificatif refusé — retenue sur salaire appliquée.')
                          : (absenceProvider.errorMessage ?? 'Erreur.'),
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
    final provider = Provider.of<TeacherAbsenceProvider?>(context);
    final all = provider?.allAbsences ?? [];
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    final filtered = all.where((item) {
      switch (_filter) {
        case 'unjustified':
          return item.canTeacherJustify;
        case 'pending':
          return item.isPending;
        case 'penalized':
          return item.isPenalized;
        case 'accepted':
          return item.isAccepted;
        default:
          return true;
      }
    }).toList();

    final penalizedCount = all.where((a) => a.isPenalized).length;
    final pendingCount = all.where((a) => a.isPending).length;
    final totalDeduction = provider?.totalAppliedPenalties ?? 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Absences Enseignants'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () => provider?.loadAllTeacherAbsences(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showRecordAbsenceDialog(context),
        icon: const Icon(Icons.person_off),
        label: const Text('Signaler absence'),
      ),
      body: Column(
        children: [
          // Summary KPI bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Card(
                    color: Colors.amber.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          const Text('En attente', style: TextStyle(fontSize: 11)),
                          const SizedBox(height: 2),
                          Text(
                            '$pendingCount',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          const Text('Sanctions', style: TextStyle(fontSize: 11)),
                          const SizedBox(height: 2),
                          Text(
                            '$penalizedCount',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Card(
                    color: Colors.deepOrange.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          const Text('Retenues', style: TextStyle(fontSize: 11)),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${totalDeduction.toStringAsFixed(0)} DT',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepOrange.shade800,
                              ),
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

          // Filter Chips (scrollable horizontally -> zero overflow)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                FilterChip(
                  label: Text('Toutes (${all.length})'),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('À justifier (24h)'),
                  selected: _filter == 'unjustified',
                  onSelected: (_) => setState(() => _filter = 'unjustified'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('En attente'),
                  selected: _filter == 'pending',
                  onSelected: (_) => setState(() => _filter = 'pending'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Sanctionnées'),
                  selected: _filter == 'penalized',
                  onSelected: (_) => setState(() => _filter = 'penalized'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Justifiées'),
                  selected: _filter == 'accepted',
                  onSelected: (_) => setState(() => _filter = 'accepted'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: (provider?.isLoading ?? false) && all.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_outline,
                                  size: 56, color: Colors.green),
                              SizedBox(height: 12),
                              Text(
                                'Aucune absence enseignant dans cette catégorie.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            await provider?.loadAllTeacherAbsences(),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 84),
                          itemCount: filtered.length,
                          itemBuilder: (ctx, index) {
                            final item = filtered[index];
                            return _buildAbsenceCard(context, item, dateFormat);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildAbsenceCard(
    BuildContext context,
    TeacherAbsenceEntity item,
    DateFormat dateFormat,
  ) {
    final provider = context.read<TeacherAbsenceProvider>();

    Color statusBg = Colors.orange.shade100;
    Color statusFg = Colors.orange.shade900;
    if (item.isAccepted) {
      statusBg = Colors.green.shade100;
      statusFg = Colors.green.shade900;
    } else if (item.isPending) {
      statusBg = Colors.blue.shade100;
      statusFg = Colors.blue.shade900;
    } else if (item.isPenalized) {
      statusBg = Colors.red.shade100;
      statusFg = Colors.red.shade900;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: item.isPenalized ? Colors.red.shade300 : Colors.grey.shade200,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.teacherName ?? 'Enseignant',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if (item.teacherEmail != null)
                        Text(
                          item.teacherEmail!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(
                    item.statusLabelFr,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: statusFg,
                    ),
                  ),
                  backgroundColor: statusBg,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Date absence : ${dateFormat.format(item.absenceDate)}',
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              'Date limite (24h) : ${dateFormat.format(item.deadlineAt)}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: item.isPenalized
                    ? Colors.red.shade50
                    : item.isAccepted
                        ? Colors.green.shade50
                        : Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: item.isPenalized
                      ? Colors.red.shade200
                      : item.isAccepted
                          ? Colors.green.shade200
                          : Colors.amber.shade300,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    item.isPenalized
                        ? Icons.money_off
                        : item.isAccepted
                            ? Icons.check_circle
                            : Icons.timer_outlined,
                    size: 18,
                    color: item.isPenalized
                        ? Colors.red.shade700
                        : item.isAccepted
                            ? Colors.green.shade700
                            : Colors.amber.shade900,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.remainingTimeLabelFr,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: item.isPenalized
                            ? Colors.red.shade900
                            : item.isAccepted
                                ? Colors.green.shade900
                                : Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (item.justificationReason != null &&
                item.justificationReason!.isNotEmpty) ...[
              const SizedBox(height: 10),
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
                      'Justificatif de l\'enseignant :',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(item.justificationReason!,
                        style: const TextStyle(fontSize: 13)),
                    if (item.justificationFilePath != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.attach_file,
                              size: 14, color: Colors.blue),
                          const SizedBox(width: 4),
                          Text(
                            'Pièce justificative fournie',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (item.directorComment != null &&
                item.directorComment!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Note direction : ${item.directorComment}',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (item.isPending) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Refuser (Sanction)'),
                    onPressed: () =>
                        _showReviewDialog(context, item: item, accept: false),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Accepter'),
                    onPressed: () =>
                        _showReviewDialog(context, item: item, accept: true),
                  ),
                ],
                if (item.isUnjustified && !item.penaltyApplied)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.money_off, size: 16),
                    label: Text(
                      'Appliquer sanction (${item.penaltyAmount.toStringAsFixed(0)} DT)',
                    ),
                    onPressed: () async {
                      await provider.applyFinancialPenalty(
                        absenceId: item.id,
                        teacherId: item.teacherId,
                        penaltyAmount: item.penaltyAmount,
                      );
                    },
                  ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline, color: Colors.grey),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => provider.deleteTeacherAbsence(item.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
