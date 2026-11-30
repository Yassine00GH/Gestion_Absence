import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:projet_absence/presentation/widgets/attachment_preview_button.dart';
import 'package:provider/provider.dart';

/// Teacher screen displaying recorded teacher absences, the 24-hour justification
/// window, justification upload dialog, and any financial salary penalties.
class TeacherAbsencesScreen extends StatefulWidget {
  const TeacherAbsencesScreen({super.key});

  @override
  State<TeacherAbsencesScreen> createState() => _TeacherAbsencesScreenState();
}

class _TeacherAbsencesScreenState extends State<TeacherAbsencesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<TeacherAbsenceProvider?>(context, listen: false)
            ?.loadMyTeacherAbsences();
      }
    });
  }

  void _showJustifyDialog(BuildContext context, TeacherAbsenceEntity item) {
    final reasonCtrl = TextEditingController();
    String? selectedFileName;
    List<int>? selectedFileBytes;
    final provider = context.read<TeacherAbsenceProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Justifier mon absence'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Text(
                    item.remainingTimeLabelFr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Motif de l\'absence',
                    hintText: 'Ex: Certificat médical, mission officielle...',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Pièce justificative (PDF / Image) :',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                if (selectedFileName != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description,
                            color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selectedFileName!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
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
                            final files = await FilePicker.pickFiles(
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
                      TextButton.icon(
                        icon: const Icon(Icons.note_add_outlined, size: 16),
                        label: const Text(
                          'Ou joindre un exemple de justificatif PDF',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          setDialogState(() {
                            selectedFileName = 'justificatif_enseignant.pdf';
                            selectedFileBytes = buildValidSamplePdfBytes(
                              title: 'Justificatif d absence Enseignant',
                            );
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
                final reason = reasonCtrl.text.trim();
                if (reason.isEmpty) return;
                Navigator.of(ctx).pop();
                final ok = await provider.submitTeacherJustification(
                  absenceId: item.id,
                  reason: reason,
                  fileBytes: selectedFileBytes,
                  fileName: selectedFileName,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Justificatif envoyé à la direction !'
                            : (provider.errorMessage ??
                                'Impossible d\'envoyer le justificatif.'),
                      ),
                      backgroundColor:
                          ok ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  );
                }
              },
              child: const Text('Envoyer'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TeacherAbsenceProvider?>(context);
    final list = provider?.myAbsences ?? [];
    final totalPenalties = provider?.myTotalPenalties ?? 0.0;
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes absences (Délai 24h)'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () => provider?.loadMyTeacherAbsences(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Policy Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: totalPenalties > 0
                  ? Colors.red.shade50
                  : Colors.amber.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: totalPenalties > 0
                    ? Colors.red.shade300
                    : Colors.amber.shade300,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      totalPenalties > 0
                          ? Icons.warning_amber_rounded
                          : Icons.schedule,
                      color: totalPenalties > 0
                          ? Colors.red.shade700
                          : Colors.amber.shade900,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Règle des 24 heures & Retenue sur salaire',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: totalPenalties > 0
                              ? Colors.red.shade900
                              : Colors.amber.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Toute absence enregistrée doit être justifiée dans un délai de 24h. Passé ce délai (ou en cas de refus), une sanction financière est appliquée sur votre salaire.',
                  style: TextStyle(fontSize: 12),
                ),
                if (totalPenalties > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Total des retenues financières appliquées : ${totalPenalties.toStringAsFixed(0)} DT',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade800,
                    ),
                  ),
                ],
              ],
            ),
          ),

          Expanded(
            child: (provider?.isLoading ?? false) && list.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_outlined,
                                  size: 60, color: Colors.green),
                              SizedBox(height: 12),
                              Text(
                                'Aucune absence enregistrée',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Votre dossier d\'assiduité enseignant est parfaitement à jour.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            await provider?.loadMyTeacherAbsences(),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                          itemCount: list.length,
                          itemBuilder: (ctx, index) {
                            final item = list[index];
                            Color chipBg = Colors.orange.shade100;
                            Color chipFg = Colors.orange.shade900;
                            if (item.isAccepted) {
                              chipBg = Colors.green.shade100;
                              chipFg = Colors.green.shade900;
                            } else if (item.isPending) {
                              chipBg = Colors.blue.shade100;
                              chipFg = Colors.blue.shade900;
                            } else if (item.isPenalized) {
                              chipBg = Colors.red.shade100;
                              chipFg = Colors.red.shade900;
                            }

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: item.isPenalized
                                      ? Colors.red.shade300
                                      : Colors.grey.shade200,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Absence du ${dateFormat.format(item.absenceDate)}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        Chip(
                                          label: Text(
                                            item.statusLabelFr,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: chipFg,
                                            ),
                                          ),
                                          backgroundColor: chipBg,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Limite 24h : ${dateFormat.format(item.deadlineAt)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: item.isPenalized
                                            ? Colors.red.shade50
                                            : item.isAccepted
                                                ? Colors.green.shade50
                                                : Colors.amber.shade50,
                                        borderRadius: BorderRadius.circular(8),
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
                                      const SizedBox(height: 8),
                                      Text(
                                        'Mon justificatif : ${item.justificationReason}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ],
                                    if (item.justificationFileUrl != null ||
                                        item.justificationFilePath != null) ...[
                                      const SizedBox(height: 8),
                                      AttachmentPreviewButton(
                                        fileUrl: item.justificationFileUrl,
                                        filePath: item.justificationFilePath,
                                        label: 'Voir ma pièce jointe',
                                      ),
                                    ],
                                    if (item.directorComment != null &&
                                        item.directorComment!.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Direction : ${item.directorComment}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontStyle: FontStyle.italic,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                    ],
                                    if (item.canTeacherJustify) ...[
                                      const SizedBox(height: 12),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.orange.shade700,
                                          foregroundColor: Colors.white,
                                        ),
                                        icon: const Icon(Icons.upload_file),
                                        label: const Text(
                                            'Justifier mon absence (sous 24h)'),
                                        onPressed: () =>
                                            _showJustifyDialog(context, item),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
