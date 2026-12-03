import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Download,
  FileJson,
  FileText,
  FolderUp,
  Trash2,
  FolderTree,
  BookOpen,
  SpellCheck,
  Smartphone,
  Cpu,
} from 'lucide-react';
import type {
  FriendlyNotice,
  MainCategory,
  ResearchDocument,
  SubCategory,
  TaxonomyResult,
  WorkspaceState,
} from './types/research.ts';
import {
  buildDossierMarkdown,
  clearWorkspaceStorage,
  createEmptyWorkspace,
  loadWorkspace,
  saveWorkspace,
  triggerFileDownload,
} from './utils/workspaceStorage.ts';
import {
  auditThesisText,
  categorizeDocuments,
  enrichSubCategoryLinks,
  generateResearchAbstract,
  toFriendlyNotice,
  uploadAndExtractPdfs,
} from './utils/api.ts';
import {
  applyThesisFixAtIssue,
  revertThesisFixAtIssue,
} from './utils/coordinates.ts';
import { DocumentsView } from './components/DocumentsView.tsx';
import { TaxonomyView } from './components/TaxonomyView.tsx';
import { AbstractView } from './components/AbstractView.tsx';
import { ThesisRefinerView } from './components/ThesisRefinerView.tsx';
import { NoticeModal } from './components/NoticeModal.tsx';
import { OllamaSettingsModal } from './components/OllamaSettingsModal.tsx';

type WorkspaceTab = 'documents' | 'taxonomy' | 'abstract' | 'thesis';

export default function App() {
  const [workspace, setWorkspace] = useState<WorkspaceState>(createEmptyWorkspace);
  const [hydrated, setHydrated] = useState(false);
  const [activeTab, setActiveTab] = useState<WorkspaceTab>('documents');

  const [isExtracting, setIsExtracting] = useState(false);
  const [isCategorizing, setIsCategorizing] = useState(false);
  const [enrichingSubIds, setEnrichingSubIds] = useState<string[]>([]);
  const [isGeneratingAbstract, setIsGeneratingAbstract] = useState(false);
  const [isAuditingThesis, setIsAuditingThesis] = useState(false);

  const [notice, setNotice] = useState<FriendlyNotice | null>(null);
  const [ollamaSettingsOpen, setOllamaSettingsOpen] = useState(false);
  const [exportMenuOpen, setExportMenuOpen] = useState(false);
  const [confirmReset, setConfirmReset] = useState(false);

  const exportMenuRef = useRef<HTMLDivElement | null>(null);
  const importInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    let mounted = true;
    loadWorkspace()
      .then((loaded) => {
        if (mounted) {
          setWorkspace(loaded);
          setHydrated(true);
        }
      })
      .catch(() => {
        if (mounted) setHydrated(true);
      });
    return () => {
      mounted = false;
    };
  }, []);

  useEffect(() => {
    if (!hydrated) return;
    void saveWorkspace(workspace);
  }, [workspace, hydrated]);

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (
        exportMenuRef.current &&
        !exportMenuRef.current.contains(e.target as Node)
      ) {
        setExportMenuOpen(false);
        setConfirmReset(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  const allEmbeddedLinks = useMemo(
    () => Array.from(new Set(workspace.documents.flatMap((d) => d.embeddedLinks || []))),
    [workspace.documents]
  );

  const handleUploadPdfs = useCallback(async (files: File[]) => {
    setIsExtracting(true);
    try {
      const { documents: extracted } = await uploadAndExtractPdfs(files);
      setWorkspace((prev) => ({
        ...prev,
        documents: [...prev.documents, ...extracted],
      }));
    } catch (err) {
      setNotice(toFriendlyNotice(err));
    } finally {
      setIsExtracting(false);
    }
  }, []);

  const handleRemoveDocument = useCallback((docId: string) => {
    setWorkspace((prev) => ({
      ...prev,
      documents: prev.documents.filter((d) => d.id !== docId),
    }));
  }, []);

  const enrichSingleSubCategory = useCallback(
    async (category: MainCategory, subCategory: SubCategory) => {
      setEnrichingSubIds((prev) =>
        prev.includes(subCategory.id) ? prev : [...prev, subCategory.id]
      );
      try {
        const result = await enrichSubCategoryLinks(
          category,
          subCategory,
          allEmbeddedLinks,
          workspace.ollamaUrl,
          workspace.ollamaModel
        );
        setWorkspace((prev) => {
          if (!prev.taxonomy) return prev;
          const updatedCategories = prev.taxonomy.categories.map((c) => {
            if (c.id !== category.id) return c;
            return {
              ...c,
              subCategories: c.subCategories.map((s) =>
                s.id === result.subCategoryId
                  ? {
                      ...s,
                      resources: result.resources,
                      citations: result.citations,
                      enriched: true,
                    }
                  : s
              ),
            };
          });
          return {
            ...prev,
            taxonomy: {
              ...prev.taxonomy,
              categories: updatedCategories,
            },
          };
        });
      } catch (err) {
        setNotice(toFriendlyNotice(err));
      } finally {
        setEnrichingSubIds((prev) => prev.filter((id) => id !== subCategory.id));
      }
    },
    [allEmbeddedLinks, workspace.ollamaUrl, workspace.ollamaModel]
  );

  const enrichSubCategoryQueue = useCallback(
    async (taxonomy: TaxonomyResult) => {
      const pairs: Array<{ category: MainCategory; sub: SubCategory }> = [];
      for (const category of taxonomy.categories) {
        for (const sub of category.subCategories) {
          if (!sub.enriched) {
            pairs.push({ category, sub });
          }
        }
      }
      for (let i = 0; i < pairs.length; i += 2) {
        const batch = pairs.slice(i, i + 2);
        await Promise.all(
          batch.map((item) => enrichSingleSubCategory(item.category, item.sub))
        );
      }
    },
    [enrichSingleSubCategory]
  );

  const handleCategorizeAll = useCallback(async () => {
    if (workspace.documents.length === 0) return;
    setIsCategorizing(true);
    try {
      const taxonomy = await categorizeDocuments(
        workspace.documents,
        workspace.ollamaUrl,
        workspace.ollamaModel
      );
      setWorkspace((prev) => ({
        ...prev,
        taxonomy,
      }));
      setActiveTab('taxonomy');
      setIsCategorizing(false);
      await enrichSubCategoryQueue(taxonomy);
    } catch (err) {
      setIsCategorizing(false);
      setNotice(toFriendlyNotice(err));
    }
  }, [
    workspace.documents,
    workspace.ollamaUrl,
    workspace.ollamaModel,
    enrichSubCategoryQueue,
  ]);

  const handleEnrichAllPending = useCallback(async () => {
    if (!workspace.taxonomy) return;
    await enrichSubCategoryQueue(workspace.taxonomy);
  }, [workspace.taxonomy, enrichSubCategoryQueue]);

  const handleSendToAbstract = useCallback((doc: ResearchDocument) => {
    setWorkspace((prev) => ({
      ...prev,
      abstractDraftSourceDocId: doc.id,
      abstractDraftSourceText: doc.fullText,
    }));
    setActiveTab('abstract');
  }, []);

  const handleUploadSinglePdfForAbstract = useCallback(async (file: File) => {
    setIsExtracting(true);
    try {
      const { documents: extracted } = await uploadAndExtractPdfs([file]);
      const newDoc = extracted[0];
      if (newDoc) {
        setWorkspace((prev) => ({
          ...prev,
          documents: [...prev.documents, newDoc],
          abstractDraftSourceDocId: newDoc.id,
          abstractDraftSourceText: newDoc.fullText,
        }));
      }
    } catch (err) {
      setNotice(toFriendlyNotice(err));
    } finally {
      setIsExtracting(false);
    }
  }, []);

  const handleGenerateAbstract = useCallback(
    async (params: {
      text: string;
      style: 'structured' | 'paragraph';
      targetWords: number;
      sourceLabel: string;
    }) => {
      setIsGeneratingAbstract(true);
      try {
        const result = await generateResearchAbstract({
          ...params,
          ollamaUrl: workspace.ollamaUrl,
          ollamaModel: workspace.ollamaModel,
        });
        setWorkspace((prev) => ({
          ...prev,
          abstractResult: result,
        }));
      } catch (err) {
        setNotice(toFriendlyNotice(err));
      } finally {
        setIsGeneratingAbstract(false);
      }
    },
    [workspace.ollamaUrl, workspace.ollamaModel]
  );

  const handleSendToThesis = useCallback((doc: ResearchDocument) => {
    setWorkspace((prev) => ({
      ...prev,
      thesisSession: {
        sourceLabel: doc.fileName,
        originalText: doc.fullText,
        currentText: doc.fullText,
        pageBreaks: doc.pageBreaks,
        issues: [],
        auditedAt: null,
      },
    }));
    setActiveTab('thesis');
  }, []);

  const handleUploadSinglePdfForThesis = useCallback(async (file: File) => {
    setIsExtracting(true);
    try {
      const { documents: extracted } = await uploadAndExtractPdfs([file]);
      const newDoc = extracted[0];
      if (newDoc) {
        setWorkspace((prev) => ({
          ...prev,
          documents: [...prev.documents, newDoc],
          thesisSession: {
            sourceLabel: newDoc.fileName,
            originalText: newDoc.fullText,
            currentText: newDoc.fullText,
            pageBreaks: newDoc.pageBreaks,
            issues: [],
            auditedAt: null,
          },
        }));
      }
    } catch (err) {
      setNotice(toFriendlyNotice(err));
    } finally {
      setIsExtracting(false);
    }
  }, []);

  const handleRunThesisAudit = useCallback(async () => {
    setIsAuditingThesis(true);
    try {
      const { issues, auditedAt } = await auditThesisText({
        text: workspace.thesisSession.currentText,
        pageBreaks: workspace.thesisSession.pageBreaks,
        ollamaUrl: workspace.ollamaUrl,
        ollamaModel: workspace.ollamaModel,
      });
      setWorkspace((prev) => ({
        ...prev,
        thesisSession: {
          ...prev.thesisSession,
          originalText: prev.thesisSession.currentText,
          issues,
          auditedAt,
        },
      }));
    } catch (err) {
      setNotice(toFriendlyNotice(err));
    } finally {
      setIsAuditingThesis(false);
    }
  }, [
    workspace.thesisSession.currentText,
    workspace.thesisSession.pageBreaks,
    workspace.ollamaUrl,
    workspace.ollamaModel,
  ]);

  const handleApproveIssue = useCallback((issueId: string) => {
    setWorkspace((prev) => {
      const { nextText, nextIssues, nextPageBreaks } = applyThesisFixAtIssue(
        prev.thesisSession.currentText,
        prev.thesisSession.issues,
        issueId,
        prev.thesisSession.pageBreaks
      );
      return {
        ...prev,
        thesisSession: {
          ...prev.thesisSession,
          currentText: nextText,
          issues: nextIssues,
          pageBreaks: nextPageBreaks,
        },
      };
    });
  }, []);

  const handleSkipIssue = useCallback((issueId: string) => {
    setWorkspace((prev) => ({
      ...prev,
      thesisSession: {
        ...prev.thesisSession,
        issues: prev.thesisSession.issues.map((i) =>
          i.id === issueId ? { ...i, status: 'skipped' } : i
        ),
      },
    }));
  }, []);

  const handleUndoIssueDecision = useCallback((issueId: string) => {
    setWorkspace((prev) => {
      const { nextText, nextIssues, nextPageBreaks } = revertThesisFixAtIssue(
        prev.thesisSession.currentText,
        prev.thesisSession.issues,
        issueId,
        prev.thesisSession.pageBreaks
      );
      return {
        ...prev,
        thesisSession: {
          ...prev.thesisSession,
          currentText: nextText,
          issues: nextIssues,
          pageBreaks: nextPageBreaks,
        },
      };
    });
  }, []);

  const handleImportWorkspaceJson = async (file: File) => {
    try {
      const text = await file.text();
      const parsed = JSON.parse(text) as Partial<WorkspaceState>;
      setWorkspace({ ...createEmptyWorkspace(), ...parsed });
      setExportMenuOpen(false);
    } catch {
      setNotice({
        title: 'Invalid Workspace File',
        message: 'That file could not be read as a Folio & Thesis JSON backup.',
        hint: 'Choose a .json workspace file previously exported from Folio & Thesis.',
      });
    }
  };

  const handleClearSession = async () => {
    await clearWorkspaceStorage();
    setWorkspace(createEmptyWorkspace());
    setExportMenuOpen(false);
    setConfirmReset(false);
    setActiveTab('documents');
  };

  const navItems: Array<{
    id: WorkspaceTab;
    label: string;
    shortLabel: string;
    icon: React.ComponentType<{ className?: string }>;
  }> = [
    { id: 'documents', label: 'Documents', shortLabel: 'Docs', icon: FileText },
    { id: 'taxonomy', label: 'Taxonomy', shortLabel: 'Topics', icon: FolderTree },
    { id: 'abstract', label: 'Abstract', shortLabel: 'Abstract', icon: BookOpen },
    { id: 'thesis', label: 'Refine Thesis', shortLabel: 'Refine', icon: SpellCheck },
  ];

  return (
    <div className="min-h-screen flex flex-col bg-[#FBF9F5] text-[#1C1917] overflow-x-hidden">
      {/* 3-Zone Top Header */}
      <header className="sticky top-0 z-30 bg-[#FBF9F5]/95 backdrop-blur-xs border-b border-[#E4DEC9]">
        <div className="max-w-[1440px] mx-auto px-4 sm:px-6 lg:px-8 h-12 sm:h-14 lg:h-16 flex items-center justify-between gap-4 lg:gap-8">
          <button
            type="button"
            onClick={() => setActiveTab('documents')}
            className="text-lg sm:text-xl font-semibold tracking-tight text-[#1C1917] whitespace-nowrap shrink-0 cursor-pointer"
            style={{ fontFamily: 'var(--font-display)' }}
          >
            Folio &amp; Thesis
          </button>

          <nav
            aria-label="Primary Workspace Sections"
            className="hidden lg:flex items-center gap-7"
          >
            {navItems.map((item) => {
              const isActive = activeTab === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setActiveTab(item.id)}
                  className={`py-5 text-sm font-medium border-b-2 transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    isActive
                      ? 'border-[#1E3A8A] text-[#1E3A8A]'
                      : 'border-transparent text-[#57534E] hover:text-[#1C1917]'
                  }`}
                >
                  {item.label}
                </button>
              );
            })}
          </nav>

          {/* Primary Action: Export & Local Engine Menu */}
          <div ref={exportMenuRef} className="relative shrink-0">
            <button
              type="button"
              onClick={() => setExportMenuOpen((open) => !open)}
              className="inline-flex items-center gap-1.5 px-3.5 py-2 min-h-[38px] sm:min-h-[40px] text-xs font-medium rounded-md bg-[#1C1917] text-white hover:bg-[#292524] transition-colors cursor-pointer whitespace-nowrap shrink-0"
            >
              <Download className="w-3.5 h-3.5" />
              <span>Export</span>
            </button>

            {exportMenuOpen && (
              <div className="absolute right-0 mt-2 w-72 rounded-lg border border-[#E4DEC9] bg-white shadow-lg p-1.5 z-50">
                <button
                  type="button"
                  onClick={() => {
                    setExportMenuOpen(false);
                    setOllamaSettingsOpen(true);
                  }}
                  className="w-full text-left px-3 py-2.5 text-xs font-medium text-[#1C1917] hover:bg-[#F3EFE6] rounded-md flex items-center gap-2.5 cursor-pointer"
                >
                  <Cpu className="w-3.5 h-3.5 text-[#1E3A8A] shrink-0" />
                  <span className="truncate">
                    Ollama Engine ({workspace.ollamaModel || 'Auto'})
                  </span>
                </button>

                <a
                  href="/api/flutter/archive"
                  download="folio-thesis-flutter.zip"
                  onClick={() => setExportMenuOpen(false)}
                  className="w-full text-left px-3 py-2.5 text-xs font-medium text-[#1E3A8A] hover:bg-[#F3EFE6] rounded-md flex items-center gap-2.5 cursor-pointer"
                >
                  <Smartphone className="w-3.5 h-3.5 shrink-0" />
                  <span>Download Offline Flutter App (.zip)</span>
                </a>

                <div className="my-1 border-t border-[#E4DEC9]" />

                <button
                  type="button"
                  onClick={() => {
                    triggerFileDownload(
                      buildDossierMarkdown(workspace),
                      'folio-research-dossier.md',
                      'text/markdown;charset=utf-8'
                    );
                    setExportMenuOpen(false);
                  }}
                  className="w-full text-left px-3 py-2.5 text-xs text-[#1C1917] hover:bg-[#F3EFE6] rounded-md flex items-center gap-2.5 cursor-pointer"
                >
                  <FileText className="w-3.5 h-3.5 text-[#1E3A8A]" />
                  <span>Export Full Dossier (.md)</span>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    triggerFileDownload(
                      JSON.stringify(workspace, null, 2),
                      'folio-workspace-backup.json',
                      'application/json;charset=utf-8'
                    );
                    setExportMenuOpen(false);
                  }}
                  className="w-full text-left px-3 py-2.5 text-xs text-[#1C1917] hover:bg-[#F3EFE6] rounded-md flex items-center gap-2.5 cursor-pointer"
                >
                  <FileJson className="w-3.5 h-3.5 text-[#57534E]" />
                  <span>Export Workspace (.json)</span>
                </button>

                <input
                  ref={importInputRef}
                  type="file"
                  accept=".json,application/json"
                  className="hidden"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (file) void handleImportWorkspaceJson(file);
                    e.target.value = '';
                  }}
                />
                <button
                  type="button"
                  onClick={() => importInputRef.current?.click()}
                  className="w-full text-left px-3 py-2.5 text-xs text-[#1C1917] hover:bg-[#F3EFE6] rounded-md flex items-center gap-2.5 cursor-pointer"
                >
                  <FolderUp className="w-3.5 h-3.5 text-[#57534E]" />
                  <span>Import Workspace (.json)</span>
                </button>

                <div className="my-1 border-t border-[#E4DEC9]" />

                {!confirmReset ? (
                  <button
                    type="button"
                    onClick={() => setConfirmReset(true)}
                    className="w-full text-left px-3 py-2.5 text-xs text-[#9A3412] hover:bg-[#9A3412]/5 rounded-md flex items-center gap-2.5 cursor-pointer"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                    <span>Clear Local Session</span>
                  </button>
                ) : (
                  <div className="p-2 space-y-2 bg-[#FBF9F5] rounded-md">
                    <p className="text-[11px] text-[#57534E]">
                      Clear all stored PDFs, categories, and drafts?
                    </p>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => void handleClearSession()}
                        className="flex-1 px-2 py-1.5 text-[11px] font-semibold bg-[#1C1917] text-white rounded cursor-pointer"
                      >
                        Confirm
                      </button>
                      <button
                        type="button"
                        onClick={() => setConfirmReset(false)}
                        className="flex-1 px-2 py-1.5 text-[11px] border border-[#E4DEC9] bg-white rounded cursor-pointer"
                      >
                        Cancel
                      </button>
                    </div>
                  </div>
                )}
              </div>
            )}
          </div>
        </div>
      </header>

      {/* Body Wrapper: Tablet Rail + Fluid Content */}
      <div className="flex-1 flex min-w-0">
        <aside
          aria-label="Tablet Navigation Rail"
          className="hidden sm:flex lg:hidden flex-col items-center w-20 shrink-0 border-r border-[#E4DEC9] bg-[#F3EFE6]/50 py-4 gap-2 sticky top-14 h-[calc(100vh-3.5rem)]"
        >
          {navItems.map((item) => {
            const Icon = item.icon;
            const isActive = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => setActiveTab(item.id)}
                className={`w-16 min-h-[54px] px-1 py-2 rounded-lg flex flex-col items-center justify-center gap-1 transition-colors cursor-pointer ${
                  isActive
                    ? 'bg-[#1E3A8A] text-white'
                    : 'text-[#57534E] hover:bg-[#E4DEC9]/60 hover:text-[#1C1917]'
                }`}
              >
                <Icon className="w-5 h-5 shrink-0" />
                <span className="text-[11px] font-medium leading-none whitespace-nowrap">
                  {item.shortLabel}
                </span>
              </button>
            );
          })}
        </aside>

        <main className="flex-1 min-w-0 max-w-[1440px] w-full mx-auto px-4 sm:px-6 lg:px-8 py-5 sm:py-7 lg:py-8 pb-20 sm:pb-8 space-y-6">
          {activeTab === 'documents' && (
            <DocumentsView
              documents={workspace.documents}
              isExtracting={isExtracting}
              isCategorizing={isCategorizing}
              onUploadPdfs={handleUploadPdfs}
              onRemoveDocument={handleRemoveDocument}
              onCategorizeAll={handleCategorizeAll}
              onSendToAbstract={handleSendToAbstract}
              onSendToThesis={handleSendToThesis}
            />
          )}

          {activeTab === 'taxonomy' && (
            <TaxonomyView
              taxonomy={workspace.taxonomy}
              hasDocuments={workspace.documents.length > 0}
              isCategorizing={isCategorizing}
              enrichingSubIds={enrichingSubIds}
              onCategorize={handleCategorizeAll}
              onEnrichSubCategory={enrichSingleSubCategory}
              onEnrichAllPending={handleEnrichAllPending}
            />
          )}

          {activeTab === 'abstract' && (
            <AbstractView
              documents={workspace.documents}
              sourceDocId={workspace.abstractDraftSourceDocId}
              sourceText={workspace.abstractDraftSourceText}
              abstractResult={workspace.abstractResult}
              isGenerating={isGeneratingAbstract}
              isExtractingPdf={isExtracting}
              onChangeSourceDoc={(docId, text) =>
                setWorkspace((prev) => ({
                  ...prev,
                  abstractDraftSourceDocId: docId,
                  abstractDraftSourceText: text,
                }))
              }
              onChangeSourceText={(text) =>
                setWorkspace((prev) => ({
                  ...prev,
                  abstractDraftSourceDocId: 'custom',
                  abstractDraftSourceText: text,
                }))
              }
              onUploadSinglePdfForAbstract={handleUploadSinglePdfForAbstract}
              onGenerateAbstract={handleGenerateAbstract}
            />
          )}

          {activeTab === 'thesis' && (
            <ThesisRefinerView
              documents={workspace.documents}
              session={workspace.thesisSession}
              isAuditing={isAuditingThesis}
              isExtractingPdf={isExtracting}
              onUpdateText={(text, sourceLabel) =>
                setWorkspace((prev) => ({
                  ...prev,
                  thesisSession: {
                    ...prev.thesisSession,
                    sourceLabel: sourceLabel ?? prev.thesisSession.sourceLabel,
                    currentText: text,
                    pageBreaks: [],
                  },
                }))
              }
              onLoadDocumentAsThesis={handleSendToThesis}
              onUploadSinglePdfForThesis={handleUploadSinglePdfForThesis}
              onRunAudit={handleRunThesisAudit}
              onApproveIssue={handleApproveIssue}
              onSkipIssue={handleSkipIssue}
              onUndoIssueDecision={handleUndoIssueDecision}
            />
          )}
        </main>
      </div>

      {/* Mobile Fixed Bottom Navigation Bar */}
      <nav
        aria-label="Mobile Navigation"
        className="sm:hidden fixed bottom-0 left-0 right-0 z-40 bg-[#FBF9F5]/95 backdrop-blur-md border-t border-[#E4DEC9] grid grid-cols-4 h-14"
      >
        {navItems.map((item) => {
          const Icon = item.icon;
          const isActive = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setActiveTab(item.id)}
              className={`min-h-[44px] flex flex-col items-center justify-center gap-0.5 transition-colors cursor-pointer ${
                isActive ? 'text-[#1E3A8A]' : 'text-[#57534E]'
              }`}
            >
              <Icon className="w-5 h-5 shrink-0" />
              <span className="text-[10px] font-medium leading-none whitespace-nowrap">
                {item.shortLabel}
              </span>
            </button>
          );
        })}
      </nav>

      {/* Beautiful Calm Editorial Notice Popup */}
      <NoticeModal
        notice={notice}
        onClose={() => setNotice(null)}
        onOpenOllamaSettings={() => setOllamaSettingsOpen(true)}
      />

      {/* Local Ollama Engine Settings Modal */}
      <OllamaSettingsModal
        open={ollamaSettingsOpen}
        currentUrl={workspace.ollamaUrl}
        currentModel={workspace.ollamaModel}
        onClose={() => setOllamaSettingsOpen(false)}
        onSave={(url, model) =>
          setWorkspace((prev) => ({
            ...prev,
            ollamaUrl: url,
            ollamaModel: model,
          }))
        }
      />
    </div>
  );
}
