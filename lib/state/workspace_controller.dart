import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import '../models/research_models.dart';
import '../services/ollama_service.dart';
import '../services/pdf_extractor_service.dart';
import '../services/workspace_storage.dart';
import '../utils/coordinates.dart';

class WorkspaceController extends ChangeNotifier {
  final PdfExtractorService pdfExtractor;
  final OllamaService ollamaService;
  final WorkspaceStorage storage;

  int activeTabIndex = 0;
  bool isDarkMode = false;

  List<ResearchDocument> documents = [];
  TaxonomyResult? taxonomy;
  String abstractDraftSourceText = '';
  String abstractDraftSourceDocId = 'custom';
  AbstractResult? abstractResult;
  ThesisReviewSession thesisSession = ThesisReviewSession.empty();
  Map<String, dynamic> aiProviderConfig = {};

  bool isHydrated = false;
  bool isExtracting = false;
  bool isCategorizing = false;
  final Set<String> enrichingSubIds = {};
  bool isGeneratingAbstract = false;
  bool isAuditingThesis = false;
  FriendlyException? pendingError;
  Timer? _persistDebounce;

  WorkspaceController({
    required this.pdfExtractor,
    required this.ollamaService,
    required this.storage,
  });

  List<String> get allEmbeddedLinks {
    final links = <String>{};
    for (final doc in documents) {
      links.addAll(doc.embeddedLinks);
    }
    return links.toList();
  }

  Future<void> init() async {
    isDarkMode = await storage.loadDarkMode();
    final savedAiConfig = await storage.loadAiProviderConfig();
    aiProviderConfig =
        savedAiConfig ?? await ollamaService.loadProviderConfig();
    if (savedAiConfig != null) {
      ollamaService.configureProvider(savedAiConfig);
    }

    final config = await storage.loadOllamaConfig();
    if ((config.url?.isNotEmpty ?? false) ||
        (config.model?.isNotEmpty ?? false)) {
      ollamaService.configure(
        url: config.url ?? OllamaService.defaultBaseUrl,
        model: config.model,
      );
    }

    final snapshot = await storage.loadWorkspace();
    documents = snapshot.documents;
    taxonomy = snapshot.taxonomy;
    abstractDraftSourceText = snapshot.abstractDraftSourceText;
    abstractDraftSourceDocId = snapshot.abstractDraftSourceDocId;
    abstractResult = snapshot.abstractResult;
    thesisSession = snapshot.thesisSession;
    isHydrated = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    if (!isHydrated) return;
    await storage.saveWorkspace(
      WorkspaceSnapshot(
        documents: documents,
        taxonomy: taxonomy,
        abstractDraftSourceText: abstractDraftSourceText,
        abstractDraftSourceDocId: abstractDraftSourceDocId,
        abstractResult: abstractResult,
        thesisSession: thesisSession,
      ),
    );
  }

  void _persistInBackground() {
    _persistDebounce?.cancel();
    _persist().catchError((Object error, StackTrace stackTrace) {
      _logFailure('Workspace save', error, stackTrace);
    });
  }

  void _schedulePersist() {
    _persistDebounce?.cancel();
    _persistDebounce = Timer(const Duration(milliseconds: 350), () {
      _persistInBackground();
    });
  }

  @override
  void dispose() {
    _persistDebounce?.cancel();
    super.dispose();
  }

  void setTab(int index) {
    activeTabIndex = index;
    notifyListeners();
  }

  Future<void> setDarkMode(bool enabled) async {
    if (isDarkMode == enabled) return;
    isDarkMode = enabled;
    notifyListeners();
    try {
      await storage.saveDarkMode(enabled);
    } catch (error, stackTrace) {
      _logFailure('Saving appearance settings', error, stackTrace);
    }
  }

  void _logFailure(String action, Object error, StackTrace stackTrace) {
    debugPrint('Folio & Thesis: $action failed: $error\n$stackTrace');
    pendingError = error is FriendlyException
        ? error
        : FriendlyException(
            title: '$action needs another try',
            message:
                'We could not complete this step because something went wrong.',
            hint:
                'Your work is still here. Please check your connection or available storage, then try again.',
          );
    if (hasListeners) notifyListeners();
  }

  void clearPendingError() {
    pendingError = null;
    if (hasListeners) notifyListeners();
  }

  void reportFailure(String action, Object error, StackTrace stackTrace) =>
      _logFailure(action, error, stackTrace);

  Future<OllamaStatus> checkOllamaStatus([String? overrideUrl]) {
    return ollamaService.checkStatus(overrideUrl);
  }

  Future<List<PlatformFile>> _pickPdfFiles(
      {required bool allowMultiple}) async {
    if (allowMultiple) {
      return FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
    }

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return file == null ? <PlatformFile>[] : [file];
  }

  Future<void> updateOllamaConfig({
    required String url,
    String? model,
  }) async {
    ollamaService.configure(url: url, model: model);
    await storage.saveOllamaConfig(url: ollamaService.baseUrl, model: model);
    if (hasListeners) notifyListeners();
  }

  Future<void> updateAiProviderConfig({
    required String provider,
    required String apiKey,
    required String model,
    required String baseUrl,
  }) async {
    final config = <String, dynamic>{
      ...aiProviderConfig,
      'provider': provider.trim(),
      'model': model.trim(),
      'baseUrl': baseUrl.trim(),
      if (apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
    };
    if (apiKey.trim().isEmpty &&
        ((config['apiKey'] as String?)?.startsWith('PASTE_') ?? false)) {
      config['apiKey'] = '';
    }
    await storage.saveAiProviderConfig(config);
    aiProviderConfig = config;
    ollamaService.configureProvider(config);
    notifyListeners();
  }

  Future<void> pickAndExtractPdfs({bool allowMultiple = true}) async {
    try {
      final files = await _pickPdfFiles(allowMultiple: allowMultiple);
      if (files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(files);
      documents = [...documents, ...extracted];
      await _persist();
    } catch (e, stackTrace) {
      _logFailure('PDF extraction', e, stackTrace);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  Future<void> pickPdfForAbstract() async {
    try {
      final files = await _pickPdfFiles(allowMultiple: false);
      if (files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(files);
      if (extracted.isNotEmpty) {
        final doc = extracted.first;
        documents = [...documents, doc];
        abstractDraftSourceDocId = doc.id;
        abstractDraftSourceText = doc.fullText;
        await _persist();
      }
    } catch (e, stackTrace) {
      _logFailure('PDF import for abstract', e, stackTrace);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  Future<void> pickPdfForThesis() async {
    try {
      final files = await _pickPdfFiles(allowMultiple: false);
      if (files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(files);
      if (extracted.isNotEmpty) {
        final doc = extracted.first;
        documents = [...documents, doc];
        thesisSession = ThesisReviewSession(
          sourceLabel: doc.fileName,
          originalText: doc.fullText,
          currentText: doc.fullText,
          pageBreaks: doc.pageBreaks,
          issues: const [],
        );
        await _persist();
      }
    } catch (e, stackTrace) {
      _logFailure('PDF import for thesis', e, stackTrace);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  void removeDocument(String docId) {
    documents = documents.where((d) => d.id != docId).toList();
    notifyListeners();
    _persistInBackground();
  }

  Future<void> categorizeAll() async {
    if (documents.isEmpty) return;
    isCategorizing = true;
    notifyListeners();

    try {
      final result = await ollamaService.categorizeDocuments(documents);
      taxonomy = result;
      activeTabIndex = 1;
      isCategorizing = false;
      notifyListeners();
      await _persist();
      await enrichAllPending();
    } catch (e, stackTrace) {
      isCategorizing = false;
      _logFailure('Document categorization', e, stackTrace);
      notifyListeners();
    }
  }

  Future<void> enrichSubCategory(
      MainCategory category, SubCategory subCategory) async {
    enrichingSubIds.add(subCategory.id);
    notifyListeners();

    try {
      final enriched = await ollamaService.enrichSubCategory(
        category,
        subCategory,
        embeddedLinks: allEmbeddedLinks,
      );
      final currentTax = taxonomy;
      if (currentTax != null) {
        final nextCategories = currentTax.categories.map((cat) {
          if (cat.id != category.id) return cat;
          return cat.copyWith(
            subCategories: cat.subCategories.map((sub) {
              if (sub.id != subCategory.id) return sub;
              return sub.copyWith(
                resources: enriched.resources,
                citations: enriched.citations,
                enriched: true,
              );
            }).toList(),
          );
        }).toList();
        taxonomy = currentTax.copyWith(categories: nextCategories);
        await _persist();
      }
    } catch (e, stackTrace) {
      _logFailure('Source enrichment', e, stackTrace);
    } finally {
      enrichingSubIds.remove(subCategory.id);
      notifyListeners();
    }
  }

  Future<void> enrichAllPending() async {
    final currentTax = taxonomy;
    if (currentTax == null) return;
    final pending = <({MainCategory cat, SubCategory sub})>[];
    for (final cat in currentTax.categories) {
      for (final sub in cat.subCategories) {
        if (!sub.enriched) {
          pending.add((cat: cat, sub: sub));
        }
      }
    }
    for (var i = 0; i < pending.length; i += 2) {
      final batch = pending.sublist(
        i,
        i + 2 > pending.length ? pending.length : i + 2,
      );
      await Future.wait(
        batch.map((item) => enrichSubCategory(item.cat, item.sub)),
      );
    }
  }

  void sendDocToAbstract(ResearchDocument doc) {
    abstractDraftSourceDocId = doc.id;
    abstractDraftSourceText = doc.fullText;
    activeTabIndex = 2;
    notifyListeners();
    _persistInBackground();
  }

  void updateAbstractSource(String docId, String text) {
    abstractDraftSourceDocId = docId;
    abstractDraftSourceText = text;
    _schedulePersist();
  }

  Future<void> generateAbstract({
    required String style,
    required int targetWords,
  }) async {
    if (abstractDraftSourceText.trim().length < 40) return;
    isGeneratingAbstract = true;
    notifyListeners();

    try {
      final doc =
          documents.where((d) => d.id == abstractDraftSourceDocId).firstOrNull;
      final label = doc?.fileName ?? 'Pasted Manuscript';
      abstractResult = await ollamaService.generateAbstract(
        text: abstractDraftSourceText,
        style: style,
        targetWords: targetWords,
        sourceLabel: label,
      );
      await _persist();
    } catch (e, stackTrace) {
      _logFailure('Abstract generation', e, stackTrace);
    } finally {
      isGeneratingAbstract = false;
      notifyListeners();
    }
  }

  void sendDocToThesis(ResearchDocument doc) {
    thesisSession = ThesisReviewSession(
      sourceLabel: doc.fileName,
      originalText: doc.fullText,
      currentText: doc.fullText,
      pageBreaks: doc.pageBreaks,
      issues: const [],
    );
    activeTabIndex = 3;
    notifyListeners();
    _persistInBackground();
  }

  void updateThesisText(String text) {
    thesisSession = thesisSession.copyWith(
      currentText: text,
      pageBreaks: const [],
    );
    _schedulePersist();
  }

  Future<void> runThesisAudit() async {
    if (thesisSession.currentText.trim().length < 20) return;
    isAuditingThesis = true;
    notifyListeners();

    try {
      final res = await ollamaService.auditThesis(
        text: thesisSession.currentText,
        pageBreaks: thesisSession.pageBreaks,
      );
      thesisSession = thesisSession.copyWith(
        originalText: thesisSession.currentText,
        issues: res.issues,
        auditedAt: res.auditedAt,
      );
      await _persist();
    } catch (e, stackTrace) {
      _logFailure('Thesis refinement', e, stackTrace);
    } finally {
      isAuditingThesis = false;
      notifyListeners();
    }
  }

  void approveIssue(String issueId) {
    final result = applyThesisFixAtIssue(
      thesisSession.currentText,
      thesisSession.issues,
      issueId,
      pageBreaks: thesisSession.pageBreaks,
    );
    thesisSession = thesisSession.copyWith(
      currentText: result.nextText,
      issues: result.nextIssues,
      pageBreaks: result.nextPageBreaks,
    );
    notifyListeners();
    _persistInBackground();
  }

  void skipIssue(String issueId) {
    thesisSession = thesisSession.copyWith(
      issues: thesisSession.issues
          .map((i) => i.id == issueId ? i.copyWith(status: 'skipped') : i)
          .toList(),
    );
    notifyListeners();
    _persistInBackground();
  }

  void undoIssueDecision(String issueId) {
    final result = revertThesisFixAtIssue(
      thesisSession.currentText,
      thesisSession.issues,
      issueId,
      pageBreaks: thesisSession.pageBreaks,
    );
    thesisSession = thesisSession.copyWith(
      currentText: result.nextText,
      issues: result.nextIssues,
      pageBreaks: result.nextPageBreaks,
    );
    notifyListeners();
    _persistInBackground();
  }

  String exportDossierMarkdown() => storage.buildDossierMarkdown(
        WorkspaceSnapshot(
          documents: documents,
          taxonomy: taxonomy,
          abstractDraftSourceText: abstractDraftSourceText,
          abstractDraftSourceDocId: abstractDraftSourceDocId,
          abstractResult: abstractResult,
          thesisSession: thesisSession,
        ),
      );

  Future<void> clearAll() async {
    await storage.clearWorkspace();
    documents = [];
    taxonomy = null;
    abstractDraftSourceText = '';
    abstractDraftSourceDocId = 'custom';
    abstractResult = null;
    thesisSession = ThesisReviewSession.empty();
    activeTabIndex = 0;
    notifyListeners();
  }
}
