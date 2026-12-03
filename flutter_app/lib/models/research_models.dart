class FriendlyNotice {
  final String title;
  final String message;
  final String? hint;
  final bool isModelIssue;

  const FriendlyNotice({
    required this.title,
    required this.message,
    this.hint,
    this.isModelIssue = false,
  });
}

class FriendlyException implements Exception {
  final String title;
  final String message;
  final String? hint;
  final bool isModelIssue;

  const FriendlyException({
    required this.title,
    required this.message,
    this.hint,
    this.isModelIssue = false,
  });

  FriendlyNotice toNotice() => FriendlyNotice(
        title: title,
        message: message,
        hint: hint,
        isModelIssue: isModelIssue,
      );

  @override
  String toString() => '$title: $message';
}

class OllamaStatus {
  final bool connected;
  final String baseUrl;
  final List<String> models;
  final String activeModel;
  final String? hint;

  const OllamaStatus({
    required this.connected,
    required this.baseUrl,
    required this.models,
    required this.activeModel,
    this.hint,
  });
}

class PageBreak {
  final int pageNumber;
  final int startOffset;
  final int endOffset;

  const PageBreak({
    required this.pageNumber,
    required this.startOffset,
    required this.endOffset,
  });

  factory PageBreak.fromJson(Map<String, dynamic> json) => PageBreak(
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        startOffset: (json['startOffset'] as num?)?.toInt() ?? 0,
        endOffset: (json['endOffset'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'pageNumber': pageNumber,
        'startOffset': startOffset,
        'endOffset': endOffset,
      };

  PageBreak copyWith({int? pageNumber, int? startOffset, int? endOffset}) =>
      PageBreak(
        pageNumber: pageNumber ?? this.pageNumber,
        startOffset: startOffset ?? this.startOffset,
        endOffset: endOffset ?? this.endOffset,
      );
}

class ExtractedPage {
  final int pageNumber;
  final String text;

  const ExtractedPage({
    required this.pageNumber,
    required this.text,
  });

  factory ExtractedPage.fromJson(Map<String, dynamic> json) => ExtractedPage(
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        text: (json['text'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'pageNumber': pageNumber,
        'text': text,
      };
}

class ResearchDocument {
  final String id;
  final String fileName;
  final int fileSize;
  final String uploadedAt;
  final int pageCount;
  final int wordCount;
  final List<ExtractedPage> pages;
  final List<PageBreak> pageBreaks;
  final String fullText;
  final String extractionMethod;
  final List<String> embeddedLinks;

  const ResearchDocument({
    required this.id,
    required this.fileName,
    required this.fileSize,
    required this.uploadedAt,
    required this.pageCount,
    required this.wordCount,
    required this.pages,
    required this.pageBreaks,
    required this.fullText,
    required this.extractionMethod,
    this.embeddedLinks = const [],
  });

  factory ResearchDocument.fromJson(Map<String, dynamic> json) =>
      ResearchDocument(
        id: (json['id'] as String?) ?? '',
        fileName: (json['fileName'] as String?) ?? 'Document.pdf',
        fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
        uploadedAt: (json['uploadedAt'] as String?) ?? '',
        pageCount: (json['pageCount'] as num?)?.toInt() ?? 1,
        wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
        pages: (json['pages'] as List<dynamic>? ?? [])
            .map((e) => ExtractedPage.fromJson(e as Map<String, dynamic>))
            .toList(),
        pageBreaks: (json['pageBreaks'] as List<dynamic>? ?? [])
            .map((e) => PageBreak.fromJson(e as Map<String, dynamic>))
            .toList(),
        fullText: (json['fullText'] as String?) ?? '',
        extractionMethod: (json['extractionMethod'] as String?) ?? 'local-pdf',
        embeddedLinks: (json['embeddedLinks'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'fileSize': fileSize,
        'uploadedAt': uploadedAt,
        'pageCount': pageCount,
        'wordCount': wordCount,
        'pages': pages.map((p) => p.toJson()).toList(),
        'pageBreaks': pageBreaks.map((pb) => pb.toJson()).toList(),
        'fullText': fullText,
        'extractionMethod': extractionMethod,
        'embeddedLinks': embeddedLinks,
      };
}

class ExternalLinkItem {
  final String id;
  final String title;
  final String description;
  final String url;
  final String origin;
  final String? authorsOrSource;

  const ExternalLinkItem({
    required this.id,
    required this.title,
    required this.description,
    required this.url,
    required this.origin,
    this.authorsOrSource,
  });

  factory ExternalLinkItem.fromJson(Map<String, dynamic> json) =>
      ExternalLinkItem(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        description: (json['description'] as String?) ?? '',
        url: (json['url'] as String?) ?? '',
        origin: (json['origin'] as String?) ?? 'offline_reference',
        authorsOrSource: json['authorsOrSource'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'url': url,
        'origin': origin,
        if (authorsOrSource != null) 'authorsOrSource': authorsOrSource,
      };
}

class SourceExcerpt {
  final String documentName;
  final int pageNumber;
  final String quote;

  const SourceExcerpt({
    required this.documentName,
    required this.pageNumber,
    required this.quote,
  });

  factory SourceExcerpt.fromJson(Map<String, dynamic> json) => SourceExcerpt(
        documentName: (json['documentName'] as String?) ?? '',
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        quote: (json['quote'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'documentName': documentName,
        'pageNumber': pageNumber,
        'quote': quote,
      };
}

class ExtractedCitationStub {
  final String rawCitation;
  final String title;
  final String authorsOrVenue;
  final String searchQuery;

  const ExtractedCitationStub({
    required this.rawCitation,
    required this.title,
    required this.authorsOrVenue,
    required this.searchQuery,
  });

  factory ExtractedCitationStub.fromJson(Map<String, dynamic> json) =>
      ExtractedCitationStub(
        rawCitation: (json['rawCitation'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        authorsOrVenue: (json['authorsOrVenue'] as String?) ?? '',
        searchQuery: (json['searchQuery'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'rawCitation': rawCitation,
        'title': title,
        'authorsOrVenue': authorsOrVenue,
        'searchQuery': searchQuery,
      };
}

class SubCategory {
  final String id;
  final String title;
  final String summary;
  final List<String> keyFindings;
  final List<SourceExcerpt> sourceExcerpts;
  final List<ExtractedCitationStub> extractedCitations;
  final List<ExternalLinkItem> resources;
  final List<ExternalLinkItem> citations;
  final bool enriched;

  const SubCategory({
    required this.id,
    required this.title,
    required this.summary,
    required this.keyFindings,
    required this.sourceExcerpts,
    required this.extractedCitations,
    required this.resources,
    required this.citations,
    required this.enriched,
  });

  factory SubCategory.fromJson(Map<String, dynamic> json) => SubCategory(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        keyFindings: (json['keyFindings'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        sourceExcerpts: (json['sourceExcerpts'] as List<dynamic>? ?? [])
            .map((e) => SourceExcerpt.fromJson(e as Map<String, dynamic>))
            .toList(),
        extractedCitations: (json['extractedCitations'] as List<dynamic>? ?? [])
            .map(
                (e) => ExtractedCitationStub.fromJson(e as Map<String, dynamic>))
            .toList(),
        resources: (json['resources'] as List<dynamic>? ?? [])
            .map((e) => ExternalLinkItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        citations: (json['citations'] as List<dynamic>? ?? [])
            .map((e) => ExternalLinkItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        enriched: (json['enriched'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'keyFindings': keyFindings,
        'sourceExcerpts': sourceExcerpts.map((e) => e.toJson()).toList(),
        'extractedCitations': extractedCitations.map((e) => e.toJson()).toList(),
        'resources': resources.map((e) => e.toJson()).toList(),
        'citations': citations.map((e) => e.toJson()).toList(),
        'enriched': enriched,
      };

  SubCategory copyWith({
    List<ExternalLinkItem>? resources,
    List<ExternalLinkItem>? citations,
    bool? enriched,
  }) =>
      SubCategory(
        id: id,
        title: title,
        summary: summary,
        keyFindings: keyFindings,
        sourceExcerpts: sourceExcerpts,
        extractedCitations: extractedCitations,
        resources: resources ?? this.resources,
        citations: citations ?? this.citations,
        enriched: enriched ?? this.enriched,
      );
}

class MainCategory {
  final String id;
  final String title;
  final String summary;
  final List<SubCategory> subCategories;

  const MainCategory({
    required this.id,
    required this.title,
    required this.summary,
    required this.subCategories,
  });

  factory MainCategory.fromJson(Map<String, dynamic> json) => MainCategory(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        subCategories: (json['subCategories'] as List<dynamic>? ?? [])
            .map((e) => SubCategory.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'subCategories': subCategories.map((e) => e.toJson()).toList(),
      };

  MainCategory copyWith({List<SubCategory>? subCategories}) => MainCategory(
        id: id,
        title: title,
        summary: summary,
        subCategories: subCategories ?? this.subCategories,
      );
}

class TaxonomyResult {
  final String corpusSummary;
  final String generatedAt;
  final List<MainCategory> categories;

  const TaxonomyResult({
    required this.corpusSummary,
    required this.generatedAt,
    required this.categories,
  });

  factory TaxonomyResult.fromJson(Map<String, dynamic> json) => TaxonomyResult(
        corpusSummary: (json['corpusSummary'] as String?) ?? '',
        generatedAt: (json['generatedAt'] as String?) ?? '',
        categories: (json['categories'] as List<dynamic>? ?? [])
            .map((e) => MainCategory.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'corpusSummary': corpusSummary,
        'generatedAt': generatedAt,
        'categories': categories.map((e) => e.toJson()).toList(),
      };

  TaxonomyResult copyWith({List<MainCategory>? categories}) => TaxonomyResult(
        corpusSummary: corpusSummary,
        generatedAt: generatedAt,
        categories: categories ?? this.categories,
      );
}

class AbstractSections {
  final String background;
  final String objective;
  final String methods;
  final String results;
  final String conclusion;

  const AbstractSections({
    required this.background,
    required this.objective,
    required this.methods,
    required this.results,
    required this.conclusion,
  });

  factory AbstractSections.fromJson(Map<String, dynamic> json) =>
      AbstractSections(
        background: (json['background'] as String?) ?? '',
        objective: (json['objective'] as String?) ?? '',
        methods: (json['methods'] as String?) ?? '',
        results: (json['results'] as String?) ?? '',
        conclusion: (json['conclusion'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'background': background,
        'objective': objective,
        'methods': methods,
        'results': results,
        'conclusion': conclusion,
      };
}

class AbstractResult {
  final String id;
  final String sourceLabel;
  final String style;
  final int targetWords;
  final String suggestedTitle;
  final String abstractText;
  final int wordCount;
  final AbstractSections sections;
  final List<String> keywords;
  final String generatedAt;

  const AbstractResult({
    required this.id,
    required this.sourceLabel,
    required this.style,
    required this.targetWords,
    required this.suggestedTitle,
    required this.abstractText,
    required this.wordCount,
    required this.sections,
    required this.keywords,
    required this.generatedAt,
  });

  factory AbstractResult.fromJson(Map<String, dynamic> json) => AbstractResult(
        id: (json['id'] as String?) ?? '',
        sourceLabel: (json['sourceLabel'] as String?) ?? '',
        style: (json['style'] as String?) ?? 'structured',
        targetWords: (json['targetWords'] as num?)?.toInt() ?? 250,
        suggestedTitle: (json['suggestedTitle'] as String?) ?? '',
        abstractText: (json['abstractText'] as String?) ?? '',
        wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
        sections: AbstractSections.fromJson(
            (json['sections'] as Map<String, dynamic>?) ?? {}),
        keywords: (json['keywords'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        generatedAt: (json['generatedAt'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourceLabel': sourceLabel,
        'style': style,
        'targetWords': targetWords,
        'suggestedTitle': suggestedTitle,
        'abstractText': abstractText,
        'wordCount': wordCount,
        'sections': sections.toJson(),
        'keywords': keywords,
        'generatedAt': generatedAt,
      };
}

class TextCoordinates {
  final int? page;
  final int paragraph;
  final int line;
  final int endLine;
  final int startCol;
  final int endCol;
  final int startOffset;
  final int endOffset;

  const TextCoordinates({
    this.page,
    required this.paragraph,
    required this.line,
    required this.endLine,
    required this.startCol,
    required this.endCol,
    required this.startOffset,
    required this.endOffset,
  });

  factory TextCoordinates.fromJson(Map<String, dynamic> json) =>
      TextCoordinates(
        page: (json['page'] as num?)?.toInt(),
        paragraph: (json['paragraph'] as num?)?.toInt() ?? 1,
        line: (json['line'] as num?)?.toInt() ?? 1,
        endLine: (json['endLine'] as num?)?.toInt() ?? 1,
        startCol: (json['startCol'] as num?)?.toInt() ?? 1,
        endCol: (json['endCol'] as num?)?.toInt() ?? 1,
        startOffset: (json['startOffset'] as num?)?.toInt() ?? 0,
        endOffset: (json['endOffset'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        if (page != null) 'page': page,
        'paragraph': paragraph,
        'line': line,
        'endLine': endLine,
        'startCol': startCol,
        'endCol': endCol,
        'startOffset': startOffset,
        'endOffset': endOffset,
      };
}

class ThesisIssue {
  final String id;
  final String type;
  final String originalText;
  final String suggestedText;
  final String explanation;
  final String? tenseNote;
  final TextCoordinates coordinates;
  final String status;

  const ThesisIssue({
    required this.id,
    required this.type,
    required this.originalText,
    required this.suggestedText,
    required this.explanation,
    this.tenseNote,
    required this.coordinates,
    required this.status,
  });

  String get typeLabel {
    switch (type) {
      case 'tense':
        return 'Tense Shift';
      case 'agreement':
        return 'Agreement';
      case 'punctuation':
        return 'Punctuation';
      case 'clarity':
        return 'Academic Clarity';
      default:
        return 'Grammar';
    }
  }

  factory ThesisIssue.fromJson(Map<String, dynamic> json) => ThesisIssue(
        id: (json['id'] as String?) ?? '',
        type: (json['type'] as String?) ?? 'grammar',
        originalText: (json['originalText'] as String?) ?? '',
        suggestedText: (json['suggestedText'] as String?) ?? '',
        explanation: (json['explanation'] as String?) ?? '',
        tenseNote: json['tenseNote'] as String?,
        coordinates: TextCoordinates.fromJson(
            (json['coordinates'] as Map<String, dynamic>?) ?? {}),
        status: (json['status'] as String?) ?? 'pending',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'originalText': originalText,
        'suggestedText': suggestedText,
        'explanation': explanation,
        if (tenseNote != null) 'tenseNote': tenseNote,
        'coordinates': coordinates.toJson(),
        'status': status,
      };

  ThesisIssue copyWith({
    TextCoordinates? coordinates,
    String? status,
  }) =>
      ThesisIssue(
        id: id,
        type: type,
        originalText: originalText,
        suggestedText: suggestedText,
        explanation: explanation,
        tenseNote: tenseNote,
        coordinates: coordinates ?? this.coordinates,
        status: status ?? this.status,
      );
}

class ThesisReviewSession {
  final String sourceLabel;
  final String originalText;
  final String currentText;
  final List<PageBreak> pageBreaks;
  final List<ThesisIssue> issues;
  final String? auditedAt;

  const ThesisReviewSession({
    required this.sourceLabel,
    required this.originalText,
    required this.currentText,
    required this.pageBreaks,
    required this.issues,
    this.auditedAt,
  });

  factory ThesisReviewSession.empty() => const ThesisReviewSession(
        sourceLabel: 'Manuscript Draft',
        originalText: '',
        currentText: '',
        pageBreaks: [],
        issues: [],
      );

  factory ThesisReviewSession.fromJson(Map<String, dynamic> json) =>
      ThesisReviewSession(
        sourceLabel: (json['sourceLabel'] as String?) ?? 'Manuscript Draft',
        originalText: (json['originalText'] as String?) ?? '',
        currentText: (json['currentText'] as String?) ?? '',
        pageBreaks: (json['pageBreaks'] as List<dynamic>? ?? [])
            .map((e) => PageBreak.fromJson(e as Map<String, dynamic>))
            .toList(),
        issues: (json['issues'] as List<dynamic>? ?? [])
            .map((e) => ThesisIssue.fromJson(e as Map<String, dynamic>))
            .toList(),
        auditedAt: json['auditedAt'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'sourceLabel': sourceLabel,
        'originalText': originalText,
        'currentText': currentText,
        'pageBreaks': pageBreaks.map((e) => e.toJson()).toList(),
        'issues': issues.map((e) => e.toJson()).toList(),
        if (auditedAt != null) 'auditedAt': auditedAt,
      };

  ThesisReviewSession copyWith({
    String? sourceLabel,
    String? originalText,
    String? currentText,
    List<PageBreak>? pageBreaks,
    List<ThesisIssue>? issues,
    String? auditedAt,
  }) =>
      ThesisReviewSession(
        sourceLabel: sourceLabel ?? this.sourceLabel,
        originalText: originalText ?? this.originalText,
        currentText: currentText ?? this.currentText,
        pageBreaks: pageBreaks ?? this.pageBreaks,
        issues: issues ?? this.issues,
        auditedAt: auditedAt ?? this.auditedAt,
      );
}
