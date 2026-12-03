export interface PageBreak {
  pageNumber: number;
  startOffset: number;
  endOffset: number;
}

export interface ExtractedPage {
  pageNumber: number;
  text: string;
}

export interface ResearchDocument {
  id: string;
  fileName: string;
  fileSize: number;
  uploadedAt: string;
  pageCount: number;
  wordCount: number;
  pages: ExtractedPage[];
  pageBreaks: PageBreak[];
  fullText: string;
  embeddedLinks: string[];
  extractionMethod: 'parser' | 'vision';
}

export interface ExternalLinkItem {
  id: string;
  title: string;
  description: string;
  url: string;
  origin: 'pdf_extracted' | 'offline_reference';
  authorsOrSource?: string;
}

export interface SourceExcerpt {
  documentName: string;
  pageNumber: number;
  quote: string;
}

export interface ExtractedCitationStub {
  rawCitation: string;
  title: string;
  authorsOrVenue: string;
  searchQuery: string;
}

export interface SubCategory {
  id: string;
  title: string;
  summary: string;
  keyFindings: string[];
  sourceExcerpts: SourceExcerpt[];
  extractedCitations: ExtractedCitationStub[];
  resources: ExternalLinkItem[];
  citations: ExternalLinkItem[];
  enriched: boolean;
}

export interface MainCategory {
  id: string;
  title: string;
  summary: string;
  subCategories: SubCategory[];
}

export interface TaxonomyResult {
  corpusSummary: string;
  generatedAt: string;
  categories: MainCategory[];
}

export interface AbstractSections {
  background: string;
  objective: string;
  methods: string;
  results: string;
  conclusion: string;
}

export interface AbstractResult {
  id: string;
  sourceLabel: string;
  style: 'structured' | 'paragraph';
  targetWords: number;
  suggestedTitle: string;
  abstractText: string;
  wordCount: number;
  sections: AbstractSections;
  keywords: string[];
  generatedAt: string;
}

export type ThesisIssueType =
  | 'grammar'
  | 'tense'
  | 'agreement'
  | 'punctuation'
  | 'clarity';

export interface TextCoordinates {
  page?: number;
  paragraph: number;
  line: number;
  endLine: number;
  startCol: number;
  endCol: number;
  startOffset: number;
  endOffset: number;
}

export interface ThesisIssue {
  id: string;
  type: ThesisIssueType;
  originalText: string;
  suggestedText: string;
  explanation: string;
  tenseNote?: string;
  coordinates: TextCoordinates;
  status: 'pending' | 'approved' | 'skipped';
}

export interface ThesisReviewSession {
  sourceLabel: string;
  originalText: string;
  currentText: string;
  pageBreaks: PageBreak[];
  issues: ThesisIssue[];
  auditedAt: string | null;
}

export interface OllamaStatus {
  connected: boolean;
  baseUrl: string;
  models: string[];
  activeModel: string;
  hint?: string;
}

export interface FriendlyNotice {
  title: string;
  message: string;
  hint?: string;
  actionType?: 'ollama_settings';
}

export interface WorkspaceState {
  documents: ResearchDocument[];
  taxonomy: TaxonomyResult | null;
  abstractDraftSourceText: string;
  abstractDraftSourceDocId: string;
  abstractResult: AbstractResult | null;
  thesisSession: ThesisReviewSession;
  ollamaUrl: string;
  ollamaModel: string;
}
