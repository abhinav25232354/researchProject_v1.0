import React, { useMemo, useState } from 'react';
import {
  ExternalLink,
  FolderTree,
  Globe,
  BookMarked,
  RefreshCw,
  Search,
  CheckCircle2,
  Loader2,
  Quote,
} from 'lucide-react';
import type { MainCategory, SubCategory, TaxonomyResult } from '../types/research.ts';

interface TaxonomyViewProps {
  taxonomy: TaxonomyResult | null;
  hasDocuments: boolean;
  isCategorizing: boolean;
  enrichingSubIds: string[];
  onCategorize: () => Promise<void>;
  onEnrichSubCategory: (category: MainCategory, subCategory: SubCategory) => Promise<void>;
  onEnrichAllPending: () => Promise<void>;
}

export const TaxonomyView: React.FC<TaxonomyViewProps> = ({
  taxonomy,
  hasDocuments,
  isCategorizing,
  enrichingSubIds,
  onCategorize,
  onEnrichSubCategory,
  onEnrichAllPending,
}) => {
  const [selectedCatId, setSelectedCatId] = useState<string | null>(null);
  const [selectedSubId, setSelectedSubId] = useState<string | null>(null);
  const [filterText, setFilterText] = useState('');
  const [mobileView, setMobileView] = useState<'tree' | 'detail'>('detail');

  const filteredCategories = useMemo(() => {
    if (!taxonomy) return [];
    const q = filterText.trim().toLowerCase();
    if (!q) return taxonomy.categories;
    return taxonomy.categories
      .map((cat) => {
        const catMatches =
          cat.title.toLowerCase().includes(q) ||
          cat.summary.toLowerCase().includes(q);
        const matchingSubs = cat.subCategories.filter(
          (sub) =>
            catMatches ||
            sub.title.toLowerCase().includes(q) ||
            sub.summary.toLowerCase().includes(q) ||
            sub.keyFindings.some((f) => f.toLowerCase().includes(q)) ||
            sub.resources.some(
              (r) =>
                r.title.toLowerCase().includes(q) ||
                r.description.toLowerCase().includes(q)
            ) ||
            sub.citations.some(
              (c) =>
                c.title.toLowerCase().includes(q) ||
                c.description.toLowerCase().includes(q)
            )
        );
        if (matchingSubs.length === 0) return null;
        return { ...cat, subCategories: matchingSubs };
      })
      .filter((c): c is MainCategory => c !== null);
  }, [taxonomy, filterText]);

  const activeCategory = useMemo(() => {
    if (filteredCategories.length === 0) return null;
    return (
      filteredCategories.find((c) => c.id === selectedCatId) ||
      filteredCategories[0]
    );
  }, [filteredCategories, selectedCatId]);

  const activeSubCategory = useMemo(() => {
    if (!activeCategory || activeCategory.subCategories.length === 0) return null;
    return (
      activeCategory.subCategories.find((s) => s.id === selectedSubId) ||
      activeCategory.subCategories[0]
    );
  }, [activeCategory, selectedSubId]);

  const totalSubCount = useMemo(() => {
    if (!taxonomy) return 0;
    return taxonomy.categories.reduce((acc, c) => acc + c.subCategories.length, 0);
  }, [taxonomy]);

  const enrichedCount = useMemo(() => {
    if (!taxonomy) return 0;
    return taxonomy.categories.reduce(
      (acc, c) => acc + c.subCategories.filter((s) => s.enriched).length,
      0
    );
  }, [taxonomy]);

  if (!taxonomy) {
    return (
      <div className="rounded-lg border border-dashed border-[#D6CEBE] bg-white p-8 sm:p-12 text-center space-y-4">
        <FolderTree className="w-8 h-8 text-[#78716C] mx-auto" />
        <div className="space-y-1.5 max-w-lg mx-auto">
          <h2 className="text-xl sm:text-2xl font-medium text-[#1C1917]">
            Categorized Taxonomy &amp; Verified Citations
          </h2>
          <p className="text-sm text-[#57534E] leading-relaxed">
            {hasDocuments
              ? 'Your PDFs are extracted and ready. Run local categorization with Ollama to group findings into Main Categories and Sub-Categories with resources and citation links.'
              : 'Upload one or more PDFs in the Documents tab first, then categorize them into Main Categories, Sub-Categories, resources, and citations.'}
          </p>
        </div>
        {hasDocuments && (
          <button
            type="button"
            disabled={isCategorizing}
            onClick={() => void onCategorize()}
            className="min-h-[44px] inline-flex items-center gap-2 px-5 py-2.5 text-sm font-medium rounded-md bg-[#1E3A8A] text-white hover:bg-[#172D6B] disabled:opacity-60 transition-colors cursor-pointer whitespace-nowrap"
          >
            {isCategorizing ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <FolderTree className="w-4 h-4" />
            )}
            <span>
              {isCategorizing
                ? 'Categorizing Offline...'
                : 'Generate Categories & Sources'}
            </span>
          </button>
        )}
      </div>
    );
  }

  const isEnrichingActive = activeSubCategory
    ? enrichingSubIds.includes(activeSubCategory.id)
    : false;
  const anyEnriching = enrichingSubIds.length > 0;

  return (
    <div className="space-y-6">
      {/* Corpus Synthesis Header */}
      <section className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 space-y-4">
        <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
          <div className="space-y-1 max-w-3xl">
            <div className="flex flex-wrap items-center gap-2 text-xs text-[#57534E] font-mono tabular-nums">
              <span>{taxonomy.categories.length} Main Categories</span>
              <span aria-hidden="true">·</span>
              <span>{totalSubCount} Sub-Categories</span>
              <span aria-hidden="true">·</span>
              <span>
                {enrichedCount}/{totalSubCount} resolved
              </span>
            </div>
            <h1 className="text-xl sm:text-2xl lg:text-3xl font-medium text-[#1C1917]">
              Research Taxonomy &amp; Cited Resources
            </h1>
          </div>

          <div className="flex flex-wrap items-center gap-2.5 sm:gap-3 shrink-0">
            <div className="relative w-full sm:w-56">
              <Search className="w-3.5 h-3.5 text-[#78716C] absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={filterText}
                onChange={(e) => setFilterText(e.target.value)}
                placeholder="Search categories or citations..."
                aria-label="Search categories or citations"
                className="pl-8 pr-3 py-2 text-xs rounded-md border border-[#E4DEC9] bg-[#FBF9F5] text-[#1C1917] placeholder:text-[#A8A29E] focus:outline-none focus:border-[#1E3A8A] w-full"
              />
            </div>

            {enrichedCount < totalSubCount && (
              <button
                type="button"
                disabled={anyEnriching}
                onClick={() => void onEnrichAllPending()}
                className="min-h-[40px] inline-flex items-center gap-2 px-3.5 py-2 text-xs font-medium rounded-md border border-[#1E3A8A] text-[#1E3A8A] hover:bg-[#1E3A8A] hover:text-white disabled:opacity-50 transition-colors cursor-pointer whitespace-nowrap shrink-0"
              >
                {anyEnriching ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <Globe className="w-3.5 h-3.5" />
                )}
                <span>
                  {anyEnriching ? 'Resolving Sources...' : 'Resolve All Pending Sources'}
                </span>
              </button>
            )}

            <button
              type="button"
              disabled={isCategorizing || !hasDocuments}
              onClick={() => void onCategorize()}
              className="min-h-[40px] inline-flex items-center gap-2 px-3.5 py-2 text-xs font-medium rounded-md border border-[#E4DEC9] bg-[#F3EFE6]/60 text-[#1C1917] hover:bg-[#F3EFE6] disabled:opacity-50 transition-colors cursor-pointer whitespace-nowrap shrink-0"
            >
              {isCategorizing ? (
                <Loader2 className="w-3.5 h-3.5 animate-spin" />
              ) : (
                <RefreshCw className="w-3.5 h-3.5" />
              )}
              <span>Re-Categorize</span>
            </button>
          </div>
        </div>

        <p
          className="text-[15px] leading-relaxed text-[#44403C] border-t border-[#E4DEC9] pt-4 max-w-4xl"
          style={{ fontFamily: 'var(--font-serif)' }}
        >
          {taxonomy.corpusSummary}
        </p>
      </section>

      {/* Mobile/Tablet Switcher (< lg) */}
      <div className="lg:hidden flex items-center p-1 rounded-lg bg-[#F3EFE6] border border-[#E4DEC9]">
        <button
          type="button"
          onClick={() => setMobileView('tree')}
          className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap ${
            mobileView === 'tree'
              ? 'bg-white text-[#1C1917]'
              : 'text-[#57534E]'
          }`}
        >
          Categories ({filteredCategories.length})
        </button>
        <button
          type="button"
          onClick={() => setMobileView('detail')}
          className={`flex-1 min-h-[40px] px-3 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap truncate ${
            mobileView === 'detail'
              ? 'bg-white text-[#1C1917]'
              : 'text-[#57534E]'
          }`}
        >
          {activeSubCategory ? activeSubCategory.title : 'Details & Sources'}
        </button>
      </div>

      {/* Main Category -> Sub-Category Tree + Detail Pane */}
      <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        <aside
          className={`lg:col-span-4 rounded-lg border border-[#E4DEC9] bg-white overflow-hidden ${
            mobileView === 'tree' ? 'block' : 'hidden lg:block'
          }`}
        >
          <div className="px-5 py-3.5 border-b border-[#E4DEC9] bg-[#F3EFE6]/50">
            <h2 className="text-sm font-semibold text-[#1C1917] font-sans">
              Category Hierarchy
            </h2>
          </div>

          <div className="divide-y divide-[#E4DEC9]">
            {filteredCategories.length === 0 ? (
              <p className="p-6 text-xs text-[#57534E] text-center">
                No categories match &ldquo;{filterText}&rdquo;.
              </p>
            ) : (
              filteredCategories.map((cat, catIndex) => (
                <div key={cat.id} className="p-4 space-y-2.5">
                  <button
                    type="button"
                    onClick={() => {
                      setSelectedCatId(cat.id);
                      if (cat.subCategories[0]) {
                        setSelectedSubId(cat.subCategories[0].id);
                      }
                      setMobileView('detail');
                    }}
                    className="w-full text-left cursor-pointer group"
                  >
                    <div className="text-xs font-mono tabular-nums text-[#57534E]">
                      {String(catIndex + 1).padStart(2, '0')}. Main Category
                    </div>
                    <div
                      className={`text-base font-medium mt-0.5 transition-colors ${
                        activeCategory?.id === cat.id
                          ? 'text-[#1E3A8A]'
                          : 'text-[#1C1917] group-hover:text-[#1E3A8A]'
                      }`}
                      style={{ fontFamily: 'var(--font-display)' }}
                    >
                      {cat.title}
                    </div>
                  </button>

                  <div className="pl-3 space-y-1 border-l border-[#E4DEC9]">
                    {cat.subCategories.map((sub, subIdx) => {
                      const isSelected = activeSubCategory?.id === sub.id;
                      const isSubEnriching = enrichingSubIds.includes(sub.id);
                      return (
                        <button
                          key={sub.id}
                          type="button"
                          onClick={() => {
                            setSelectedCatId(cat.id);
                            setSelectedSubId(sub.id);
                            setMobileView('detail');
                          }}
                          className={`w-full min-h-[40px] text-left px-3 py-2 rounded-md text-xs transition-colors flex items-center justify-between gap-2 cursor-pointer ${
                            isSelected
                              ? 'bg-[#1E3A8A] text-white font-medium'
                              : 'text-[#44403C] hover:bg-[#F3EFE6]'
                          }`}
                        >
                          <span className="truncate">
                            {catIndex + 1}.{subIdx + 1} {sub.title}
                          </span>
                          <span className="shrink-0 flex items-center gap-1">
                            {isSubEnriching ? (
                              <Loader2 className="w-3 h-3 animate-spin" />
                            ) : sub.enriched ? (
                              <CheckCircle2
                                className={`w-3.5 h-3.5 ${
                                  isSelected ? 'text-white/90' : 'text-[#14532D]'
                                }`}
                              />
                            ) : null}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))
            )}
          </div>
        </aside>

        {activeCategory && activeSubCategory && (
          <div
            className={`lg:col-span-8 space-y-6 ${
              mobileView === 'detail' ? 'block' : 'hidden lg:block'
            }`}
          >
            <article className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 lg:p-8 space-y-6">
              <div className="space-y-2 border-b border-[#E4DEC9] pb-5">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div className="text-xs text-[#57534E]">
                    <span>{activeCategory.title}</span>
                    <span aria-hidden="true" className="mx-2">/</span>
                    <span>Sub-Category Synthesis</span>
                  </div>

                  <button
                    type="button"
                    disabled={isEnrichingActive}
                    onClick={() =>
                      void onEnrichSubCategory(activeCategory, activeSubCategory)
                    }
                    className="min-h-[38px] inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium rounded-md border border-[#E4DEC9] bg-[#FBF9F5] text-[#1E3A8A] hover:border-[#1E3A8A] disabled:opacity-50 transition-colors cursor-pointer whitespace-nowrap shrink-0"
                  >
                    {isEnrichingActive ? (
                      <Loader2 className="w-3.5 h-3.5 animate-spin" />
                    ) : (
                      <Globe className="w-3.5 h-3.5" />
                    )}
                    <span>
                      {isEnrichingActive
                        ? 'Resolving Offline Sources...'
                        : activeSubCategory.enriched
                        ? 'Refresh Sources'
                        : 'Resolve Resources & Citations'}
                    </span>
                  </button>
                </div>

                <h2 className="text-xl sm:text-2xl lg:text-3xl font-medium text-[#1C1917]">
                  {activeSubCategory.title}
                </h2>
                <p
                  className="text-base leading-relaxed text-[#44403C] max-w-prose"
                  style={{ fontFamily: 'var(--font-serif)' }}
                >
                  {activeSubCategory.summary}
                </p>
              </div>

              {activeSubCategory.keyFindings.length > 0 && (
                <div className="space-y-3">
                  <h3 className="text-sm font-semibold text-[#1C1917] font-sans">
                    Key Findings from Uploaded Texts
                  </h3>
                  <ul className="space-y-2.5">
                    {activeSubCategory.keyFindings.map((finding, idx) => (
                      <li
                        key={idx}
                        className="flex items-start gap-3 text-sm text-[#292524] leading-relaxed"
                      >
                        <span className="font-mono tabular-nums text-xs text-[#57534E] mt-1 shrink-0">
                          {String(idx + 1).padStart(2, '0')}.
                        </span>
                        <span>{finding}</span>
                      </li>
                    ))}
                  </ul>
                </div>
              )}

              {activeSubCategory.sourceExcerpts.length > 0 && (
                <div className="space-y-3 pt-2">
                  <h3 className="text-sm font-semibold text-[#1C1917] font-sans">
                    Grounded Document Excerpts
                  </h3>
                  <div className="space-y-3">
                    {activeSubCategory.sourceExcerpts.map((ex, idx) => (
                      <blockquote
                        key={idx}
                        className="rounded-md border border-[#E4DEC9] bg-[#FBF9F5] p-4 space-y-2"
                      >
                        <div className="flex items-start gap-2.5">
                          <Quote className="w-4 h-4 text-[#78716C] shrink-0 mt-0.5" />
                          <p
                            className="text-sm italic text-[#292524] leading-relaxed"
                            style={{ fontFamily: 'var(--font-serif)' }}
                          >
                            &ldquo;{ex.quote}&rdquo;
                          </p>
                        </div>
                        <footer className="pl-6.5 text-xs text-[#57534E] font-mono tabular-nums">
                          {ex.documentName} · Page {ex.pageNumber}
                        </footer>
                      </blockquote>
                    ))}
                  </div>
                </div>
              )}
            </article>

            {/* Further Reading Resources */}
            <section className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 lg:p-8 space-y-4">
              <div className="flex items-center justify-between gap-4 border-b border-[#E4DEC9] pb-3">
                <div className="flex items-center gap-2">
                  <Globe className="w-4 h-4 text-[#1E3A8A]" />
                  <h3 className="text-base font-semibold text-[#1C1917] font-sans">
                    Resources for Further Detail
                  </h3>
                </div>
                <span className="text-xs text-[#57534E] font-mono tabular-nums">
                  {activeSubCategory.resources.length} resource
                  {activeSubCategory.resources.length === 1 ? '' : 's'}
                </span>
              </div>

              {isEnrichingActive && activeSubCategory.resources.length === 0 ? (
                <div className="py-6 flex items-center gap-3 text-sm text-[#57534E]">
                  <Loader2 className="w-4 h-4 animate-spin text-[#1E3A8A]" />
                  <span>Synthesizing reading resources &amp; PDF references via local Ollama...</span>
                </div>
              ) : activeSubCategory.resources.length === 0 ? (
                <div className="py-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-sm text-[#57534E]">
                  <span>
                    Resolve this sub-category to organize further reading guides, survey references, and PDF-extracted links.
                  </span>
                  <button
                    type="button"
                    onClick={() =>
                      void onEnrichSubCategory(activeCategory, activeSubCategory)
                    }
                    className="text-xs font-medium text-[#1E3A8A] hover:underline cursor-pointer whitespace-nowrap"
                  >
                    Resolve Resources Now
                  </button>
                </div>
              ) : (
                <div className="divide-y divide-[#E4DEC9]">
                  {activeSubCategory.resources.map((res) => (
                    <div key={res.id} className="py-4 first:pt-1 last:pb-1 space-y-1.5">
                      <a
                        href={res.url}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="text-sm font-semibold text-[#1E3A8A] hover:underline inline-flex items-start gap-1.5 break-words"
                      >
                        <span>{res.title}</span>
                        <ExternalLink className="w-3.5 h-3.5 shrink-0 mt-0.5" />
                      </a>
                      {res.authorsOrSource && (
                        <div className="text-xs text-[#57534E]">
                          {res.authorsOrSource}
                        </div>
                      )}
                      <p className="text-sm text-[#44403C] leading-relaxed">
                        {res.description}
                      </p>
                      <a
                        href={res.url}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="block text-xs font-mono text-[#57534E] hover:text-[#1E3A8A] break-all"
                      >
                        {res.url}
                      </a>
                    </div>
                  ))}
                </div>
              )}
            </section>

            {/* Citations & Primary Sources */}
            <section className="rounded-lg border border-[#E4DEC9] bg-white p-5 sm:p-6 lg:p-8 space-y-4">
              <div className="flex items-center justify-between gap-4 border-b border-[#E4DEC9] pb-3">
                <div className="flex items-center gap-2">
                  <BookMarked className="w-4 h-4 text-[#9A3412]" />
                  <h3 className="text-base font-semibold text-[#1C1917] font-sans">
                    Sources &amp; Citations
                  </h3>
                </div>
                <span className="text-xs text-[#57534E] font-mono tabular-nums">
                  {activeSubCategory.citations.length} resolved link
                  {activeSubCategory.citations.length === 1 ? '' : 's'}
                </span>
              </div>

              {activeSubCategory.citations.length > 0 ? (
                <div className="divide-y divide-[#E4DEC9]">
                  {activeSubCategory.citations.map((cit, idx) => (
                    <div key={cit.id} className="py-4 first:pt-1 last:pb-1 space-y-1.5">
                      <div className="flex flex-wrap items-center gap-2 text-xs text-[#57534E]">
                        <span className="font-mono tabular-nums">
                          [{idx + 1}]
                        </span>
                        <span aria-hidden="true">·</span>
                        <span>
                          {cit.origin === 'pdf_extracted'
                            ? 'Extracted from PDF'
                            : 'Offline Reference Lookup'}
                        </span>
                        {cit.authorsOrSource && (
                          <>
                            <span aria-hidden="true">·</span>
                            <span>{cit.authorsOrSource}</span>
                          </>
                        )}
                      </div>

                      <a
                        href={cit.url}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="text-sm font-semibold text-[#1E3A8A] hover:underline inline-flex items-start gap-1.5 break-words"
                      >
                        <span>{cit.title}</span>
                        <ExternalLink className="w-3.5 h-3.5 shrink-0 mt-0.5" />
                      </a>

                      <p className="text-sm text-[#44403C] leading-relaxed">
                        {cit.description}
                      </p>

                      <a
                        href={cit.url}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="block text-xs font-mono text-[#57534E] hover:text-[#1E3A8A] break-all"
                      >
                        {cit.url}
                      </a>
                    </div>
                  ))}
                </div>
              ) : activeSubCategory.extractedCitations.length > 0 ? (
                <div className="space-y-3">
                  <p className="text-xs text-[#57534E]">
                    Raw citations identified in the uploaded PDFs (click Resolve Resources &amp; Citations above to organize links and descriptions):
                  </p>
                  <ul className="divide-y divide-[#E4DEC9]">
                    {activeSubCategory.extractedCitations.map((stub, idx) => (
                      <li key={idx} className="py-3 space-y-1">
                        <div className="text-sm font-medium text-[#1C1917]">
                          {stub.title}
                        </div>
                        <div className="text-xs text-[#57534E] break-words">
                          {stub.authorsOrVenue} · {stub.rawCitation}
                        </div>
                      </li>
                    ))}
                  </ul>
                </div>
              ) : (
                <p className="text-sm text-[#57534E] py-3">
                  Click Resolve Resources &amp; Citations above to organize primary academic citations for this sub-category.
                </p>
              )}
            </section>
          </div>
        )}
      </section>
    </div>
  );
};
