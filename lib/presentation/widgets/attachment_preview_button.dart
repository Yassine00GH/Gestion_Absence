import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Generates a minimal, valid 1-page PDF file containing readable text
/// so sample justification attachments always open properly in any PDF viewer.
List<int> buildValidSamplePdfBytes({
  String title = 'Justificatif d absence - Certificat Medical',
  String subtitle = 'Document de demonstration genere par Gestion des Presences',
}) {
  String esc(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

  final streamContent = 'BT\n'
      '/F1 18 Tf\n'
      '50 750 Td\n'
      '(${esc(title)}) Tj\n'
      '/F1 12 Tf\n'
      '0 -32 Td\n'
      '(${esc(subtitle)}) Tj\n'
      '0 -24 Td\n'
      '(Statut : Piece justificative jointe a la demande.) Tj\n'
      'ET\n';

  final objects = <String>[
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
    '4 0 obj\n<< /Length ${streamContent.length} >>\nstream\n$streamContent\nendstream\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
  ];

  final buf = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final obj in objects) {
    offsets.add(buf.length);
    buf.write(obj);
  }
  final xrefOffset = buf.length;
  buf.writeln('xref');
  buf.writeln('0 ${objects.length + 1}');
  buf.writeln('0000000000 65535 f ');
  for (int i = 1; i < offsets.length; i++) {
    buf.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
  }
  buf.writeln('trailer');
  buf.writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>');
  buf.writeln('startxref');
  buf.writeln('$xrefOffset');
  buf.write('%%EOF\n');
  return latin1.encode(buf.toString());
}

/// Clickable button to preview, open externally, or download/share a justification
/// attachment stored in Supabase Storage (`justifications` bucket).
class AttachmentPreviewButton extends StatefulWidget {
  final String? fileUrl;
  final String? filePath;
  final String label;

  const AttachmentPreviewButton({
    super.key,
    this.fileUrl,
    this.filePath,
    this.label = 'Voir la pièce jointe',
  });

  @override
  State<AttachmentPreviewButton> createState() =>
      _AttachmentPreviewButtonState();
}

class _AttachmentPreviewButtonState extends State<AttachmentPreviewButton> {
  bool _isOpening = false;

  String get _fileName {
    final source = widget.filePath ?? widget.fileUrl ?? 'piece_jointe';
    final clean = source.split('?').first;
    final base = clean.split('/').last;
    // Strip leading UUID_ prefix if present
    final uuidPrefix = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}_',
    );
    final stripped = base.replaceFirst(uuidPrefix, '');
    return stripped.isNotEmpty ? stripped : 'piece_jointe';
  }

  bool get _isImage {
    final lower = _fileName.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif');
  }

  bool get _isPdf => _fileName.toLowerCase().endsWith('.pdf');

  Future<String?> _resolveUrl() async {
    if (widget.fileUrl != null && widget.fileUrl!.trim().isNotEmpty) {
      return widget.fileUrl!.trim();
    }
    if (widget.filePath != null && widget.filePath!.trim().isNotEmpty) {
      try {
        return await Supabase.instance.client.storage
            .from('justifications')
            .createSignedUrl(widget.filePath!.trim(), 3600);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<void> _openExternally(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Impossible d\'ouvrir dans le navigateur. Utilisez "Télécharger / Partager".',
            ),
          ),
        );
      }
    }
  }

  Future<void> _downloadAndShare(String url) async {
    if (kIsWeb) {
      await _openExternally(url);
      return;
    }
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client.getUrl(Uri.parse(url));
        final response = await request.close().timeout(const Duration(seconds: 25));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('HTTP ${response.statusCode}');
        }
        final bytes = <int>[];
        await for (final chunk in response) {
          bytes.addAll(chunk);
        }

        Directory dir;
        try {
          dir = await getTemporaryDirectory();
        } catch (_) {
          dir = Directory.systemTemp;
        }
        final localFile = File('${dir.path}${Platform.pathSeparator}$_fileName');
        await localFile.writeAsBytes(bytes, flush: true);

        final mime = _isPdf
            ? 'application/pdf'
            : _isImage
                ? 'image/*'
                : 'application/octet-stream';

        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(localFile.path, mimeType: mime, name: _fileName)],
            text: 'Pièce justificative : $_fileName',
            subject: 'Pièce justificative',
          ),
        );
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de télécharger la pièce jointe.'),
          ),
        );
      }
    }
  }

  Future<void> _handleTap() async {
    if (_isOpening) return;
    setState(() => _isOpening = true);

    final url = await _resolveUrl();
    if (!mounted) return;
    setState(() => _isOpening = false);

    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lien de la pièce jointe indisponible. Vérifiez votre connexion ou les droits Storage.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_isImage) {
      _showImagePreviewDialog(url);
    } else {
      _showDocumentDialog(url);
    }
  }

  void _showImagePreviewDialog(String url) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.image, color: Colors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _fileName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dlgCtx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.55,
              ),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (ctx, child, progress) {
                    if (progress == null) return child;
                    return const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  },
                  errorBuilder: (ctx, err, stack) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.broken_image, size: 48, color: Colors.grey),
                        SizedBox(height: 8),
                        Text(
                          'Aperçu indisponible. Utilisez "Ouvrir" ci-dessous.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.share, size: 16),
                    label: const Text('Partager'),
                    onPressed: () => _downloadAndShare(url),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Ouvrir'),
                    onPressed: () => _openExternally(url),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDocumentDialog(String url) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              _isPdf ? Icons.picture_as_pdf : Icons.insert_drive_file,
              color: _isPdf ? Colors.red : Colors.blue,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Pièce justificative')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _fileName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Ouvrir le fichier (PDF / Navigateur)'),
              onPressed: () => _openExternally(url),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Télécharger / Ouvrir avec...'),
              onPressed: () => _downloadAndShare(url),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copier le lien sécurisé'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: url));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Lien de la pièce jointe copié !'),
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('attachment_preview_button'),
      borderRadius: BorderRadius.circular(8),
      onTap: _handleTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isOpening)
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(
                _isPdf
                    ? Icons.picture_as_pdf
                    : _isImage
                        ? Icons.image_outlined
                        : Icons.attach_file,
                size: 16,
                color: _isPdf ? Colors.red.shade700 : Colors.blue.shade700,
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                widget.label,
                style: TextStyle(
                  color: Colors.blue.shade800,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.open_in_new,
              size: 14,
              color: Colors.blue.shade700,
            ),
          ],
        ),
      ),
    );
  }
}
