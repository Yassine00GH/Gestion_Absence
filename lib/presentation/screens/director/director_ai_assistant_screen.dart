import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:projet_absence/core/services/llm_chat_service.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:provider/provider.dart';

class _ChatMessage {
  final bool isUser;
  final String text;
  final String? badgeLabel;
  final String? copyableDraft;
  final DateTime timestamp;

  _ChatMessage({
    required this.isUser,
    required this.text,
    this.badgeLabel,
    this.copyableDraft,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Interactive Mini-AI Assistant chat screen for the Director.
/// - Connects to real live LLM (Google Gemini or Groq free API) with full live DB context & memory.
/// - Falls back seamlessly to dynamic local Mini-AI when offline or before an API key is added.
class DirectorAiAssistantScreen extends StatefulWidget {
  const DirectorAiAssistantScreen({super.key});

  @override
  State<DirectorAiAssistantScreen> createState() =>
      _DirectorAiAssistantScreenState();
}

class _DirectorAiAssistantScreenState extends State<DirectorAiAssistantScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];

  String? _apiKey;
  LlmProvider _provider = LlmProvider.none;
  bool _isThinking = false;

  static const _quickPrompts = [
    'Résumé général',
    'Qui risque l\'élimination ?',
    'Classement des classes',
    'Sanctions enseignants',
    'Comptes en attente',
    'Rédige un avertissement',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(
      _ChatMessage(
        isUser: false,
        badgeLabel: 'Assistant IA',
        text:
            'Bonjour ! Posez-moi n\'importe quelle question sur vos étudiants, enseignants, classes, absences ou sanctions.\n\nPour des réponses IA conversationnelles complètes (Gemini / Groq gratuit), appuyez sur l\'icône ⚙️ en haut à droite pour coller votre clé API.',
      ),
    );
    _loadKey();
  }

  Future<void> _loadKey() async {
    final key = await LlmChatService.loadApiKey();
    if (!mounted) return;
    setState(() {
      _apiKey = key;
      _provider = LlmChatService.detectProvider(key);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showApiKeyDialog() {
    final ctrl = TextEditingController(text: _apiKey ?? '');
    bool obscure = true;

    showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.deepPurple),
              SizedBox(width: 8),
              Expanded(child: Text('Connecter une vraie IA')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Collez une clé API gratuite pour activer les réponses IA 100% libres et interactives sur vos données Supabase :',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '• Google Gemini (gratuit) : aistudio.google.com/apikey\n'
                    '• Groq Llama 3.3 (gratuit) : console.groq.com/keys\n'
                    '(ou ajoutez GEMINI_API_KEY=... dans .env)',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Clé API (AIza... ou gsk_...)',
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setDlgState(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (_apiKey != null && _apiKey!.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () async {
                  await LlmChatService.saveApiKey('');
                  if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                  await _loadKey();
                },
                child: const Text('Déconnecter'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final key = ctrl.text.trim();
                await LlmChatService.saveApiKey(key);
                if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                await _loadKey();
                if (mounted) {
                  final detected = LlmChatService.detectProvider(key);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        detected != LlmProvider.none
                            ? '${LlmChatService.providerLabel(detected)} activé ! Posez votre question.'
                            : 'Mode local activé.',
                      ),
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

  Future<void> _sendPrompt(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isThinking) return;

    final directorProvider = context.read<DirectorProvider>();
    final justifProvider =
        Provider.of<JustificationProvider?>(context, listen: false);
    final teacherAbsProvider =
        Provider.of<TeacherAbsenceProvider?>(context, listen: false);

    // Build history before adding the new message
    final history = _messages
        .skip(1) // skip welcome banner
        .map((m) => LlmChatTurn(isUser: m.isUser, text: m.text))
        .toList();

    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: text));
      _isThinking = true;
    });
    _controller.clear();
    _scrollToBottom();

    // 1. If a real LLM API key is configured, call Gemini / Groq / OpenRouter with live DB context!
    if (_apiKey != null &&
        _apiKey!.isNotEmpty &&
        _provider != LlmProvider.none) {
      final contextPrompt = LlmChatService.buildInstitutionContext(
        classes: directorProvider.classes,
        subjects: directorProvider.subjects,
        assignments: directorProvider.assignments,
        profiles: directorProvider.profiles,
        thresholdAlerts: directorProvider.thresholdAlerts,
        globalStats: directorProvider.globalStats,
        absenceThreshold: directorProvider.absenceThreshold,
        escalatedJustifications:
            justifProvider?.directorEscalatedJustifications ?? const [],
        teacherAbsences: teacherAbsProvider?.allAbsences ?? const [],
      );

      final llmReply = await LlmChatService.sendMessage(
        apiKey: _apiKey!,
        systemContext: contextPrompt,
        history: history,
        userMessage: text,
      );

      if (!mounted) return;

      if (llmReply.text.isNotEmpty && llmReply.usedProvider != LlmProvider.none) {
        setState(() {
          _messages.add(
            _ChatMessage(
              isUser: false,
              badgeLabel: LlmChatService.providerLabel(llmReply.usedProvider),
              text: llmReply.text,
            ),
          );
          _isThinking = false;
        });
        _scrollToBottom();
        return;
      }

      // Show why LLM failed and gracefully fall back to local dynamic engine
      final localFallback = MiniAiService.answerDirectorQuery(
        query: text,
        classes: directorProvider.classes,
        subjects: directorProvider.subjects,
        assignments: directorProvider.assignments,
        profiles: directorProvider.profiles,
        thresholdAlerts: directorProvider.thresholdAlerts,
        globalStats: directorProvider.globalStats,
        absenceThreshold: directorProvider.absenceThreshold,
        escalatedJustifications:
            justifProvider?.directorEscalatedJustifications ?? const [],
        teacherAbsences: teacherAbsProvider?.allAbsences ?? const [],
      );

      setState(() {
        _messages.add(
          _ChatMessage(
            isUser: false,
            badgeLabel: 'Mode Local (Secours)',
            text:
                '⚠️ API IA indisponible (${llmReply.errorNote ?? 'réseau'}). Réponse locale :\n\n${localFallback.text}',
            copyableDraft: localFallback.copyableDraft,
          ),
        );
        _isThinking = false;
      });
      _scrollToBottom();
      return;
    }

    // 2. No API key yet -> use upgraded dynamic local Mini-AI engine
    final reply = MiniAiService.answerDirectorQuery(
      query: text,
      classes: directorProvider.classes,
      subjects: directorProvider.subjects,
      assignments: directorProvider.assignments,
      profiles: directorProvider.profiles,
      thresholdAlerts: directorProvider.thresholdAlerts,
      globalStats: directorProvider.globalStats,
      absenceThreshold: directorProvider.absenceThreshold,
      escalatedJustifications:
          justifProvider?.directorEscalatedJustifications ?? const [],
      teacherAbsences: teacherAbsProvider?.allAbsences ?? const [],
    );

    if (!mounted) return;
    setState(() {
      _messages.add(
        _ChatMessage(
          isUser: false,
          badgeLabel: 'Mini-IA Locale',
          text: reply.text,
          copyableDraft: reply.copyableDraft,
        ),
      );
      _isThinking = false;
    });
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLiveLlm = _provider != LlmProvider.none;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 20),
            SizedBox(width: 8),
            Text('Assistant IA'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Configurer clé API IA (Gemini / Groq)',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _showApiKeyDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Live AI status banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: isLiveLlm ? Colors.green.shade50 : Colors.amber.shade50,
            child: Row(
              children: [
                Icon(
                  isLiveLlm ? Icons.cloud_done : Icons.offline_bolt_outlined,
                  size: 16,
                  color:
                      isLiveLlm ? Colors.green.shade800 : Colors.amber.shade900,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isLiveLlm
                        ? '${LlmChatService.providerLabel(_provider)} connecté — conversation libre active'
                        : 'Mode Local actif — connectez une clé Gemini/Groq gratuite pour discuter librement',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isLiveLlm
                          ? Colors.green.shade900
                          : Colors.amber.shade900,
                    ),
                  ),
                ),
                if (!isLiveLlm)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _showApiKeyDialog,
                    child: const Text('Connecter', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),

          // Quick suggestion chips
          Container(
            width: double.infinity,
            color: theme.colorScheme.surfaceContainerLowest,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: _quickPrompts
                    .map(
                      (prompt) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: const Icon(Icons.auto_awesome, size: 14),
                          label: Text(
                            prompt,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: _isThinking ? null : () => _sendPrompt(prompt),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // Chat list
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(14),
              itemCount: _messages.length + (_isThinking ? 1 : 0),
              itemBuilder: (ctx, index) {
                if (_isThinking && index == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'L\'IA analyse vos données...',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                return Align(
                  alignment:
                      msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.85,
                    ),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: msg.isUser
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!msg.isUser)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  msg.badgeLabel ?? 'Mini-IA',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SelectableText(
                          msg.text,
                          style: TextStyle(
                            color: msg.isUser
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                        if (msg.copyableDraft != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: SelectableText(
                              msg.copyableDraft!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Copier le message'),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: msg.copyableDraft!),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Message copié dans le presse-papiers !',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Input bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_isThinking,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _sendPrompt,
                      decoration: const InputDecoration(
                        hintText: 'Posez votre question librement...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: const Icon(Icons.send),
                    tooltip: 'Envoyer',
                    onPressed:
                        _isThinking ? null : () => _sendPrompt(_controller.text),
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
