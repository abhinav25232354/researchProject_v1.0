import React, { useMemo, useRef, useState } from 'react';
import {
  FileText,
  Sparkles,
  Copy,
  Check,
  Download,
  Upload,
  Loader2,
} from 'lucide-react';
import type { AbstractResult, ResearchDocument } from '../types/research.ts';
import { triggerFileDownload } from '../utils/workspaceStorage.ts';

interface AbstractViewProps {
  documents: ResearchDocument[];
  sourceDocId: string;
  sourceText: string;
  abstractResult: AbstractResult | null;
  isGenerating: boolean;
  isExtractingPdf: boolean;
  onChangeSourceDoc: (docId: string, text: string) => void;
  onChangeSourceText: (text: string) => void;
  onUploadSinglePdfForAbstract: (file: File) => Promise<void>;
  onGenerateAbstract: (params: {
    text: string;
    style: 'structured' | 'paragraph';
    targetWords: number;
    sourceLabel: string;
  }) => Promise<void>;
}

export const AbstractView: React.FC<AbstractViewProps> = ({
  documents,
  sourceDocId,
  sourceText,
  abstractResult,
  isGenerating,
  isExtractingPdf,
  onChangeSourceDoc,
  onChangeSourceText,
  onUploadSinglePdfForAbstract,
  onGenerateAbstract,
}) => {
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [style, setStyle] = useState<'structured' | 'paragraph'>(
    abstractResult?.style ?? 'structured'
  );
  const [targetWords, setTargetWords] = useState<number>(
    abstractResult?.targetWords ?? 250
  );
  const [copied, setCopied] = useState(false);

  const selectedDoc = useMemo(
    () => documents.find((d) => d.id === sourceDocId) || null,
    [documents, sourceDocId]
  );

  const activeWordCount = useMemo(() => {
    const trimmed = sourceText.trim();
    if (!trimmed) return 0;
    return trimmed.split(/\s+/).length;
  }, [sourceText]);

  const handleCopy = async () => {
    if (!abstractResult) return;
    const textToCopy = `${abstractResult.suggestedTitle}\n\n${abstractResult.abstractText}\n\nKeywords: ${abstractResult.keywords.join(', ')}`;
    await navigator.clipboard.writeText(textToCopy);
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  const handleExportAbstract = () => {
    if (!abstractResult) return;
    const md = [
      `# ${abstractResult.suggestedTitle}`,
      '',
      '## Abstract',
      abstractResult.abstractText,
      '',
      `Keywords: ${abstractResult.keywords.join(', ')}`,
      '',
      '## Structural Breakdown',
      `- **Background:** ${abstractResult.sections.background}`,
      `- **Objective:** ${abstractResult.sections.objective}`,
      `- **Methods:** ${abstractResult.sections.methods}`,
      `- **Results:** ${abstractResult.sections.results}`,
      `- **Conclusion:** ${abstractResult.sections.conclusion}`,
    ].join('\n');
    triggerFileDownload(md, 'research-abstract.md', 'text/markdown;charset=utf-8');
  };

  return (
    <div className="space-y-6">
      {/* Header & Controls */}
      <section className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 flex flex-col xl:flex-row xl:items-center justify-between gap-5">
        <div className="space-y-1 max-w-2xl">
          <p className="text-xs font-medium tracking-wider uppercase text-[#57534E]">
            Completed Research Summarizer
          </p>
          <h1 className="text-xl sm:text-2xl lg:text-3xl font-medium text-[#1C1917]">
            Make Abstract from Completed Research
          </h1>
          <p className="text-sm text-[#57534E] leading-relaxed">
            Select an uploaded completed paper or paste your full manuscript below, choose your format and word target, and generate a publication-ready abstract.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5 sm:gap-3 shrink-0">
          <div className="flex items-center p-1 rounded-md bg-[#F3EFE6] border border-[#E4DEC9]">
            <button
              type="button"
              onClick={() => setStyle('structured')}
              className={`min-h-[36px] px-3 py-1.5 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                style === 'structured'
                  ? 'bg-white text-[#1C1917] shadow-xs'
                  : 'text-[#57534E] hover:text-[#1C1917]'
              }`}
            >
              Structured IMRaD
            </button>
            <button
              type="button"
              onClick={() => setStyle('paragraph')}
              className={`min-h-[36px] px-3 py-1.5 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                style === 'paragraph'
                  ? 'bg-white text-[#1C1917] shadow-xs'
                  : 'text-[#57534E] hover:text-[#1C1917]'
              }`}
            >
              Single Paragraph
            </button>
          </div>

          <div className="flex items-center p-1 rounded-md bg-[#F3EFE6] border border-[#E4DEC9] font-mono tabular-nums">
            {[150, 250, 350].map((len) => (
              <button
                key={len}
                type="button"
                onClick={() => setTargetWords(len)}
                className={`min-h-[36px] px-2.5 py-1.5 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                  targetWords === len
                    ? 'bg-white text-[#1C1917] shadow-xs'
                    : 'text-[#57534E] hover:text-[#1C1917]'
                }`}
              >
                {len}w
              </button>
            ))}
          </div>

          <button
            type="button"
            disabled={isGenerating || activeWordCount < 20}
            onClick={() =>
              void onGenerateAbstract({
                text: sourceText,
                style,
                targetWords,
                sourceLabel: selectedDoc?.fileName || 'Pasted Manuscript',
              })
            }
            className="w-full sm:w-auto min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-medium rounded-md bg-[#1E3A8A] text-white hover:bg-[#172D6B] disabled:opacity-50 transition-colors cursor-pointer whitespace-nowrap shrink-0"
          >
            {isGenerating ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <Sparkles className="w-4 h-4" />
            )}
            <span>{isGenerating ? 'Drafting Abstract...' : 'Make Abstract'}</span>
          </button>
        </div>
      </section>

      {/* Split Input + Output */}
      <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        <div className="lg:col-span-6 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden">
          <div className="px-4 sm:px-5 py-3.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/50 flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-2">
              <FileText className="w-4 h-4 text-[#57534E]" />
              <span className="text-sm font-semibold text-[#1C1917]">
                Full Research Input
              </span>
              <span className="text-xs text-[#57534E] font-mono tabular-nums">
                · {activeWordCount.toLocaleString()} words
              </span>
            </div>

            <div className="flex flex-wrap items-center gap-2 w-full sm:w-auto">
              <select
                value={sourceDocId}
                onChange={(e) => {
                  const id = e.target.value;
                  if (id === 'custom') {
                    onChangeSourceDoc('custom', sourceText);
                  } else {
                    const doc = documents.find((d) => d.id === id);
                    if (doc) onChangeSourceDoc(doc.id, doc.fullText);
                  }
                }}
                aria-label="Choose source document for abstract"
                className="flex-1 sm:flex-initial px-2.5 py-2 sm:py-1.5 text-xs rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] max-w-[200px] truncate focus:outline-none focus:border-[#1E3A8A]"
              >
                <option value="custom">Pasted / Custom Text</option>
                {documents.map((doc) => (
                  <option key={doc.id} value={doc.id}>
                    {doc.fileName}
                  </option>
                ))}
              </select>

              <input
                ref={fileInputRef}
                type="file"
                accept="application/pdf,.pdf"
                className="hidden"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (file) void onUploadSinglePdfForAbstract(file);
                  e.target.value = '';
                }}
              />
              <button
                type="button"
                disabled={isExtractingPdf}
                onClick={() => fileInputRef.current?.click()}
                className="min-h-[38px] inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] hover:text-[#1E3A8A] transition-colors cursor-pointer whitespace-nowrap shrink-0"
              >
                {isExtractingPdf ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <Upload className="w-3.5 h-3.5" />
                )}
                <span>Upload PDF</span>
              </button>
            </div>
          </div>

          <div className="p-4">
            <textarea
              value={sourceText}
              onChange={(e) => onChangeSourceText(e.target.value)}
              placeholder="Paste your completed research paper, findings, and conclusion here—or select/upload a PDF above..."
              rows={14}
              className="w-full rounded-md border border-[#E4DEC9] bg-[#FBF9F5] p-3.5 sm:p-4 text-sm leading-relaxed text-[#1C1917] placeholder:text-[#A8A29E] focus:outline-none focus:border-[#1E3A8A] resize-y lg:min-h-[420px]"
              style={{ fontFamily: 'var(--font-serif)' }}
            />
          </div>
        </div>

        <div className="lg:col-span-6 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden">
          <div className="px-4 sm:px-5 py-3.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/50 flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-2 text-sm font-semibold text-[#1C1917]">
              <span>Generated Abstract</span>
              {abstractResult && (
                <span className="text-xs font-normal text-[#57534E] font-mono tabular-nums">
                  · {abstractResult.wordCount} words
                </span>
              )}
            </div>

            {abstractResult && (
              <div className="flex items-center gap-2 shrink-0">
                <button
                  type="button"
                  onClick={() => void handleCopy()}
                  className="min-h-[38px] inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] cursor-pointer whitespace-nowrap"
                >
                  {copied ? (
                    <Check className="w-3.5 h-3.5 text-[#14532D]" />
                  ) : (
                    <Copy className="w-3.5 h-3.5" />
                  )}
                  <span>{copied ? 'Copied' : 'Copy'}</span>
                </button>
                <button
                  type="button"
                  onClick={handleExportAbstract}
                  className="min-h-[38px] inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] cursor-pointer whitespace-nowrap"
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Export .md</span>
                </button>
              </div>
            )}
          </div>

          {!abstractResult ? (
            <div className="p-8 sm:p-12 text-center space-y-2">
              <p className="text-base font-medium text-[#1C1917]">
                Ready to Synthesize
              </p>
              <p className="text-sm text-[#57534E] max-w-sm mx-auto leading-relaxed">
                Load your completed research paper and tap Make Abstract to produce a structured academic summary.
              </p>
            </div>
          ) : (
            <div className="p-5 sm:p-6 lg:p-8 space-y-6">
              <div className="space-y-1.5 border-b border-[#E4DEC9] pb-4">
                <div className="text-xs text-[#57534E]">
                  <span>{abstractResult.sourceLabel}</span>
                  <span aria-hidden="true" className="mx-2">·</span>
                  <span>
                    {abstractResult.style === 'structured'
                      ? 'Structured IMRaD'
                      : 'Single Paragraph'}
                  </span>
                </div>
                <h2 className="text-xl sm:text-2xl font-medium text-[#1C1917]">
                  {abstractResult.suggestedTitle}
                </h2>
              </div>

              <div
                className="text-[15px] leading-[1.8] text-[#1C1917] whitespace-pre-wrap max-w-prose"
                style={{ fontFamily: 'var(--font-serif)' }}
              >
                {abstractResult.abstractText}
              </div>

              {abstractResult.keywords.length > 0 && (
                <div className="text-xs text-[#57534E] border-t border-[#E4DEC9] pt-4">
                  <span className="font-semibold text-[#1C1917] mr-2">
                    Keywords:
                  </span>
                  <span>{abstractResult.keywords.join(' · ')}</span>
                </div>
              )}

              <div className="border-t border-[#E4DEC9] pt-5 space-y-3">
                <h3 className="text-xs font-semibold uppercase tracking-wider text-[#57534E]">
                  Sectional Breakdown
                </h3>
                <dl className="space-y-3 text-sm">
                  {(
                    [
                      ['Background', abstractResult.sections.background],
                      ['Objective', abstractResult.sections.objective],
                      ['Methods', abstractResult.sections.methods],
                      ['Results', abstractResult.sections.results],
                      ['Conclusion', abstractResult.sections.conclusion],
                    ] as const
                  ).map(([label, value]) => (
                    <div
                      key={label}
                      className="grid grid-cols-1 sm:grid-cols-12 gap-1 sm:gap-4"
                    >
                      <dt className="sm:col-span-3 font-medium text-[#57534E]">
                        {label}
                      </dt>
                      <dd className="sm:col-span-9 text-[#1C1917] leading-relaxed">
                        {value}
                      </dd>
                    </div>
                  ))}
                </dl>
              </div>
            </div>
          )}
        </div>
      </section>
    </div>
  );
};
