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

  List<ResearchDocument> documents = [];
  TaxonomyResult? taxonomy;
  String abstractDraftSourceText = '';
  String abstractDraftSourceDocId = 'custom';
  AbstractResult? abstractResult;
  ThesisReviewSession thesisSession = ThesisReviewSession.empty();

  bool isHydrated = false;
  bool isExtracting = false;
  bool isCategorizing = false;
  final Set<String> enrichingSubIds = {};
  bool isGeneratingAbstract = false;
  bool isAuditingThesis = false;
  FriendlyNotice? pendingNotice;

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

  void setTab(int index) {
    activeTabIndex = index;
    notifyListeners();
  }

  FriendlyNotice _toFriendlyNotice(Object error) {
    if (error is FriendlyException) {
      return error.toNotice();
    }
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final isConnectionIssue = raw.contains('SocketException') ||
        raw.contains('Connection refused') ||
        raw.contains('ClientException');
    if (isConnectionIssue) {
      return const FriendlyNotice(
        title: 'Local Ollama Service Needed',
        message: 'Could not reach local Ollama for offline processing.',
        hint:
            'Make sure Ollama is running ("ollama serve") and verify the host address inside Local Ollama Settings.',
        isModelIssue: true,
      );
    }
    return const FriendlyNotice(
      title: 'Unable to Complete Action',
      message: 'Something interrupted local processing on this document.',
      hint:
          'Verify that your PDF is readable and check your local Ollama model settings.',
      isModelIssue: false,
    );
  }

  void clearPendingNotice() {
    if (pendingNotice != null) {
      pendingNotice = null;
      notifyListeners();
    }
  }

  Future<OllamaStatus> checkOllamaStatus([String? overrideUrl]) {
    return ollamaService.checkStatus(overrideUrl);
  }

  Future<void> updateOllamaConfig({
    required String url,
    String? model,
  }) async {
    ollamaService.configure(url: url, model: model);
    await storage.saveOllamaConfig(url: ollamaService.baseUrl, model: model);
    notifyListeners();
  }

  Future<void> pickAndExtractPdfs({bool allowMultiple = true}) async {
    pendingNotice = null;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: allowMultiple,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(result.files);
      documents = [...documents, ...extracted];
      await _persist();
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  Future<void> pickPdfForAbstract() async {
    pendingNotice = null;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(result.files);
      if (extracted.isNotEmpty) {
        final doc = extracted.first;
        documents = [...documents, doc];
        abstractDraftSourceDocId = doc.id;
        abstractDraftSourceText = doc.fullText;
        await _persist();
      }
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  Future<void> pickPdfForThesis() async {
    pendingNotice = null;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      isExtracting = true;
      notifyListeners();

      final extracted = await pdfExtractor.extractPdfs(result.files);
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
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
    } finally {
      isExtracting = false;
      notifyListeners();
    }
  }

  void removeDocument(String docId) {
    documents = documents.where((d) => d.id != docId).toList();
    notifyListeners();
    _persist();
  }

  Future<void> categorizeAll() async {
    if (documents.isEmpty) return;
    pendingNotice = null;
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
    } catch (e) {
      isCategorizing = false;
      pendingNotice = _toFriendlyNotice(e);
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
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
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
    _persist();
  }

  void updateAbstractSource(String docId, String text) {
    abstractDraftSourceDocId = docId;
    abstractDraftSourceText = text;
    notifyListeners();
    _persist();
  }

  Future<void> generateAbstract({
    required String style,
    required int targetWords,
  }) async {
    if (abstractDraftSourceText.trim().length < 40) return;
    pendingNotice = null;
    isGeneratingAbstract = true;
    notifyListeners();

    try {
      final doc = documents
          .where((d) => d.id == abstractDraftSourceDocId)
          .firstOrNull;
      final label = doc?.fileName ?? 'Pasted Manuscript';
      abstractResult = await ollamaService.generateAbstract(
        text: abstractDraftSourceText,
        style: style,
        targetWords: targetWords,
        sourceLabel: label,
      );
      await _persist();
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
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
    _persist();
  }

  void updateThesisText(String text) {
    thesisSession = thesisSession.copyWith(
      currentText: text,
      pageBreaks: const [],
    );
    notifyListeners();
    _persist();
  }

  Future<void> runThesisAudit() async {
    if (thesisSession.currentText.trim().length < 20) return;
    pendingNotice = null;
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
    } catch (e) {
      pendingNotice = _toFriendlyNotice(e);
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
    _persist();
  }

  void skipIssue(String issueId) {
    thesisSession = thesisSession.copyWith(
      issues: thesisSession.issues
          .map((i) => i.id == issueId ? i.copyWith(status: 'skipped') : i)
          .toList(),
    );
    notifyListeners();
    _persist();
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
    _persist();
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
