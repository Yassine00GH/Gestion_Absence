import 'package:flutter/material.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:provider/provider.dart';

/// Screen allowing the Director to inspect immutable audit trail logs.
class DirectorAuditScreen extends StatefulWidget {
  const DirectorAuditScreen({super.key});

  @override
  State<DirectorAuditScreen> createState() => _DirectorAuditScreenState();
}

class _DirectorAuditScreenState extends State<DirectorAuditScreen> {
  String? _selectedTable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DirectorProvider>().loadAuditLogs();
    });
  }

  void _onFilterChanged(String? tableName) {
    setState(() {
      _selectedTable = tableName;
    });
    context.read<DirectorProvider>().loadAuditLogs(tableFilter: tableName);
  }

  @override
  Widget build(BuildContext context) {
    final directorProvider = context.watch<DirectorProvider>();
    final logs = directorProvider.auditLogs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Journal d\'audit (Traçabilité)'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh),
            onPressed: () => context
                .read<DirectorProvider>()
                .loadAuditLogs(tableFilter: _selectedTable),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Tous les flux'),
                  selected: _selectedTable == null,
                  onSelected: (_) => _onFilterChanged(null),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Présences & Appels'),
                  selected: _selectedTable == 'attendances',
                  onSelected: (sel) =>
                      _onFilterChanged(sel ? 'attendances' : null),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Justificatifs & Litiges'),
                  selected: _selectedTable == 'justifications',
                  onSelected: (sel) =>
                      _onFilterChanged(sel ? 'justifications' : null),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Absences enseignants'),
                  selected: _selectedTable == 'teacher_absences',
                  onSelected: (sel) =>
                      _onFilterChanged(sel ? 'teacher_absences' : null),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Log List
          Expanded(
            child: logs.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.history_toggle_off,
                              size: 56, color: Colors.grey),
                          SizedBox(height: 12),
                          Text(
                            'Aucune trace d\'audit enregistrée.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Les actions sur les présences et les réclamations apparaîtront ici automatiquement.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: logs.length,
                    itemBuilder: (ctx, index) {
                      final item = logs[index];
                      Color actionColor = Colors.blue;
                      if (item.action == 'INSERT') actionColor = Colors.green;
                      if (item.action == 'DELETE') actionColor = Colors.red;

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            backgroundColor: actionColor.withAlpha(30),
                            child: Icon(
                              item.action == 'INSERT'
                                  ? Icons.add_circle_outline
                                  : item.action == 'DELETE'
                                      ? Icons.delete_outline
                                      : Icons.edit_note,
                              color: actionColor,
                            ),
                          ),
                          title: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: actionColor.withAlpha(30),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item.actionLabelFr,
                                  style: TextStyle(
                                    color: actionColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.tableLabelFr,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                item.description ?? 'Action enregistrée',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.person,
                                      size: 13, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${item.actorName} (${item.actorRoleFr})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    item.formattedDate,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ID Enregistrement : ${item.recordId}',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  if (item.oldData != null) ...[
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Ancienne valeur :',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      color: Colors.red.shade50,
                                      child: Text(
                                        item.oldData.toString(),
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (item.newData != null) ...[
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Nouvelle valeur :',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      color: Colors.green.shade50,
                                      child: Text(
                                        item.newData.toString(),
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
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
}
