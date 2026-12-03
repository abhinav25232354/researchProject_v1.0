import React, { useMemo, useRef, useState } from 'react';
import {
  FileText,
  Upload,
  Trash2,
  BookOpen,
  Sparkles,
  Search,
  ArrowRight,
  Loader2,
  FileCheck2,
} from 'lucide-react';
import type { ResearchDocument } from '../types/research.ts';

interface DocumentsViewProps {
  documents: ResearchDocument[];
  isExtracting: boolean;
  isCategorizing: boolean;
  onUploadPdfs: (files: File[]) => Promise<void>;
  onRemoveDocument: (docId: string) => void;
  onCategorizeAll: () => Promise<void>;
  onSendToAbstract: (doc: ResearchDocument) => void;
  onSendToThesis: (doc: ResearchDocument) => void;
}

function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

export const DocumentsView: React.FC<DocumentsViewProps> = ({
  documents,
  isExtracting,
  isCategorizing,
  onUploadPdfs,
  onRemoveDocument,
  onCategorizeAll,
  onSendToAbstract,
  onSendToThesis,
}) => {
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [isDragging, setIsDragging] = useState(false);
  const [selectedDocId, setSelectedDocId] = useState<string | null>(
    documents[0]?.id ?? null
  );
  const [selectedPage, setSelectedPage] = useState<number | 'all'>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [mobilePane, setMobilePane] = useState<'files' | 'reader'>('files');

  const activeDoc = useMemo(() => {
    if (documents.length === 0) return null;
    return documents.find((d) => d.id === selectedDocId) || documents[0];
  }, [documents, selectedDocId]);

  const handleFiles = async (fileList: FileList | null) => {
    if (!fileList || fileList.length === 0) return;
    const pdfs = Array.from(fileList).filter(
      (f) => f.type === 'application/pdf' || f.name.toLowerCase().endsWith('.pdf')
    );
    if (pdfs.length === 0) return;
    await onUploadPdfs(pdfs);
    setSelectedPage('all');
  };

  const filteredPages = useMemo(() => {
    if (!activeDoc) return [];
    const base =
      selectedPage === 'all'
        ? activeDoc.pages
        : activeDoc.pages.filter((p) => p.pageNumber === selectedPage);
    if (!searchQuery.trim()) return base;
    const q = searchQuery.toLowerCase();
    return base.filter((p) => p.text.toLowerCase().includes(q));
  }, [activeDoc, selectedPage, searchQuery]);

  const totalWords = useMemo(
    () => documents.reduce((sum, d) => sum + d.wordCount, 0),
    [documents]
  );
  const totalPages = useMemo(
    () => documents.reduce((sum, d) => sum + d.pageCount, 0),
    [documents]
  );

  return (
    <div className="space-y-6 lg:space-y-8">
      {/* Upload & Corpus Action Bar */}
      <section className="grid grid-cols-1 lg:grid-cols-12 gap-4 sm:gap-6 items-stretch">
        <div
          onDragOver={(e) => {
            e.preventDefault();
            setIsDragging(true);
          }}
          onDragLeave={() => setIsDragging(false)}
          onDrop={(e) => {
            e.preventDefault();
            setIsDragging(false);
            void handleFiles(e.dataTransfer.files);
          }}
          className={`lg:col-span-8 rounded-lg border transition-colors p-5 sm:p-6 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-5 ${
            isDragging
              ? 'border-[#1E3A8A] bg-[#1E3A8A]/5'
              : 'border-[#E4DEC9] bg-white'
          }`}
        >
          <div className="space-y-1.5 max-w-xl">
            <p className="text-xs font-medium tracking-wider uppercase text-[#57534E]">
              Multi-Document Ingestion
            </p>
            <h1 className="text-xl sm:text-2xl lg:text-3xl font-medium text-[#1C1917] leading-tight">
              Upload Research PDFs for Text Extraction
            </h1>
            <p className="text-sm text-[#57534E] leading-relaxed">
              Add one or more papers, chapters, or completed manuscripts. Text is extracted page by page for categorization, citation lookup, abstract drafting, and thesis refinement.
            </p>
          </div>

          <div className="w-full sm:w-auto flex items-center gap-3 shrink-0">
            <input
              ref={fileInputRef}
              type="file"
              accept="application/pdf,.pdf"
              multiple
              className="hidden"
              onChange={(e) => {
                void handleFiles(e.target.files);
                e.target.value = '';
              }}
            />
            <button
              type="button"
              disabled={isExtracting}
              onClick={() => fileInputRef.current?.click()}
              className="w-full sm:w-auto min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-medium rounded-md bg-[#1E3A8A] text-white hover:bg-[#172D6B] disabled:opacity-60 transition-colors cursor-pointer whitespace-nowrap shrink-0"
            >
              {isExtracting ? (
                <Loader2 className="w-4 h-4 animate-spin" />
              ) : (
                <Upload className="w-4 h-4" />
              )}
              <span>{isExtracting ? 'Extracting PDFs...' : 'Select PDF Files'}</span>
            </button>
          </div>
        </div>

        {/* Corpus Synthesis Action */}
        <div className="lg:col-span-4 rounded-lg border border-[#E4DEC9] bg-[#F3EFE6]/70 p-5 sm:p-6 flex flex-col justify-between gap-4">
          <div className="space-y-1">
            <p className="text-xs font-medium tracking-wider uppercase text-[#57534E]">
              Corpus Overview
            </p>
            <div className="flex flex-wrap items-baseline gap-2.5 text-sm text-[#1C1917] font-mono tabular-nums">
              <span>{documents.length} PDF{documents.length === 1 ? '' : 's'}</span>
              <span aria-hidden="true" className="text-[#A8A29E]">·</span>
              <span>{totalPages} pages</span>
              <span aria-hidden="true" className="text-[#A8A29E]">·</span>
              <span>{totalWords.toLocaleString()} words</span>
            </div>
            <p className="text-xs text-[#57534E] pt-1 leading-relaxed">
              Organize all uploaded documents into Main &amp; Sub-Categories with verified resource and citation links.
            </p>
          </div>

          <button
            type="button"
            disabled={documents.length === 0 || isCategorizing || isExtracting}
            onClick={() => void onCategorizeAll()}
            className="w-full min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-medium rounded-md border border-[#1E3A8A] bg-white text-[#1E3A8A] hover:bg-[#1E3A8A] hover:text-white disabled:opacity-45 disabled:hover:bg-white disabled:hover:text-[#1E3A8A] transition-colors cursor-pointer whitespace-nowrap shrink-0"
          >
            {isCategorizing ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <Sparkles className="w-4 h-4" />
            )}
            <span>
              {isCategorizing
                ? 'Categorizing & Researching...'
                : 'Categorize & Find Sources'}
            </span>
            {!isCategorizing && <ArrowRight className="w-4 h-4" />}
          </button>
        </div>
      </section>

      {documents.length === 0 ? (
        <div className="rounded-lg border border-dashed border-[#D6CEBE] bg-white/70 p-8 sm:p-12 text-center space-y-3">
          <BookOpen className="w-8 h-8 text-[#78716C] mx-auto" />
          <h2 className="text-xl font-medium text-[#1C1917]">
            No Research PDFs Loaded Yet
          </h2>
          <p className="text-sm text-[#57534E] max-w-md mx-auto leading-relaxed">
            Tap Select PDF Files above to extract text, build your categorized bibliography, draft an abstract, or refine a completed thesis.
          </p>
        </div>
      ) : (
        <>
          {/* Responsive Switcher for Phone & Tablet (< lg) */}
          <div className="lg:hidden flex items-center p-1 rounded-lg bg-[#F3EFE6] border border-[#E4DEC9]">
            <button
              type="button"
              onClick={() => setMobilePane('files')}
              className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap ${
                mobilePane === 'files'
                  ? 'bg-white text-[#1C1917]'
                  : 'text-[#57534E]'
              }`}
            >
              Documents ({documents.length})
            </button>
            <button
              type="button"
              onClick={() => setMobilePane('reader')}
              className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap ${
                mobilePane === 'reader'
                  ? 'bg-white text-[#1C1917]'
                  : 'text-[#57534E]'
              }`}
            >
              Extracted Text Reader
            </button>
          </div>

          <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
            {/* Document Index Rail */}
            <div
              className={`lg:col-span-4 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden ${
                mobilePane === 'files' ? 'block' : 'hidden lg:block'
              }`}
            >
              <div className="px-5 py-3.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/50 flex items-center justify-between">
                <h2 className="text-sm font-semibold text-[#1C1917] font-sans">
                  Extracted Documents
                </h2>
                <span className="text-xs text-[#57534E] font-mono tabular-nums">
                  {documents.length} loaded
                </span>
              </div>

              <div className="divide-y divide-[#E4DEC9]">
                {documents.map((doc) => {
                  const isActive = activeDoc?.id === doc.id;
                  return (
                    <div
                      key={doc.id}
                      className={`p-4 transition-colors ${
                        isActive ? 'bg-[#F3EFE6]/70' : 'hover:bg-[#FBF9F5]'
                      }`}
                    >
                      <button
                        type="button"
                        onClick={() => {
                          setSelectedDocId(doc.id);
                          setSelectedPage('all');
                          setMobilePane('reader');
                        }}
                        className="w-full text-left cursor-pointer group min-h-[44px]"
                      >
                        <div className="flex items-start gap-2.5 min-w-0">
                          <FileText
                            className={`w-4 h-4 mt-0.5 shrink-0 ${
                              isActive ? 'text-[#1E3A8A]' : 'text-[#78716C]'
                            }`}
                          />
                          <span
                            className={`text-sm font-medium break-words ${
                              isActive
                                ? 'text-[#1E3A8A]'
                                : 'text-[#1C1917] group-hover:text-[#1E3A8A]'
                            }`}
                          >
                            {doc.fileName}
                          </span>
                        </div>

                        <div className="mt-1.5 pl-6.5 flex flex-wrap items-center gap-1.5 text-xs text-[#57534E] font-mono tabular-nums">
                          <span>{doc.pageCount} pp</span>
                          <span aria-hidden="true">·</span>
                          <span>{doc.wordCount.toLocaleString()} words</span>
                          <span aria-hidden="true">·</span>
                          <span>{formatBytes(doc.fileSize)}</span>
                          <span aria-hidden="true">·</span>
                          <span className="font-sans">
                            {doc.extractionMethod === 'vision' ? 'OCR Vision' : 'Text Layer'}
                          </span>
                        </div>
                      </button>

                      <div className="mt-3 pl-6.5 flex flex-wrap items-center gap-x-3 gap-y-2 text-xs">
                        <button
                          type="button"
                          onClick={() => onSendToAbstract(doc)}
                          className="min-h-[36px] sm:min-h-0 text-[#1E3A8A] hover:underline font-medium cursor-pointer whitespace-nowrap"
                        >
                          Make Abstract
                        </button>
                        <span aria-hidden="true" className="text-[#D6CEBE]">/</span>
                        <button
                          type="button"
                          onClick={() => onSendToThesis(doc)}
                          className="min-h-[36px] sm:min-h-0 text-[#1E3A8A] hover:underline font-medium cursor-pointer whitespace-nowrap"
                        >
                          Refine as Thesis
                        </button>
                        <span aria-hidden="true" className="text-[#D6CEBE]">/</span>
                        <button
                          type="button"
                          onClick={() => onRemoveDocument(doc.id)}
                          className="min-h-[36px] sm:min-h-0 text-[#9A3412] hover:underline inline-flex items-center gap-1 cursor-pointer whitespace-nowrap"
                        >
                          <Trash2 className="w-3 h-3" />
                          <span>Remove</span>
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            {/* Extracted Text Reader */}
            {activeDoc && (
              <div
                className={`lg:col-span-8 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden ${
                  mobilePane === 'reader' ? 'block' : 'hidden lg:block'
                }`}
              >
                <div className="px-4 sm:px-6 py-4 border-b border-[#E4DEC9] bg-[#F3EFE6]/40 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2 text-xs text-[#57534E]">
                      <FileCheck2 className="w-3.5 h-3.5 text-[#14532D] shrink-0" />
                      <span>Extracted Text Viewer</span>
                      <span aria-hidden="true">·</span>
                      <span className="font-mono tabular-nums">
                        {activeDoc.pageCount} pages
                      </span>
                    </div>
                    <h3 className="text-base font-semibold text-[#1C1917] truncate mt-0.5">
                      {activeDoc.fileName}
                    </h3>
                  </div>

                  <div className="flex flex-wrap items-center gap-2.5 shrink-0">
                    <div className="relative flex-1 sm:flex-initial">
                      <Search className="w-3.5 h-3.5 text-[#78716C] absolute left-3 top-1/2 -translate-y-1/2" />
                      <input
                        type="text"
                        value={searchQuery}
                        onChange={(e) => setSearchQuery(e.target.value)}
                        placeholder="Filter pages..."
                        aria-label="Filter extracted pages"
                        className="pl-8 pr-3 py-2 sm:py-1.5 text-xs rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] placeholder:text-[#A8A29E] focus:outline-none focus:border-[#1E3A8A] w-full sm:w-44"
                      />
                    </div>

                    <select
                      value={selectedPage}
                      onChange={(e) =>
                        setSelectedPage(
                          e.target.value === 'all' ? 'all' : Number(e.target.value)
                        )
                      }
                      aria-label="Select PDF page"
                      className="px-3 py-2 sm:py-1.5 text-xs rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] font-mono tabular-nums focus:outline-none focus:border-[#1E3A8A]"
                    >
                      <option value="all">All Pages</option>
                      {activeDoc.pages.map((p) => (
                        <option key={p.pageNumber} value={p.pageNumber}>
                          Page {p.pageNumber}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div className="p-4 sm:p-6 lg:p-8 max-h-[65vh] lg:max-h-[680px] overflow-y-auto space-y-8">
                  {filteredPages.length === 0 ? (
                    <p className="text-sm text-[#57534E] py-8 text-center">
                      No extracted text matches your filter query.
                    </p>
                  ) : (
                    filteredPages.map((page) => (
                      <article key={page.pageNumber} className="max-w-prose mx-auto space-y-3">
                        <div className="flex items-center justify-between border-b border-[#E4DEC9] pb-1.5 text-xs text-[#57534E] font-mono tabular-nums">
                          <span>
                            Page {page.pageNumber} of {activeDoc.pageCount}
                          </span>
                          <span>
                            {page.text.trim().split(/\s+/).filter(Boolean).length} words
                          </span>
                        </div>
                        <div
                          className="text-[15px] leading-[1.75] text-[#1C1917] whitespace-pre-wrap break-words"
                          style={{ fontFamily: 'var(--font-serif)' }}
                        >
                          {page.text || '(No readable text detected on this page.)'}
                        </div>
                      </article>
                    ))
                  )}
                </div>
              </div>
            )}
          </section>
        </>
      )}
    </div>
  );
};
