import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/research_models.dart';
import '../utils/coordinates.dart';

class OllamaService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'OLLAMA_URL',
    defaultValue: 'http://127.0.0.1:11434',
  );

  static const String defaultModel = String.fromEnvironment(
    'OLLAMA_MODEL',
    defaultValue: 'llama3.2',
  );

  String baseUrl;
  String? preferredModel;
  final http.Client _http;
  int _idCounter = 0;

  OllamaService({
    String? initialBaseUrl,
    String? initialModel,
    http.Client? client,
  })  : baseUrl = _normalizeUrl(initialBaseUrl ?? defaultBaseUrl),
        preferredModel = initialModel,
        _http = client ?? http.Client();

  String _nextId(String prefix) {
    _idCounter++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.replaceAll(RegExp(r'/+$'), '');
  }

  void configure({required String url, String? model}) {
    if (url.trim().isNotEmpty) {
      baseUrl = _normalizeUrl(url);
    }
    preferredModel =
        (model != null && model.trim().isNotEmpty) ? model.trim() : null;
  }

  static String pickBestModel(List<String> models, String? preferred) {
    if (models.isEmpty) {
      return (preferred != null && preferred.isNotEmpty)
          ? preferred
          : defaultModel;
    }
    if (preferred != null && preferred.trim().isNotEmpty) {
      final p = preferred.trim();
      for (final m in models) {
        if (m == p) return m;
      }
      for (final m in models) {
        if (m.startsWith(p)) return m;
      }
    }
    const priority = [
      'qwen2.5',
      'llama3.2',
      'llama3.1',
      'gemma3',
      'gemma2',
      'mistral',
      'phi4',
    ];
    for (final tag in priority) {
      for (final m in models) {
        if (m.toLowerCase().contains(tag)) return m;
      }
    }
    return models.first;
  }

  Future<OllamaStatus> checkStatus([String? overrideUrl]) async {
    final targetUrl = _normalizeUrl(overrideUrl ?? baseUrl);
    try {
      final res = await _http
          .get(Uri.parse('$targetUrl/api/tags'))
          .timeout(const Duration(seconds: 5));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return OllamaStatus(
          connected: false,
          baseUrl: targetUrl,
          models: const [],
          activeModel: preferredModel ?? defaultModel,
          hint:
              'Ollama replied with status ${res.statusCode}. Verify that Ollama is running locally.',
        );
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final models = (data['models'] as List<dynamic>? ?? [])
          .map((e) {
            if (e is Map<String, dynamic>) {
              return (e['name'] ?? e['model'] ?? '').toString();
            }
            return '';
          })
          .where((m) => m.isNotEmpty)
          .toList();

      return OllamaStatus(
        connected: true,
        baseUrl: targetUrl,
        models: models,
        activeModel: pickBestModel(models, preferredModel),
        hint: models.isEmpty
            ? 'Ollama is running, but no models are installed yet. Run "ollama pull llama3.2" in your terminal.'
            : null,
      );
    } catch (error, stackTrace) {
      debugPrint('Folio & Thesis: Ollama status request failed: $error\n$stackTrace');
      return OllamaStatus(
        connected: false,
        baseUrl: targetUrl,
        models: const [],
        activeModel: preferredModel ?? defaultModel,
        hint:
            'Start Ollama ("ollama serve") on this device or set the host address (for example http://10.0.2.2:11434 inside an Android emulator).',
      );
    }
  }

  dynamic _tryParseJson(String candidate) {
    try {
      return jsonDecode(candidate);
    } catch (_) {
      final repaired = candidate.replaceAll(RegExp(r',\s*([}\]])'), r'$1');
      try {
        return jsonDecode(repaired);
      } catch (_) {
        return null;
      }
    }
  }

  Map<String, dynamic> _parseJsonLoose(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return {};

    final direct = _tryParseJson(trimmed);
    if (direct is Map<String, dynamic>) return direct;

    final fenceMatch =
        RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false)
            .firstMatch(trimmed);
    if (fenceMatch != null && fenceMatch.group(1) != null) {
      final parsed = _tryParseJson(fenceMatch.group(1)!.trim());
      if (parsed is Map<String, dynamic>) return parsed;
    }

    final firstBrace = trimmed.indexOf('{');
    final lastBrace = trimmed.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace > firstBrace) {
      final parsed =
          _tryParseJson(trimmed.substring(firstBrace, lastBrace + 1));
      if (parsed is Map<String, dynamic>) return parsed;
    }

    return {};
  }

  Future<Map<String, dynamic>> _chatJson({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final status = await checkStatus();
    if (!status.connected) {
      throw FriendlyException(
        title: 'Local Ollama Service Not Reachable',
        message: 'Could not reach local Ollama at $baseUrl.',
        hint: status.hint ??
            'Make sure Ollama is running locally ("ollama serve") and verify the host URL in Local Engine Settings.',
        isModelIssue: true,
      );
    }
    if (status.models.isEmpty) {
      throw FriendlyException(
        title: 'No Local Ollama Models Found',
        message: 'Ollama is connected, but no models are installed locally.',
        hint: 'Run "ollama pull llama3.2" or "ollama pull qwen2.5" locally.',
        isModelIssue: true,
      );
    }

    final modelToUse = status.activeModel;

    Future<String> sendRequest(bool useJsonFormat) async {
      final body = <String, dynamic>{
        'model': modelToUse,
        'stream': false,
        if (useJsonFormat) 'format': 'json',
        'options': {
          'temperature': 0.2,
          'num_ctx': 16384,
        },
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {'role': 'user', 'content': userPrompt},
        ],
      };

      final res = await _http
          .post(
            Uri.parse('$baseUrl/api/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 180));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw FriendlyException(
          title: 'Local Model Returned a Notice',
          message: 'Model "$modelToUse" could not process this request.',
          hint:
              'Try selecting another local Ollama model or reducing the input length.',
          isModelIssue: true,
        );
      }

      final payload = jsonDecode(res.body) as Map<String, dynamic>;
      final message = payload['message'] as Map<String, dynamic>?;
      return (message?['content'] ?? payload['response'] ?? '').toString();
    }

    String rawContent;
    try {
      rawContent = await sendRequest(true);
    } on TimeoutException {
      throw const FriendlyException(
        title: 'Local Model Timed Out',
        message: 'The local Ollama model took too long on this document.',
        hint:
            'Try switching to a lighter model like llama3.2 or processing a shorter excerpt.',
        isModelIssue: true,
      );
    } on FriendlyException {
      rethrow;
    } catch (_) {
      try {
        rawContent = await sendRequest(false);
      } on TimeoutException {
        throw const FriendlyException(
          title: 'Local Model Timed Out',
          message: 'The local Ollama model took too long on this document.',
          hint: 'Try switching to a lighter model like llama3.2.',
          isModelIssue: true,
        );
      } catch (error, stackTrace) {
        debugPrint('Folio & Thesis: Ollama request failed: $error\n$stackTrace');
        throw FriendlyException(
          title: 'Could Not Complete Request',
          message: 'Lost connection to Ollama at $baseUrl.',
          hint: 'Confirm Ollama is still running and try again.',
          isModelIssue: true,
        );
      }
    }

    return _parseJsonLoose(rawContent);
  }

  String _normalizeUrlValue(String? candidate, String fallbackTitle) {
    if (candidate != null) {
      final t = candidate.trim();
      if (RegExp(r'^https?://[^\s]+$', caseSensitive: false).hasMatch(t)) {
        return t;
      }
    }
    return 'https://scholar.google.com/scholar?q=${Uri.encodeComponent(fallbackTitle)}';
  }

  Future<TaxonomyResult> categorizeDocuments(
    List<ResearchDocument> documents,
  ) async {
    if (documents.isEmpty) {
      throw const FriendlyException(
        title: 'No PDFs Selected',
        message: 'Please extract at least one PDF document first.',
      );
    }

    final maxCharsPerDoc = (42000 ~/ math.max(1, documents.length));
    final corpusBlocks = documents.map((doc) {
      final buf = StringBuffer();
      for (final page in doc.pages) {
        final marker = '\n[Page ${page.pageNumber}]\n${page.text}';
        if (buf.length + marker.length > maxCharsPerDoc) {
          final remaining = math.max(0, maxCharsPerDoc - buf.length);
          if (remaining > 180) {
            buf.write(marker.substring(0, remaining));
            buf.write('\n...[excerpt trimmed]');
          }
          break;
        }
        buf.write(marker);
      }
      final linksNote = doc.embeddedLinks.isNotEmpty
          ? '\nExtracted PDF Links/DOIs:\n${doc.embeddedLinks.take(25).join('\n')}'
          : '';
      return '=== DOCUMENT: ${doc.fileName} ===${buf.toString()}$linksNote';
    }).join('\n\n');

    final raw = await _chatJson(
      systemPrompt:
          'You are a meticulous academic research synthesizer. Return strictly valid JSON matching the requested schema with no extra commentary.',
      userPrompt: '''
Analyze these research PDF texts and organize them into 2 to 4 Main Categories, each containing 2 to 3 Sub-Categories.

Return valid JSON in this exact shape:
{
  "corpusSummary": "2-3 sentence synthesis across all uploaded papers",
  "categories": [
    {
      "title": "Main Category Title",
      "summary": "Concise overview of this main theme",
      "subCategories": [
        {
          "title": "Sub-Category Title",
          "summary": "Focused explanation of this sub-topic",
          "keyFindings": ["Concrete finding 1", "Concrete finding 2"],
          "sourceExcerpts": [
            { "documentName": "file.pdf", "pageNumber": 1, "quote": "short verbatim quote" }
          ],
          "extractedCitations": [
            { "rawCitation": "citation text or reference", "title": "Work title", "authorsOrVenue": "Author / Year / Venue", "searchQuery": "DOI or URL if present in text" }
          ]
        }
      ]
    }
  ]
}

Research Corpus:
$corpusBlocks''',
    );

    final rawCats = raw['categories'] as List<dynamic>? ?? [];
    final categories = rawCats.whereType<Map<String, dynamic>>().map((cat) {
      final rawSubs = cat['subCategories'] as List<dynamic>? ?? [];
      final subs = rawSubs.whereType<Map<String, dynamic>>().map((sub) {
        final keyFindings = (sub['keyFindings'] as List<dynamic>? ?? [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();

        final excerpts = (sub['sourceExcerpts'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map((ex) => SourceExcerpt(
                  documentName:
                      (ex['documentName'] as String?) ?? documents.first.fileName,
                  pageNumber: (ex['pageNumber'] as num?)?.toInt() ?? 1,
                  quote: (ex['quote'] as String?) ?? '',
                ))
            .toList();

        final citStubs = (sub['extractedCitations'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map((c) => ExtractedCitationStub(
                  rawCitation: (c['rawCitation'] as String?) ?? '',
                  title: (c['title'] as String?) ?? 'Cited Work',
                  authorsOrVenue: (c['authorsOrVenue'] as String?) ?? '',
                  searchQuery: (c['searchQuery'] as String?) ?? '',
                ))
            .toList();

        return SubCategory(
          id: _nextId('sub'),
          title: ((sub['title'] as String?) ?? 'Sub-Topic').trim(),
          summary: ((sub['summary'] as String?) ?? '').trim(),
          keyFindings: keyFindings,
          sourceExcerpts: excerpts,
          extractedCitations: citStubs,
          resources: const [],
          citations: const [],
          enriched: false,
        );
      }).toList();

      return MainCategory(
        id: _nextId('cat'),
        title: ((cat['title'] as String?) ?? 'Research Theme').trim(),
        summary: ((cat['summary'] as String?) ?? '').trim(),
        subCategories: subs,
      );
    }).toList();

    if (categories.isEmpty) {
      throw const FriendlyException(
        title: 'Categorization Needs Retry',
        message: 'The local model did not return structured categories.',
        hint:
            'Try tapping Generate Categories again or switching to a stronger local Ollama model such as qwen2.5 or llama3.1.',
        isModelIssue: true,
      );
    }

    return TaxonomyResult(
      corpusSummary: (raw['corpusSummary'] as String?)?.trim().isNotEmpty == true
          ? (raw['corpusSummary'] as String).trim()
          : 'Synthesized ${categories.length} thematic categories across ${documents.length} PDF document(s).',
      generatedAt: DateTime.now().toIso8601String(),
      categories: categories,
    );
  }

  Future<({List<ExternalLinkItem> resources, List<ExternalLinkItem> citations})>
      enrichSubCategory(
    MainCategory category,
    SubCategory subCategory, {
    List<String> embeddedLinks = const [],
  }) async {
    final citationsInput = subCategory.extractedCitations
        .take(6)
        .toList()
        .asMap()
        .entries
        .map((e) =>
            '${e.key + 1}. "${e.value.title}" (${e.value.authorsOrVenue}) — ${e.value.rawCitation}')
        .join('\n');

    final linksInput = embeddedLinks.take(30).join('\n');

    final parsed = await _chatJson(
      systemPrompt:
          'You are an offline scholarly bibliographer. Return ONLY valid JSON with no extra text. Never invent fake URLs—use URLs/DOIs found in the PDF links list or construct standard reference lookup URLs (e.g. https://scholar.google.com/scholar?q=..., https://doi.org/...).',
      userPrompt: '''
For the academic sub-category "${subCategory.title}" under "${category.title}":
Context: ${subCategory.summary}

PDF-Extracted Citations:
${citationsInput.isNotEmpty ? citationsInput : '(No inline citations listed — summarize key foundational works relevant to this sub-topic.)'}

URLs & DOIs Extracted Directly from the PDFs:
${linksInput.isNotEmpty ? linksInput : '(None embedded in PDF)'}

Return valid JSON in this exact shape:
{
  "resources": [
    {
      "title": "Authoritative textbook, monograph, or reference topic",
      "description": "Why this resource deepens understanding of ${subCategory.title}",
      "url": "PDF-extracted URL if applicable, or standard https://scholar.google.com/scholar?q=... lookup link",
      "authorsOrSource": "Publisher / Field / Handbook"
    }
  ],
  "citations": [
    {
      "title": "Citation title",
      "description": "Concise summary of what this source contributes",
      "url": "Matching PDF URL/DOI or https://scholar.google.com/scholar?q=... link",
      "authorsOrSource": "Authors · Year · Journal",
      "origin": "pdf_extracted"
    }
  ]
}''',
    );

    final resources = (parsed['resources'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final title = (item['title'] as String?)?.trim() ?? '';
          if (title.isEmpty) return null;
          return ExternalLinkItem(
            id: _nextId('res'),
            title: title,
            description: ((item['description'] as String?) ??
                    'Recommended scholarly reference for deeper study.')
                .trim(),
            url: _normalizeUrlValue(item['url'] as String?, title),
            origin: 'offline_reference',
            authorsOrSource: (item['authorsOrSource'] as String?)?.trim(),
          );
        })
        .whereType<ExternalLinkItem>()
        .toList();

    var citations = (parsed['citations'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final title = (item['title'] as String?)?.trim() ?? '';
          if (title.isEmpty) return null;
          final authors = (item['authorsOrSource'] as String?)?.trim();
          return ExternalLinkItem(
            id: _nextId('cit'),
            title: title,
            description: ((item['description'] as String?) ??
                    'Primary citation referenced in the uploaded PDFs.')
                .trim(),
            url: _normalizeUrlValue(
                item['url'] as String?, '$title ${authors ?? ''}'),
            origin: item['origin'] == 'pdf_extracted'
                ? 'pdf_extracted'
                : 'offline_reference',
            authorsOrSource: authors,
          );
        })
        .whereType<ExternalLinkItem>()
        .toList();

    if (citations.isEmpty && subCategory.extractedCitations.isNotEmpty) {
      citations = subCategory.extractedCitations.map((stub) {
        return ExternalLinkItem(
          id: _nextId('cit'),
          title: stub.title,
          description: stub.rawCitation.isNotEmpty
              ? stub.rawCitation
              : 'Citation extracted from uploaded PDF.',
          url: _normalizeUrlValue(stub.searchQuery, stub.title),
          origin: 'pdf_extracted',
          authorsOrSource: stub.authorsOrVenue,
        );
      }).toList();
    }

    return (resources: resources, citations: citations);
  }

  Future<AbstractResult> generateAbstract({
    required String text,
    required String style,
    required int targetWords,
    required String sourceLabel,
  }) async {
    if (text.trim().length < 80) {
      throw const FriendlyException(
        title: 'More Research Text Needed',
        message:
            'Please provide at least a few paragraphs of completed research before generating an abstract.',
        hint: 'Upload a completed paper PDF or paste your manuscript text.',
      );
    }

    final clippedText =
        text.length > 48000 ? text.substring(0, 48000) : text;
    final safeWordTarget = math.max(100, math.min(500, targetWords));
    final formatInstruction = style == 'structured'
        ? 'Structured IMRaD abstract clearly covering Background, Objective, Methods, Results, and Conclusion in abstractText as well as the sections object.'
        : 'Single cohesive academic paragraph in abstractText, while also populating the sections breakdown.';

    final parsed = await _chatJson(
      systemPrompt:
          'You are an academic journal editor. Return ONLY valid JSON matching the requested schema.',
      userPrompt: '''
Draft a publication-grade academic abstract (~$safeWordTarget words) for the manuscript "$sourceLabel".
Format: $formatInstruction

Return valid JSON in this exact shape:
{
  "suggestedTitle": "Academic title",
  "abstractText": "Complete ready-to-use abstract",
  "sections": {
    "background": "...",
    "objective": "...",
    "methods": "...",
    "results": "...",
    "conclusion": "..."
  },
  "keywords": ["keyword 1", "keyword 2", "keyword 3", "keyword 4"]
}

Manuscript Text:
$clippedText''',
    );

    final abstractText = ((parsed['abstractText'] as String?) ?? '').trim();
    if (abstractText.isEmpty) {
      throw const FriendlyException(
        title: 'Abstract Generation Needs Retry',
        message: 'The local model did not return an abstract body.',
        hint:
            'Tap Make Abstract again or try another installed Ollama model.',
        isModelIssue: true,
      );
    }

    final sec = (parsed['sections'] as Map<String, dynamic>?) ?? {};
    final actualWordCount = abstractText.split(RegExp(r'\s+')).length;

    return AbstractResult(
      id: _nextId('abs'),
      sourceLabel: sourceLabel,
      style: style,
      targetWords: safeWordTarget,
      suggestedTitle:
          ((parsed['suggestedTitle'] as String?) ?? sourceLabel).trim(),
      abstractText: abstractText,
      wordCount: actualWordCount,
      sections: AbstractSections(
        background: (sec['background'] as String?) ?? '',
        objective: (sec['objective'] as String?) ?? '',
        methods: (sec['methods'] as String?) ?? '',
        results: (sec['results'] as String?) ?? '',
        conclusion: (sec['conclusion'] as String?) ?? '',
      ),
      keywords: (parsed['keywords'] as List<dynamic>? ?? [])
          .take(6)
          .map((e) => e.toString())
          .toList(),
      generatedAt: DateTime.now().toIso8601String(),
    );
  }

  Future<({List<ThesisIssue> issues, String auditedAt})> auditThesis({
    required String text,
    List<PageBreak> pageBreaks = const [],
  }) async {
    if (text.trim().length < 20) {
      throw const FriendlyException(
        title: 'Thesis Text Required',
        message:
            'Please paste your thesis text or load an uploaded PDF before running refinement.',
      );
    }

    final lines = text.split('\n');
    final numberedLines = <String>[
      for (var i = 0; i < lines.length; i++) '${i + 1}: ${lines[i]}',
    ];

    final chunks = <String>[];
    final currentLines = <String>[];
    var currentLen = 0;
    for (final line in numberedLines) {
      if (currentLen + line.length > 8500 && currentLines.isNotEmpty) {
        chunks.add(currentLines.join('\n'));
        currentLines.clear();
        currentLen = 0;
      }
      currentLines.add(line);
      currentLen += line.length + 1;
    }
    if (currentLines.isNotEmpty) {
      chunks.add(currentLines.join('\n'));
    }

    final allRawIssues = <RawAiThesisIssue>[];
    for (final chunk in chunks.take(6)) {
      final parsed = await _chatJson(
        systemPrompt:
            'You are a strict academic thesis copyeditor. Return ONLY valid JSON with no markdown commentary.',
        userPrompt: '''
Audit this line-numbered thesis excerpt for genuine issues:
- "tense": verb tense differences or inconsistent tense shifts (include tenseNote explaining the target tense).
- "grammar": grammatical errors, wrong articles/prepositions, faulty syntax.
- "agreement": subject-verb or pronoun-antecedent disagreement.
- "punctuation": comma splices, missing punctuation, apostrophe or semicolon mistakes.
- "clarity": ambiguous or awkward academic phrasing.

RULES:
1. "originalText" MUST be copied VERBATIM (character-for-character exact substring WITHOUT the leading "LINE: " number prefix).
2. "suggestedText" must be the clean replacement for "originalText".
3. "approximateLine" must be the integer line number before the colon.

Return valid JSON:
{
  "issues": [
    {
      "type": "grammar | tense | agreement | punctuation | clarity",
      "originalText": "verbatim substring",
      "suggestedText": "corrected substring",
      "explanation": "brief explanation",
      "tenseNote": "optional note when type is tense",
      "approximateLine": 1
    }
  ]
}

Excerpt:
$chunk''',
      );

      final rawList = parsed['issues'] as List<dynamic>? ?? [];
      for (final item in rawList) {
        if (item is Map<String, dynamic>) {
          allRawIssues.add(RawAiThesisIssue.fromJson(item));
        }
      }
    }

    final resolved =
        resolveIssueCoordinates(text, allRawIssues, pageBreaks: pageBreaks);
    return (issues: resolved, auditedAt: DateTime.now().toIso8601String());
  }
}
