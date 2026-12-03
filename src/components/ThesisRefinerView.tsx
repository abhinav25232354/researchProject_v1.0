import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Check,
  SkipForward,
  RotateCcw,
  Upload,
  Loader2,
  SpellCheck,
  ChevronLeft,
  ChevronRight,
  Copy,
  Download,
  AlertCircle,
  Clock,
  FileEdit,
} from 'lucide-react';
import type {
  ResearchDocument,
  ThesisIssue,
  ThesisIssueType,
  ThesisReviewSession,
} from '../types/research.ts';
import { triggerFileDownload } from '../utils/workspaceStorage.ts';

interface ThesisRefinerViewProps {
  documents: ResearchDocument[];
  session: ThesisReviewSession;
  isAuditing: boolean;
  isExtractingPdf: boolean;
  onUpdateText: (text: string, sourceLabel?: string) => void;
  onLoadDocumentAsThesis: (doc: ResearchDocument) => void;
  onUploadSinglePdfForThesis: (file: File) => Promise<void>;
  onRunAudit: () => Promise<void>;
  onApproveIssue: (issueId: string) => void;
  onSkipIssue: (issueId: string) => void;
  onUndoIssueDecision: (issueId: string) => void;
}

const ISSUE_TYPE_LABELS: Record<ThesisIssueType, string> = {
  grammar: 'Grammar',
  tense: 'Tense Shift',
  agreement: 'Agreement',
  punctuation: 'Punctuation',
  clarity: 'Academic Clarity',
};

type QueueFilter = 'pending' | 'all' | 'tense' | 'approved' | 'skipped';

interface LineSegment {
  text: string;
  issue?: ThesisIssue;
}

export const ThesisRefinerView: React.FC<ThesisRefinerViewProps> = ({
  documents,
  session,
  isAuditing,
  isExtractingPdf,
  onUpdateText,
  onLoadDocumentAsThesis,
  onUploadSinglePdfForThesis,
  onRunAudit,
  onApproveIssue,
  onSkipIssue,
  onUndoIssueDecision,
}) => {
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const activeHighlightRef = useRef<HTMLSpanElement | null>(null);
  const [editorMode, setEditorMode] = useState<'edit' | 'review'>(
    session.issues.length > 0 ? 'review' : 'edit'
  );
  const [mobilePane, setMobilePane] = useState<'manuscript' | 'queue'>(
    session.issues.length > 0 ? 'queue' : 'manuscript'
  );
  const [filter, setFilter] = useState<QueueFilter>('pending');
  const [activeIssueId, setActiveIssueId] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    if (session.issues.length > 0) {
      setEditorMode('review');
      setMobilePane('queue');
      const firstPending = session.issues.find((i) => i.status === 'pending');
      setActiveIssueId(firstPending?.id ?? session.issues[0].id);
    }
  }, [session.auditedAt]);

  const counts = useMemo(() => {
    let pending = 0;
    let tense = 0;
    let approved = 0;
    let skipped = 0;
    for (const issue of session.issues) {
      if (issue.status === 'pending') pending++;
      if (issue.status === 'approved') approved++;
      if (issue.status === 'skipped') skipped++;
      if (issue.type === 'tense') tense++;
    }
    return {
      all: session.issues.length,
      pending,
      tense,
      approved,
      skipped,
    };
  }, [session.issues]);

  const filteredIssues = useMemo(() => {
    if (filter === 'all') return session.issues;
    if (filter === 'tense') return session.issues.filter((i) => i.type === 'tense');
    return session.issues.filter((i) => i.status === filter);
  }, [session.issues, filter]);

  const activeIssue = useMemo(() => {
    if (filteredIssues.length === 0) {
      return session.issues.find((i) => i.id === activeIssueId) || null;
    }
    return (
      filteredIssues.find((i) => i.id === activeIssueId) ||
      filteredIssues[0]
    );
  }, [filteredIssues, session.issues, activeIssueId]);

  const activeIndexInFilter = useMemo(() => {
    if (!activeIssue) return -1;
    return filteredIssues.findIndex((i) => i.id === activeIssue.id);
  }, [filteredIssues, activeIssue]);

  useEffect(() => {
    if (editorMode === 'review' && activeHighlightRef.current) {
      activeHighlightRef.current.scrollIntoView({
        behavior: 'smooth',
        block: 'center',
      });
    }
  }, [activeIssue?.id, editorMode]);

  const wordCount = useMemo(() => {
    const trimmed = session.currentText.trim();
    return trimmed ? trimmed.split(/\s+/).length : 0;
  }, [session.currentText]);

  const renderedLines = useMemo(() => {
    const text = session.currentText;
    const rawLines = text.split('\n');
    const visibleIssues = session.issues.filter(
      (i) => i.status === 'pending' || i.status === 'approved'
    );

    const lineEntries: Array<{
      lineNumber: number;
      segments: LineSegment[];
    }> = [];

    let cursor = 0;
    for (let idx = 0; idx < rawLines.length; idx++) {
      const lineStr = rawLines[idx];
      const lineStart = cursor;
      const lineEnd = cursor + lineStr.length;

      const intersecting = visibleIssues
        .filter(
          (issue) =>
            issue.coordinates.endOffset > lineStart &&
            issue.coordinates.startOffset < lineEnd
        )
        .sort((a, b) => a.coordinates.startOffset - b.coordinates.startOffset);

      if (intersecting.length === 0) {
        lineEntries.push({
          lineNumber: idx + 1,
          segments: [{ text: lineStr || ' ' }],
        });
      } else {
        const segments: LineSegment[] = [];
        let pos = lineStart;
        for (const issue of intersecting) {
          const segStart = Math.max(lineStart, issue.coordinates.startOffset);
          const segEnd = Math.min(lineEnd, issue.coordinates.endOffset);
          if (segStart > pos) {
            segments.push({ text: text.slice(pos, segStart) });
          }
          if (segEnd > segStart) {
            segments.push({
              text: text.slice(segStart, segEnd),
              issue,
            });
          }
          pos = Math.max(pos, segEnd);
        }
        if (pos < lineEnd) {
          segments.push({ text: text.slice(pos, lineEnd) });
        }
        lineEntries.push({
          lineNumber: idx + 1,
          segments,
        });
      }

      cursor = lineEnd + 1;
    }

    return lineEntries;
  }, [session.currentText, session.issues]);

  const advanceAfterDecision = (decidedId: string) => {
    const remainingPending = session.issues.filter(
      (i) => i.status === 'pending' && i.id !== decidedId
    );
    if (remainingPending.length > 0) {
      const currentIdx = session.issues.findIndex((i) => i.id === decidedId);
      const nextAfter =
        remainingPending.find(
          (i) => session.issues.findIndex((s) => s.id === i.id) > currentIdx
        ) || remainingPending[0];
      setActiveIssueId(nextAfter.id);
    }
  };

  const handleApprove = (issueId: string) => {
    onApproveIssue(issueId);
    advanceAfterDecision(issueId);
  };

  const handleSkip = (issueId: string) => {
    onSkipIssue(issueId);
    advanceAfterDecision(issueId);
  };

  const handleCopyClean = async () => {
    await navigator.clipboard.writeText(session.currentText);
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  return (
    <div className="space-y-6">
      {/* Header & Thesis Action Bar */}
      <section className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 flex flex-col xl:flex-row xl:items-center justify-between gap-5">
        <div className="space-y-1 max-w-2xl">
          <p className="text-xs font-medium tracking-wider uppercase text-[#57534E]">
            Coordinate-Exact Copyediting &amp; Tense Audit
          </p>
          <h1 className="text-xl sm:text-2xl lg:text-3xl font-medium text-[#1C1917]">
            Refine Thesis
          </h1>
          <p className="text-sm text-[#57534E] leading-relaxed">
            Checks grammatical mistakes, verb tense shifts, subject-verb agreement, and punctuation—reporting exact line, column, and character coordinates so you can approve or skip each fix individually.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5 sm:gap-3 shrink-0">
          {documents.length > 0 && (
            <select
              value=""
              onChange={(e) => {
                const doc = documents.find((d) => d.id === e.target.value);
                if (doc) {
                  onLoadDocumentAsThesis(doc);
                  setEditorMode('edit');
                  setMobilePane('manuscript');
                }
              }}
              aria-label="Load an uploaded PDF as thesis"
              className="flex-1 sm:flex-initial px-3 py-2 text-xs rounded-md border border-[#E4DEC9] bg-[#FBF9F5] text-[#1C1917] max-w-[210px] truncate focus:outline-none focus:border-[#1E3A8A]"
            >
              <option value="" disabled>
                Load from PDF library...
              </option>
              {documents.map((doc) => (
                <option key={doc.id} value={doc.id}>
                  {doc.fileName}
                </option>
              ))}
            </select>
          )}

          <input
            ref={fileInputRef}
            type="file"
            accept="application/pdf,.pdf"
            className="hidden"
            onChange={(e) => {
              const file = e.target.files?.[0];
              if (file) {
                void onUploadSinglePdfForThesis(file);
                setEditorMode('edit');
                setMobilePane('manuscript');
              }
              e.target.value = '';
            }}
          />
          <button
            type="button"
            disabled={isExtractingPdf}
            onClick={() => fileInputRef.current?.click()}
            className="min-h-[40px] inline-flex items-center gap-1.5 px-3.5 py-2 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] hover:text-[#1E3A8A] transition-colors cursor-pointer whitespace-nowrap shrink-0"
          >
            {isExtractingPdf ? (
              <Loader2 className="w-3.5 h-3.5 animate-spin" />
            ) : (
              <Upload className="w-3.5 h-3.5" />
            )}
            <span>Upload Thesis PDF</span>
          </button>

          <button
            type="button"
            disabled={isAuditing || wordCount < 5}
            onClick={() => void onRunAudit()}
            className="w-full sm:w-auto min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-medium rounded-md bg-[#1E3A8A] text-white hover:bg-[#172D6B] disabled:opacity-50 transition-colors cursor-pointer whitespace-nowrap shrink-0"
          >
            {isAuditing ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <SpellCheck className="w-4 h-4" />
            )}
            <span>{isAuditing ? 'Auditing Thesis...' : 'Refine Thesis'}</span>
          </button>
        </div>
      </section>

      {/* Mobile/Tablet Switcher (< lg) when audit issues exist */}
      {session.issues.length > 0 && (
        <div className="lg:hidden flex items-center p-1 rounded-lg bg-[#F3EFE6] border border-[#E4DEC9]">
          <button
            type="button"
            onClick={() => setMobilePane('manuscript')}
            className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap ${
              mobilePane === 'manuscript'
                ? 'bg-white text-[#1C1917]'
                : 'text-[#57534E]'
            }`}
          >
            Manuscript ({session.currentText.split('\n').length} lines)
          </button>
          <button
            type="button"
            onClick={() => setMobilePane('queue')}
            className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap ${
              mobilePane === 'queue'
                ? 'bg-white text-[#1C1917]'
                : 'text-[#57534E]'
            }`}
          >
            Approval Queue ({counts.pending} pending)
          </button>
        </div>
      )}

      {/* Split Workspace */}
      <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        {/* Manuscript Pane */}
        <div
          className={`lg:col-span-7 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden ${
            session.issues.length === 0 || mobilePane === 'manuscript'
              ? 'block'
              : 'hidden lg:block'
          }`}
        >
          <div className="px-4 sm:px-5 py-3.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/50 flex flex-wrap items-center justify-between gap-3">
            <div className="min-w-0">
              <div className="flex flex-wrap items-center gap-2 text-xs text-[#57534E]">
                <span className="font-semibold text-[#1C1917] truncate max-w-[180px] sm:max-w-xs">
                  {session.sourceLabel}
                </span>
                <span aria-hidden="true">·</span>
                <span className="font-mono tabular-nums">
                  {wordCount.toLocaleString()} words
                </span>
                <span aria-hidden="true">·</span>
                <span className="font-mono tabular-nums">
                  {session.currentText.split('\n').length} lines
                </span>
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-2 shrink-0">
              <div className="flex items-center p-0.5 rounded-md bg-[#E4DEC9]/60">
                <button
                  type="button"
                  onClick={() => setEditorMode('edit')}
                  className={`min-h-[34px] px-2.5 py-1 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap ${
                    editorMode === 'edit'
                      ? 'bg-white text-[#1C1917]'
                      : 'text-[#57534E] hover:text-[#1C1917]'
                  }`}
                >
                  Edit Text
                </button>
                <button
                  type="button"
                  disabled={session.issues.length === 0}
                  onClick={() => setEditorMode('review')}
                  className={`min-h-[34px] px-2.5 py-1 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap disabled:opacity-45 ${
                    editorMode === 'review'
                      ? 'bg-white text-[#1C1917]'
                      : 'text-[#57534E] hover:text-[#1C1917]'
                  }`}
                >
                  Coordinate View
                </button>
              </div>

              <button
                type="button"
                disabled={!session.currentText.trim()}
                onClick={() => void handleCopyClean()}
                className="min-h-[36px] inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] disabled:opacity-45 cursor-pointer whitespace-nowrap"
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
                disabled={!session.currentText.trim()}
                onClick={() =>
                  triggerFileDownload(
                    session.currentText,
                    'refined-thesis.txt',
                    'text/plain;charset=utf-8'
                  )
                }
                className="min-h-[36px] inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] disabled:opacity-45 cursor-pointer whitespace-nowrap"
              >
                <Download className="w-3.5 h-3.5" />
                <span>.txt</span>
              </button>
            </div>
          </div>

          {editorMode === 'edit' ? (
            <div className="p-4">
              <textarea
                value={session.currentText}
                onChange={(e) => onUpdateText(e.target.value)}
                placeholder="Paste your thesis draft or chapter text here—or load an uploaded PDF above—then tap Refine Thesis to check grammar, tense differences, and exact coordinates..."
                rows={16}
                className="w-full rounded-md border border-[#E4DEC9] bg-[#FBF9F5] p-3.5 sm:p-4 text-[15px] leading-[1.75] text-[#1C1917] placeholder:text-[#A8A29E] focus:outline-none focus:border-[#1E3A8A] resize-y lg:min-h-[480px]"
                style={{ fontFamily: 'var(--font-serif)' }}
              />
              {session.issues.length > 0 && (
                <p className="mt-2 text-xs text-[#57534E]">
                  Editing text manually? Re-run Refine Thesis afterward to refresh coordinate offsets.
                </p>
              )}
            </div>
          ) : (
            <div className="max-h-[65vh] lg:max-h-[680px] overflow-y-auto divide-y divide-[#F3EFE6]">
              {renderedLines.map((lineObj) => (
                <div
                  key={lineObj.lineNumber}
                  className="flex items-stretch text-[15px] leading-[1.75] min-w-0"
                >
                  <div className="w-10 sm:w-12 shrink-0 py-1 px-1.5 sm:px-2 text-right font-mono tabular-nums text-xs text-[#A8A29E] bg-[#FBF9F5] border-r border-[#E4DEC9] select-none">
                    {lineObj.lineNumber}
                  </div>
                  <div
                    className="flex-1 min-w-0 py-1 px-3 sm:px-4 whitespace-pre-wrap break-words text-[#1C1917]"
                    style={{ fontFamily: 'var(--font-serif)' }}
                  >
                    {lineObj.segments.map((seg, sIdx) => {
                      if (!seg.issue) {
                        return <React.Fragment key={sIdx}>{seg.text}</React.Fragment>;
                      }
                      const isSelected = activeIssue?.id === seg.issue.id;
                      const isApproved = seg.issue.status === 'approved';
                      return (
                        <span
                          key={sIdx}
                          ref={isSelected ? activeHighlightRef : undefined}
                          onClick={() => {
                            setActiveIssueId(seg.issue!.id);
                            setMobilePane('queue');
                          }}
                          title={`${ISSUE_TYPE_LABELS[seg.issue.type]} · Ln ${seg.issue.coordinates.line}, Col ${seg.issue.coordinates.startCol}–${seg.issue.coordinates.endCol}`}
                          className={`cursor-pointer rounded-xs px-0.5 transition-colors ${
                            isApproved
                              ? 'bg-[#14532D]/12 text-[#14532D] underline decoration-[#14532D]/40'
                              : isSelected
                              ? 'bg-[#9A3412]/20 text-[#1C1917] ring-1 ring-[#9A3412] underline decoration-[#9A3412] decoration-2'
                              : 'bg-[#9A3412]/10 text-[#1C1917] underline decoration-[#9A3412]/60 decoration-dotted hover:bg-[#9A3412]/18'
                          }`}
                        >
                          {seg.text}
                        </span>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Coordinate & Fix Approval Queue */}
        <div
          className={`lg:col-span-5 space-y-4 ${
            session.issues.length === 0 || mobilePane === 'queue'
              ? 'block'
              : 'hidden lg:block'
          }`}
        >
          {session.issues.length === 0 ? (
            <div className="rounded-lg border border-[#E4DEC9] bg-white p-6 sm:p-8 text-center space-y-3">
              <FileEdit className="w-7 h-7 text-[#78716C] mx-auto" />
              <h2 className="text-lg font-medium text-[#1C1917]">
                {session.auditedAt
                  ? 'No Grammatical or Tense Issues Found'
                  : 'Awaiting Thesis Audit'}
              </h2>
              <p className="text-sm text-[#57534E] leading-relaxed">
                {session.auditedAt
                  ? 'Your manuscript reads cleanly with consistent tense and grammar across the checked sections.'
                  : 'Provide your thesis text and tap Refine Thesis to inspect coordinate-exact fixes for grammar, tense shifts, and agreement.'}
              </p>
            </div>
          ) : (
            <>
              <div className="rounded-lg border border-[#E4DEC9] bg-white p-4 space-y-3">
                <div className="flex items-center justify-between text-xs text-[#57534E] font-mono tabular-nums">
                  <span>
                    {counts.pending} pending · {counts.approved} approved ·{' '}
                    {counts.skipped} skipped
                  </span>
                  <span>{counts.all} total</span>
                </div>

                <div className="flex flex-wrap items-center gap-1 p-1 rounded-md bg-[#F3EFE6]">
                  {(
                    [
                      ['pending', `Pending (${counts.pending})`],
                      ['tense', `Tense (${counts.tense})`],
                      ['approved', `Approved (${counts.approved})`],
                      ['skipped', `Skipped (${counts.skipped})`],
                      ['all', `All (${counts.all})`],
                    ] as const
                  ).map(([key, label]) => (
                    <button
                      key={key}
                      type="button"
                      onClick={() => {
                        setFilter(key);
                        const list =
                          key === 'all'
                            ? session.issues
                            : key === 'tense'
                            ? session.issues.filter((i) => i.type === 'tense')
                            : session.issues.filter((i) => i.status === key);
                        if (list[0]) setActiveIssueId(list[0].id);
                      }}
                      className={`min-h-[34px] px-2.5 py-1 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                        filter === key
                          ? 'bg-white text-[#1C1917]'
                          : 'text-[#57534E] hover:text-[#1C1917]'
                      }`}
                    >
                      {label}
                    </button>
                  ))}
                </div>
              </div>

              {activeIssue ? (
                <div className="rounded-lg border border-[#E4DEC9] bg-white p-4 sm:p-5 space-y-4">
                  <div className="flex items-center justify-between gap-2 border-b border-[#E4DEC9] pb-3">
                    <div className="flex flex-wrap items-center gap-2 text-xs font-semibold text-[#1C1917]">
                      {activeIssue.type === 'tense' ? (
                        <Clock className="w-4 h-4 text-[#9A3412]" />
                      ) : (
                        <AlertCircle className="w-4 h-4 text-[#1E3A8A]" />
                      )}
                      <span>{ISSUE_TYPE_LABELS[activeIssue.type]}</span>
                      <span aria-hidden="true" className="text-[#A8A29E]">·</span>
                      <span
                        className={
                          activeIssue.status === 'approved'
                            ? 'text-[#14532D]'
                            : activeIssue.status === 'skipped'
                            ? 'text-[#57534E]'
                            : 'text-[#9A3412]'
                        }
                      >
                        {activeIssue.status === 'approved'
                          ? 'Approved'
                          : activeIssue.status === 'skipped'
                          ? 'Skipped (Kept Original)'
                          : 'Pending Review'}
                      </span>
                    </div>

                    <div className="flex items-center gap-1 shrink-0">
                      <button
                        type="button"
                        disabled={activeIndexInFilter <= 0}
                        onClick={() => {
                          if (activeIndexInFilter > 0) {
                            setActiveIssueId(
                              filteredIssues[activeIndexInFilter - 1].id
                            );
                          }
                        }}
                        aria-label="Previous issue"
                        className="min-h-[36px] min-w-[36px] flex items-center justify-center rounded border border-[#E4DEC9] text-[#57534E] hover:text-[#1C1917] disabled:opacity-35 cursor-pointer"
                      >
                        <ChevronLeft className="w-4 h-4" />
                      </button>
                      <span className="text-xs font-mono tabular-nums text-[#57534E] px-1.5">
                        {activeIndexInFilter >= 0 ? activeIndexInFilter + 1 : 1}/
                        {Math.max(1, filteredIssues.length)}
                      </span>
                      <button
                        type="button"
                        disabled={
                          activeIndexInFilter === -1 ||
                          activeIndexInFilter >= filteredIssues.length - 1
                        }
                        onClick={() => {
                          if (
                            activeIndexInFilter >= 0 &&
                            activeIndexInFilter < filteredIssues.length - 1
                          ) {
                            setActiveIssueId(
                              filteredIssues[activeIndexInFilter + 1].id
                            );
                          }
                        }}
                        aria-label="Next issue"
                        className="min-h-[36px] min-w-[36px] flex items-center justify-center rounded border border-[#E4DEC9] text-[#57534E] hover:text-[#1C1917] disabled:opacity-35 cursor-pointer"
                      >
                        <ChevronRight className="w-4 h-4" />
                      </button>
                    </div>
                  </div>

                  {/* Exact Coordinates Readout */}
                  <div className="rounded-md border border-[#E4DEC9] bg-[#FBF9F5] px-3.5 py-2.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs font-mono tabular-nums text-[#1C1917]">
                    {activeIssue.coordinates.page !== undefined && (
                      <>
                        <span>Page {activeIssue.coordinates.page}</span>
                        <span aria-hidden="true" className="text-[#A8A29E]">·</span>
                      </>
                    )}
                    <span>Para {activeIssue.coordinates.paragraph}</span>
                    <span aria-hidden="true" className="text-[#A8A29E]">·</span>
                    <span>
                      {activeIssue.coordinates.line === activeIssue.coordinates.endLine
                        ? `Line ${activeIssue.coordinates.line}`
                        : `Lines ${activeIssue.coordinates.line}–${activeIssue.coordinates.endLine}`}
                    </span>
                    <span aria-hidden="true" className="text-[#A8A29E]">·</span>
                    <span>
                      Col {activeIssue.coordinates.startCol}–
                      {activeIssue.coordinates.endCol}
                    </span>
                    <span aria-hidden="true" className="text-[#A8A29E]">·</span>
                    <span className="text-[#57534E]">
                      Chars {activeIssue.coordinates.startOffset}–
                      {activeIssue.coordinates.endOffset}
                    </span>
                  </div>

                  {/* Original vs Suggested Diff */}
                  <div className="space-y-2.5">
                    <div className="rounded-md border border-[#9A3412]/25 bg-[#9A3412]/5 p-3 space-y-1">
                      <div className="text-[11px] font-semibold uppercase tracking-wider text-[#9A3412]">
                        Original Text
                      </div>
                      <p
                        className="text-sm text-[#1C1917] line-through decoration-[#9A3412] break-words"
                        style={{ fontFamily: 'var(--font-serif)' }}
                      >
                        {activeIssue.originalText}
                      </p>
                    </div>

                    <div className="rounded-md border border-[#14532D]/25 bg-[#14532D]/5 p-3 space-y-1">
                      <div className="text-[11px] font-semibold uppercase tracking-wider text-[#14532D]">
                        Proposed Replacement
                      </div>
                      <p
                        className="text-sm text-[#1C1917] font-medium break-words"
                        style={{ fontFamily: 'var(--font-serif)' }}
                      >
                        {activeIssue.suggestedText}
                      </p>
                    </div>
                  </div>

                  {/* Rationale & Tense Note */}
                  <div className="space-y-1.5 text-sm text-[#44403C] leading-relaxed">
                    <p>{activeIssue.explanation}</p>
                    {activeIssue.tenseNote && (
                      <p className="text-xs text-[#9A3412] bg-[#F3EFE6] rounded px-3 py-2">
                        <span className="font-semibold">Tense Guidance: </span>
                        {activeIssue.tenseNote}
                      </p>
                    )}
                  </div>

                  {/* Approve / Skip / Undo Controls */}
                  <div className="pt-2 border-t border-[#E4DEC9] flex flex-col sm:flex-row items-stretch sm:items-center gap-2.5 sm:gap-3">
                    {activeIssue.status === 'pending' ? (
                      <>
                        <button
                          type="button"
                          onClick={() => handleApprove(activeIssue.id)}
                          className="flex-1 min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-xs font-semibold rounded-md bg-[#14532D] text-white hover:bg-[#0F3F22] transition-colors cursor-pointer whitespace-nowrap"
                        >
                          <Check className="w-4 h-4" />
                          <span>Approve Fix</span>
                        </button>
                        <button
                          type="button"
                          onClick={() => handleSkip(activeIssue.id)}
                          className="flex-1 min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 text-xs font-semibold rounded-md border border-[#E4DEC9] bg-[#FBF9F5] text-[#1C1917] hover:bg-[#F3EFE6] transition-colors cursor-pointer whitespace-nowrap"
                        >
                          <SkipForward className="w-4 h-4" />
                          <span>Skip (Leave As Is)</span>
                        </button>
                      </>
                    ) : (
                      <button
                        type="button"
                        onClick={() => onUndoIssueDecision(activeIssue.id)}
                        className="w-full min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2 text-xs font-medium rounded-md border border-[#E4DEC9] bg-[#FBF9F5] text-[#1C1917] hover:border-[#1E3A8A] transition-colors cursor-pointer whitespace-nowrap"
                      >
                        <RotateCcw className="w-3.5 h-3.5" />
                        <span>
                          {activeIssue.status === 'approved'
                            ? 'Revert Fix & Re-Open'
                            : 'Restore to Pending Queue'}
                        </span>
                      </button>
                    )}
                  </div>
                </div>
              ) : (
                <div className="rounded-lg border border-[#E4DEC9] bg-white p-6 text-center text-sm text-[#57534E]">
                  No issues in this filter category. Switch tabs above to inspect approved, skipped, or all items.
                </div>
              )}

              {/* Compact Issue Directory */}
              <div className="rounded-lg border border-[#E4DEC9] bg-white overflow-hidden">
                <div className="px-4 py-2.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/40 text-xs font-semibold text-[#1C1917]">
                  Coordinate Index
                </div>
                <div className="max-h-[260px] overflow-y-auto divide-y divide-[#E4DEC9]">
                  {filteredIssues.map((issue) => {
                    const isSelected = activeIssue?.id === issue.id;
                    return (
                      <button
                        key={issue.id}
                        type="button"
                        onClick={() => {
                          setActiveIssueId(issue.id);
                        }}
                        className={`w-full min-h-[48px] text-left px-4 py-2.5 text-xs transition-colors flex items-center justify-between gap-3 cursor-pointer ${
                          isSelected ? 'bg-[#F3EFE6]' : 'hover:bg-[#FBF9F5]'
                        }`}
                      >
                        <div className="min-w-0 space-y-0.5">
                          <div className="flex items-center gap-2 text-[#57534E] font-mono tabular-nums">
                            <span>
                              Ln {issue.coordinates.line}:{issue.coordinates.startCol}
                            </span>
                            <span aria-hidden="true">·</span>
                            <span className="font-sans font-medium text-[#1C1917]">
                              {ISSUE_TYPE_LABELS[issue.type]}
                            </span>
                          </div>
                          <div className="truncate text-[#44403C]">
                            &ldquo;{issue.originalText}&rdquo; → &ldquo;
                            {issue.suggestedText}&rdquo;
                          </div>
                        </div>

                        <span
                          className={`shrink-0 font-medium ${
                            issue.status === 'approved'
                              ? 'text-[#14532D]'
                              : issue.status === 'skipped'
                              ? 'text-[#78716C]'
                              : 'text-[#9A3412]'
                          }`}
                        >
                          {issue.status === 'approved'
                            ? 'Approved'
                            : issue.status === 'skipped'
                            ? 'Skipped'
                            : 'Pending'}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>
            </>
          )}
        </div>
      </section>
    </div>
  );
};
