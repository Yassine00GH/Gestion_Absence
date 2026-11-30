  import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

enum LlmProvider { none, gemini, groq, openRouter }

class LlmChatTurn {
  final bool isUser;
  final String text;

  const LlmChatTurn({required this.isUser, required this.text});
}

class LlmChatResponse {
  final String text;
  final LlmProvider usedProvider;
  final String? errorNote;

  const LlmChatResponse({
    required this.text,
    required this.usedProvider,
    this.errorNote,
  });
}

/// Live Generative AI chat client (supports free Google Gemini, Groq, and OpenRouter keys)
/// using pure `dart:io` HttpClient with zero extra dependencies.
/// Reads API key from local device config (`ai_config.json`) or `.env` (`GEMINI_API_KEY` / `GROQ_API_KEY`).
class LlmChatService {
  static const _configFileName = 'mini_ai_config.json';

  static LlmProvider detectProvider(String? apiKey) {
    final key = apiKey?.trim() ?? '';
    if (key.isEmpty) return LlmProvider.none;
    if (key.startsWith('gsk_')) return LlmProvider.groq;
    if (key.startsWith('sk-or-')) return LlmProvider.openRouter;
    return LlmProvider.gemini;
  }

  static String providerLabel(LlmProvider provider) {
    switch (provider) {
      case LlmProvider.gemini:
        return 'Gemini IA';
      case LlmProvider.groq:
        return 'Groq IA (Llama 3.3)';
      case LlmProvider.openRouter:
        return 'OpenRouter IA';
      case LlmProvider.none:
        return 'Mode Local';
    }
  }

  static Future<File?> _getConfigFile() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}${Platform.pathSeparator}$_configFileName');
    } catch (_) {
      return null;
    }
  }

  /// Loads API key saved on device, falling back to `.env` if defined.
  static Future<String?> loadApiKey() async {
    try {
      final file = await _getConfigFile();
      if (file != null && await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final saved = (decoded['api_key'] as String?)?.trim();
        if (saved != null && saved.isNotEmpty) return saved;
      }
    } catch (_) {}

    try {
      if (dotenv.isInitialized) {
        for (final envName in const [
          'GEMINI_API_KEY',
          'GROQ_API_KEY',
          'OPENROUTER_API_KEY',
        ]) {
          final val = dotenv.env[envName]?.trim();
          if (val != null && val.isNotEmpty) return val;
        }
      }
    } catch (_) {}

    return null;
  }

  static Future<void> saveApiKey(String apiKey) async {
    final file = await _getConfigFile();
    if (file == null) return;
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.writeAsString(jsonEncode({'api_key': trimmed}));
  }

  /// Builds a concise, structured snapshot of the institution's live Supabase data
  /// so the LLM can answer ANY natural-language question accurately.
  static String buildInstitutionContext({
    required List<ClassEntity> classes,
    required List<SubjectEntity> subjects,
    required List<TeachingAssignmentEntity> assignments,
    required List<Profile> profiles,
    required List<ThresholdAlertEntity> thresholdAlerts,
    required List<Map<String, dynamic>> globalStats,
    required int absenceThreshold,
    required List<JustificationEntity> escalatedJustifications,
    required List<TeacherAbsenceEntity> teacherAbsences,
  }) {
    final predictions = MiniAiService.predictStudentRisks(
      globalStats: globalStats,
      thresholdAlerts: thresholdAlerts,
      absenceThreshold: absenceThreshold,
    );

    final students = profiles.where((p) => p.role == UserRole.student).toList();
    final teachers = profiles.where((p) => p.role == UserRole.teacher).toList();
    final pendingAccounts = profiles.where((p) => !p.isActive).toList();
    final classMap = {for (final c in classes) c.id: c.name};

    final buf = StringBuffer()
      ..writeln(
        'Tu es un assistant IA intelligent intégré dans une application mobile universitaire de gestion des présences et absences (Espace Directeur).',
      )
      ..writeln('Règles :')
      ..writeln(
        '- Réponds toujours dans la langue de l\'utilisateur (français par défaut, clair, naturel et concis).',
      )
      ..writeln(
        '- Base-toi STRICTEMENT sur les données en temps réel ci-dessous ; ne invente jamais de noms ou chiffres absents.',
      )
      ..writeln(
        '- Tu peux analyser, conseiller, comparer, résumer ou rédiger des emails/avertissements professionnels.',
      )
      ..writeln('')
      ..writeln('=== DONNÉES EN TEMPS RÉEL ===')
      ..writeln('Seuil critique d\'absences non justifiées : $absenceThreshold')
      ..writeln(
        'Classes (${classes.length}) : ${classes.map((c) => c.name).join(', ')}',
      )
      ..writeln(
        'Matières (${subjects.length}) : ${subjects.map((s) => s.code != null ? '${s.name} (${s.code})' : s.name).join(', ')}',
      )
      ..writeln(
        'Comptes en attente d\'activation (${pendingAccounts.length}) : ${pendingAccounts.isEmpty ? 'Aucun' : pendingAccounts.map((p) => '${p.fullName} [${p.role.labelFr}, ${p.email}]').join(' ; ')}',
      )
      ..writeln(
        'Enseignants (${teachers.length}) : ${teachers.map((t) => '${t.fullName} (${t.isActive ? 'actif' : 'inactif'})').join(', ')}',
      )
      ..writeln(
        'Étudiants (${students.length}) : ${students.take(30).map((s) => '${s.fullName} [classe: ${classMap[s.classId] ?? 'Non affecté'}, ${s.isActive ? 'actif' : 'inactif'}]').join(' ; ')}',
      );

    if (assignments.isNotEmpty) {
      buf.writeln(
        'Affectations (${assignments.length}) : ${assignments.take(25).map((a) => '${a.teacherName} -> ${a.subjectName} (${a.className})').join(' ; ')}',
      );
    }

    if (predictions.isNotEmpty) {
      buf.writeln('Prédictions IA risque d\'élimination :');
      for (final p in predictions.take(15)) {
        buf.writeln(
          '- ${p.studentName} (${p.className}) : score ${p.riskScore}% (${p.levelLabelFr}), ${p.unjustifiedAbsences} abs. non justifiées / seuil $absenceThreshold, taux moyen ${p.averageAbsenceRate}%${p.worstSubject != null ? ', pire matière: ${p.worstSubject}' : ''}',
        );
      }
    } else {
      buf.writeln(
        'Prédictions IA : aucune absence enregistrée pour le moment.',
      );
    }

    if (globalStats.isNotEmpty) {
      buf.writeln('Statistiques par étudiant/matière (extraits) :');
      for (final row in globalStats.take(20)) {
        buf.writeln(
          '- ${row['student_name']} | ${row['class_name']} | ${row['subject_name']} : ${row['absent_count']} abs / ${row['total_sessions']} séances (${row['absence_rate_percent']}%)',
        );
      }
    }

    if (escalatedJustifications.isNotEmpty) {
      buf.writeln(
        'Réclamations escaladées en arbitrage (${escalatedJustifications.length}) :',
      );
      for (final j in escalatedJustifications.take(10)) {
        buf.writeln(
          '- ${j.studentName ?? 'Étudiant'} (${j.subjectName ?? 'Séance'}) : motif "${j.reason}" | refus prof: "${j.teacherComment ?? '-'}"',
        );
      }
    }

    if (teacherAbsences.isNotEmpty) {
      buf.writeln('Absences enseignants (délai 24h & retenue salaire) :');
      for (final ta in teacherAbsences.take(15)) {
        buf.writeln(
          '- ${ta.teacherName ?? 'Enseignant'} : statut=${ta.statusLabelFr}, retenue=${ta.penaltyAmount.toStringAsFixed(0)} DT (appliquée: ${ta.isPenalized}), motif="${ta.justificationReason ?? 'aucun'}"',
        );
      }
    } else {
      buf.writeln('Absences enseignants : aucune enregistrée.');
    }

    return buf.toString();
  }

  /// Sends the user's message + conversation history + live context to the configured LLM.
  static Future<LlmChatResponse> sendMessage({
    required String apiKey,
    required String systemContext,
    required List<LlmChatTurn> history,
    required String userMessage,
  }) async {
    final provider = detectProvider(apiKey);
    if (provider == LlmProvider.none) {
      return const LlmChatResponse(
        text: '',
        usedProvider: LlmProvider.none,
        errorNote: 'Aucune clé API configurée.',
      );
    }

    try {
      if (provider == LlmProvider.gemini) {
        final text = await _callGemini(
          apiKey: apiKey.trim(),
          systemContext: systemContext,
          history: history,
          userMessage: userMessage,
        );
        return LlmChatResponse(text: text, usedProvider: LlmProvider.gemini);
      } else {
        final endpoint = provider == LlmProvider.groq
            ? 'https://api.groq.com/openai/v1/chat/completions'
            : 'https://openrouter.ai/api/v1/chat/completions';
        final model = provider == LlmProvider.groq
            ? 'llama-3.3-70b-versatile'
            : 'google/gemini-2.0-flash-001';
        final text = await _callOpenAiCompatible(
          endpoint: endpoint,
          apiKey: apiKey.trim(),
          model: model,
          systemContext: systemContext,
          history: history,
          userMessage: userMessage,
        );
        return LlmChatResponse(text: text, usedProvider: provider);
      }
    } catch (e) {
      return LlmChatResponse(
        text: '',
        usedProvider: LlmProvider.none,
        errorNote: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  static Future<String> _callGemini({
    required String apiKey,
    required String systemContext,
    required List<LlmChatTurn> history,
    required String userMessage,
  }) async {
    const models = [
      'gemini-3.1-flash-lite-preview',
      'gemini-flash-lite-latest',
      'gemini-3-flash-preview',
      'gemini-3.8-flash',
      'gemini-flash-latest',
    ];
    Exception? lastError;

    for (final model in models) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );
      final contents = <Map<String, dynamic>>[];
      for (final turn in history.reversed.take(10).toList().reversed) {
        contents.add({
          'role': turn.isUser ? 'user' : 'model',
          'parts': [
            {'text': turn.text},
          ],
        });
      }
      contents.add({
        'role': 'user',
        'parts': [
          {'text': userMessage},
        ],
      });

      final body = jsonEncode({
        'system_instruction': {
          'parts': [
            {'text': systemContext},
          ],
        },
        'contents': contents,
        'generationConfig': {'temperature': 0.4, 'maxOutputTokens': 700},
      });

      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 12);
      try {
        final request = await client.postUrl(uri);
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=utf-8',
        );
        request.headers.set('x-goog-api-key', apiKey);
        request.add(utf8.encode(body));
        final response = await request.close().timeout(
          const Duration(seconds: 20),
        );
        final responseBody = await response.transform(utf8.decoder).join();

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content =
                (candidates.first as Map<String, dynamic>)['content']
                    as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              for (final part in parts) {
                final map = part as Map<String, dynamic>;
                final text = map['text'] as String?;
                final isThought = map['thought'] == true;
                if (!isThought && text != null && text.trim().isNotEmpty) {
                  return text.trim();
                }
              }
            }
          }
          throw Exception('Réponse vide de Gemini.');
        }

        // Try fallback model on 404/429/503
        String errMsg = 'HTTP ${response.statusCode}';
        try {
          final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
          final err = decoded['error'] as Map<String, dynamic>?;
          if (err?['message'] != null) errMsg = err!['message'] as String;
        } catch (_) {}
        lastError = Exception(errMsg);
        if (response.statusCode == 400 || response.statusCode == 403) {
          break; // Invalid API key
        }
      } on Exception catch (e) {
        lastError = e;
      } finally {
        client.close(force: true);
      }
    }

    throw lastError ?? Exception('Erreur de communication avec Gemini.');
  }

  static Future<String> _callOpenAiCompatible({
    required String endpoint,
    required String apiKey,
    required String model,
    required String systemContext,
    required List<LlmChatTurn> history,
    required String userMessage,
  }) async {
    final uri = Uri.parse(endpoint);
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemContext},
      for (final turn in history.reversed.take(10).toList().reversed)
        {'role': turn.isUser ? 'user' : 'assistant', 'content': turn.text},
      {'role': 'user', 'content': userMessage},
    ];

    final body = jsonEncode({
      'model': model,
      'messages': messages,
      'temperature': 0.4,
      'max_tokens': 700,
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(uri);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      request.add(utf8.encode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 25),
      );
      final responseBody = await response.transform(utf8.decoder).join();

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
        final choices = decoded['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final msg =
              (choices.first as Map<String, dynamic>)['message']
                  as Map<String, dynamic>?;
          final content = msg?['content'] as String?;
          if (content != null && content.trim().isNotEmpty) {
            return content.trim();
          }
        }
        throw Exception('Réponse vide du modèle IA.');
      }

      String errMsg = 'HTTP ${response.statusCode}';
      try {
        final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
        final err = decoded['error'] as Map<String, dynamic>?;
        if (err?['message'] != null) errMsg = err!['message'] as String;
      } catch (_) {}
      throw Exception(errMsg);
    } finally {
      client.close(force: true);
    }
  }
}
