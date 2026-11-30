import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:provider/provider.dart';

/// Screen allowing teachers to review pending absence justifications.
class TeacherJustificationsScreen extends StatefulWidget {
  const TeacherJustificationsScreen({super.key});

  @override
  State<TeacherJustificationsScreen> createState() =>
      _TeacherJustificationsScreenState();
}

class _TeacherJustificationsScreenState
    extends State<TeacherJustificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<JustificationProvider>().loadTeacherPendingJustifications();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JustificationProvider>();
    final list = provider.pendingJustifications;
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Justificatifs en attente'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<JustificationProvider>().loadTeacherPendingJustifications(),
          ),
        ],
      ),
      body: provider.isLoading && list.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : list.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.task_alt, size: 64, color: Colors.green),
                        SizedBox(height: 16),
                        Text(
                          'Aucun justificatif en attente',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Tous les justificatifs soumis ont été traités.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  itemBuilder: (ctx, index) {
                    final item = list[index];
                    final dateText = item.sessionDate != null
                        ? dateFormat.format(item.sessionDate!)
                        : null;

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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                          'Matière : ${item.subjectName}${dateText != null ? ' ($dateText)' : ''}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                const Chip(
                                  label: Text('En attente'),
                                  backgroundColor: Color(0xFFFEF3C7),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Motif :',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(item.reason),
                                ],
                              ),
                            ),
                            if (item.fileUrl != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.attach_file,
                                      size: 16, color: Colors.blue),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Pièce jointe fournie',
                                    style: TextStyle(
                                      color: Colors.blue.shade700,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                  icon: const Icon(Icons.close),
                                  label: const Text('Refuser'),
                                  onPressed: () {
                                    final commentCtrl = TextEditingController();
                                    showDialog<void>(
                                      context: context,
                                      builder: (dlgCtx) => AlertDialog(
                                        title: const Text('Refuser le justificatif'),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Indiquez le motif du refus pour ${item.studentName ?? "cet étudiant"}. Ce motif lui sera notifié.',
                                              style: const TextStyle(fontSize: 13),
                                            ),
                                            const SizedBox(height: 12),
                                            TextField(
                                              controller: commentCtrl,
                                              maxLines: 2,
                                              decoration: const InputDecoration(
                                                labelText: 'Motif du refus (optionnel)',
                                                hintText: 'Ex: Document illisible, délai dépassé...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(dlgCtx).pop(),
                                            child: const Text('Annuler'),
                                          ),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.red,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () async {
                                              final comment = commentCtrl.text.trim();
                                              Navigator.of(dlgCtx).pop();
                                              final ok = await provider.reviewJustification(
                                                justificationId: item.id,
                                                accept: false,
                                                studentId: item.studentId,
                                                sessionInfo: item.subjectName,
                                                teacherComment: comment.isNotEmpty ? comment : null,
                                              );
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      ok
                                                          ? 'Justificatif refusé. L\'étudiant a été notifié.'
                                                          : (provider.errorMessage ?? 'Erreur lors du refus.'),
                                                    ),
                                                    backgroundColor: ok ? Colors.red.shade700 : Colors.red,
                                                  ),
                                                );
                                              }
                                            },
                                            child: const Text('Confirmer le refus'),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade700,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Accepter'),
                                  onPressed: () async {
                                    final ok = await provider.reviewJustification(
                                      justificationId: item.id,
                                      accept: true,
                                      studentId: item.studentId,
                                      sessionInfo: item.subjectName,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? 'Justificatif accepté. Absence validée !'
                                                : (provider.errorMessage ?? 'Erreur lors de l\'acceptation.'),
                                          ),
                                          backgroundColor: ok ? Colors.green.shade700 : Colors.red,
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
