import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/research_models.dart';

class WorkspaceSnapshot {
  final List<ResearchDocument> documents;
  final TaxonomyResult? taxonomy;
  final String abstractDraftSourceText;
  final String abstractDraftSourceDocId;
  final AbstractResult? abstractResult;
  final ThesisReviewSession thesisSession;

  const WorkspaceSnapshot({
    required this.documents,
    required this.taxonomy,
    required this.abstractDraftSourceText,
    required this.abstractDraftSourceDocId,
    required this.abstractResult,
    required this.thesisSession,
  });

  factory WorkspaceSnapshot.empty() => WorkspaceSnapshot(
        documents: const [],
        taxonomy: null,
        abstractDraftSourceText: '',
        abstractDraftSourceDocId: 'custom',
        abstractResult: null,
        thesisSession: ThesisReviewSession.empty(),
      );

  factory WorkspaceSnapshot.fromJson(Map<String, dynamic> json) =>
      WorkspaceSnapshot(
        documents: (json['documents'] as List<dynamic>? ?? [])
            .map((e) => ResearchDocument.fromJson(e as Map<String, dynamic>))
            .toList(),
        taxonomy: json['taxonomy'] is Map<String, dynamic>
            ? TaxonomyResult.fromJson(json['taxonomy'] as Map<String, dynamic>)
            : null,
        abstractDraftSourceText:
            (json['abstractDraftSourceText'] as String?) ?? '',
        abstractDraftSourceDocId:
            (json['abstractDraftSourceDocId'] as String?) ?? 'custom',
        abstractResult: json['abstractResult'] is Map<String, dynamic>
            ? AbstractResult.fromJson(
                json['abstractResult'] as Map<String, dynamic>)
            : null,
        thesisSession: json['thesisSession'] is Map<String, dynamic>
            ? ThesisReviewSession.fromJson(
                json['thesisSession'] as Map<String, dynamic>)
            : ThesisReviewSession.empty(),
      );

  Map<String, dynamic> toJson() => {
        'documents': documents.map((d) => d.toJson()).toList(),
        if (taxonomy != null) 'taxonomy': taxonomy!.toJson(),
        'abstractDraftSourceText': abstractDraftSourceText,
        'abstractDraftSourceDocId': abstractDraftSourceDocId,
        if (abstractResult != null) 'abstractResult': abstractResult!.toJson(),
        'thesisSession': thesisSession.toJson(),
      };
}

class WorkspaceStorage {
  static const String _workspaceKey = 'folio_thesis_workspace_v2';
  static const String _aiProviderKey = 'thesis_mate_ai_provider_v1';
  static const String _ollamaUrlKey = 'folio_thesis_ollama_url_v1';
  static const String _ollamaModelKey = 'folio_thesis_ollama_model_v1';
  static const String _darkModeKey = 'thesis_mate_dark_mode_v1';

  Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_darkModeKey) ?? false;
  }

  Future<void> saveDarkMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, enabled);
  }

  Future<WorkspaceSnapshot> loadWorkspace() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_workspaceKey);
    if (raw == null || raw.isEmpty) {
      return WorkspaceSnapshot.empty();
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return WorkspaceSnapshot.fromJson(decoded);
    } catch (error, stackTrace) {
      debugPrint(
          'Folio & Thesis: saved workspace could not be decoded: $error\n$stackTrace');
      throw const FriendlyException(
        title: 'Saved Workspace Needs Repair',
        message:
            'The saved research session could not be read, so it was not loaded.',
        hint:
            'Your new work can still be saved. If this keeps happening, clear the local session from Export & AI Provider.',
      );
    }
  }

  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_workspaceKey, jsonEncode(snapshot.toJson()));
  }

  Future<void> clearWorkspace() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_workspaceKey);
  }

  Future<Map<String, dynamic>?> loadAiProviderConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_aiProviderKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (error, stackTrace) {
      debugPrint(
          'ThesisMate: saved AI settings could not be decoded: $error\n$stackTrace');
      throw const FriendlyException(
        title: 'AI Settings Need Repair',
        message: 'The saved provider settings could not be read.',
        hint: 'Open Export & AI Provider and save your settings again.',
      );
    }
  }

  Future<void> saveAiProviderConfig(Map<String, dynamic> config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_aiProviderKey, jsonEncode(config));
  }

  Future<({String? url, String? model})> loadOllamaConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      url: prefs.getString(_ollamaUrlKey),
      model: prefs.getString(_ollamaModelKey),
    );
  }

  Future<void> saveOllamaConfig({required String url, String? model}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ollamaUrlKey, url.trim());
    if (model != null && model.trim().isNotEmpty) {
      await prefs.setString(_ollamaModelKey, model.trim());
    } else {
      await prefs.remove(_ollamaModelKey);
    }
  }

  String buildDossierMarkdown(WorkspaceSnapshot snapshot) {
    final buf = StringBuffer();
    buf.writeln('# Research Dossier — Folio & Thesis (Offline Studio)');
    buf.writeln('Exported: ${DateTime.now().toIso8601String()}');
    buf.writeln();

    if (snapshot.documents.isNotEmpty) {
      buf.writeln('## Source PDFs');
      for (final doc in snapshot.documents) {
        buf.writeln(
            '- **${doc.fileName}** (${doc.pageCount} pages · ${doc.wordCount} words)');
      }
      buf.writeln();
    }

    final tax = snapshot.taxonomy;
    if (tax != null) {
      buf.writeln('## Categorized Synthesis & Sources');
      buf.writeln(tax.corpusSummary);
      buf.writeln();
      for (var i = 0; i < tax.categories.length; i++) {
        final cat = tax.categories[i];
        buf.writeln('### ${i + 1}. ${cat.title}');
        buf.writeln(cat.summary);
        buf.writeln();
        for (var j = 0; j < cat.subCategories.length; j++) {
          final sub = cat.subCategories[j];
          buf.writeln('#### ${i + 1}.${j + 1} ${sub.title}');
          buf.writeln(sub.summary);
          buf.writeln();
          if (sub.keyFindings.isNotEmpty) {
            buf.writeln('**Key Findings:**');
            for (final f in sub.keyFindings) {
              buf.writeln('- $f');
            }
            buf.writeln();
          }
          if (sub.resources.isNotEmpty) {
            buf.writeln('**Further Reading Resources:**');
            for (final r in sub.resources) {
              buf.writeln('- [${r.title}](${r.url}) — ${r.description}');
            }
            buf.writeln();
          }
          if (sub.citations.isNotEmpty) {
            buf.writeln('**Citations & Primary Sources:**');
            for (final c in sub.citations) {
              buf.writeln('- [${c.title}](${c.url}) — ${c.description}');
            }
            buf.writeln();
          }
        }
      }
    }

    final abs = snapshot.abstractResult;
    if (abs != null) {
      buf.writeln('## Generated Abstract');
      buf.writeln('### ${abs.suggestedTitle}');
      buf.writeln(abs.abstractText);
      if (abs.keywords.isNotEmpty) {
        buf.writeln('**Keywords:** ${abs.keywords.join(', ')}');
      }
      buf.writeln();
    }

    if (snapshot.thesisSession.currentText.trim().isNotEmpty) {
      buf.writeln('## Thesis Manuscript (Current Version)');
      buf.writeln(snapshot.thesisSession.currentText);
      buf.writeln();
    }

    return buf.toString();
  }
}
