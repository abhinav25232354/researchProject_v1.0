import type { WorkspaceState } from '../types/research.ts';

const DB_NAME = 'folio_thesis_workspace_db';
const DB_VERSION = 1;
const STORE_NAME = 'workspace';
const WORKSPACE_KEY = 'active_session';
const LOCAL_FALLBACK_KEY = 'folio_thesis_workspace_fallback';

export function createEmptyWorkspace(): WorkspaceState {
  return {
    documents: [],
    taxonomy: null,
    abstractDraftSourceText: '',
    abstractDraftSourceDocId: 'custom',
    abstractResult: null,
    thesisSession: {
      sourceLabel: 'Manuscript Draft',
      originalText: '',
      currentText: '',
      pageBreaks: [],
      issues: [],
      auditedAt: null,
    },
    ollamaUrl: 'http://127.0.0.1:11434',
    ollamaModel: '',
  };
}

function openDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) {
        db.createObjectStore(STORE_NAME);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('Failed to open IndexedDB'));
  });
}

export async function loadWorkspace(): Promise<WorkspaceState> {
  try {
    const db = await openDb();
    return await new Promise<WorkspaceState>((resolve) => {
      const tx = db.transaction(STORE_NAME, 'readonly');
      const store = tx.objectStore(STORE_NAME);
      const req = store.get(WORKSPACE_KEY);
      req.onsuccess = () => {
        if (req.result) {
          resolve({ ...createEmptyWorkspace(), ...(req.result as Partial<WorkspaceState>) });
        } else {
          resolve(createEmptyWorkspace());
        }
      };
      req.onerror = () => resolve(createEmptyWorkspace());
    });
  } catch {
    try {
      const raw = localStorage.getItem(LOCAL_FALLBACK_KEY);
      if (raw) {
        return { ...createEmptyWorkspace(), ...(JSON.parse(raw) as Partial<WorkspaceState>) };
      }
    } catch {
      // ignore
    }
    return createEmptyWorkspace();
  }
}

export async function saveWorkspace(state: WorkspaceState): Promise<void> {
  try {
    const db = await openDb();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      const store = tx.objectStore(STORE_NAME);
      const req = store.put(state, WORKSPACE_KEY);
      req.onsuccess = () => resolve();
      req.onerror = () => reject(req.error);
    });
  } catch {
    try {
      localStorage.setItem(LOCAL_FALLBACK_KEY, JSON.stringify(state));
    } catch {
      // storage quota exceeded on fallback
    }
  }
}

export async function clearWorkspaceStorage(): Promise<void> {
  try {
    const db = await openDb();
    await new Promise<void>((resolve) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).delete(WORKSPACE_KEY);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
  } catch {
    // ignore
  }
  try {
    localStorage.removeItem(LOCAL_FALLBACK_KEY);
  } catch {
    // ignore
  }
}

export function buildDossierMarkdown(state: WorkspaceState): string {
  const lines: string[] = [];
  lines.push('# Research Dossier — Folio & Thesis');
  lines.push(`Exported: ${new Date().toLocaleString()}`);
  lines.push('');

  if (state.documents.length > 0) {
    lines.push('## Source PDFs');
    for (const doc of state.documents) {
      lines.push(
        `- **${doc.fileName}** (${doc.pageCount} pages · ${doc.wordCount.toLocaleString()} words)`
      );
    }
    lines.push('');
  }

  if (state.taxonomy) {
    lines.push('## Categorized Synthesis & Sources');
    lines.push(state.taxonomy.corpusSummary);
    lines.push('');
    state.taxonomy.categories.forEach((cat, idx) => {
      lines.push(`### ${idx + 1}. ${cat.title}`);
      lines.push(cat.summary);
      lines.push('');
      cat.subCategories.forEach((sub, sIdx) => {
        lines.push(`#### ${idx + 1}.${sIdx + 1} ${sub.title}`);
        lines.push(sub.summary);
        lines.push('');
        if (sub.keyFindings.length > 0) {
          lines.push('**Key Findings:**');
          sub.keyFindings.forEach((f) => lines.push(`- ${f}`));
          lines.push('');
        }
        if (sub.resources.length > 0) {
          lines.push('**Further Reading Resources:**');
          sub.resources.forEach((r) =>
            lines.push(`- [${r.title}](${r.url}) — ${r.description}`)
          );
          lines.push('');
        }
        if (sub.citations.length > 0) {
          lines.push('**Citations & Primary Sources:**');
          sub.citations.forEach((c) =>
            lines.push(`- [${c.title}](${c.url}) — ${c.description}`)
          );
          lines.push('');
        }
      });
    });
  }

  if (state.abstractResult) {
    lines.push('## Generated Abstract');
    lines.push(`### ${state.abstractResult.suggestedTitle}`);
    lines.push(state.abstractResult.abstractText);
    if (state.abstractResult.keywords.length > 0) {
      lines.push(`**Keywords:** ${state.abstractResult.keywords.join(', ')}`);
    }
    lines.push('');
  }

  if (state.thesisSession.currentText.trim()) {
    lines.push('## Thesis Manuscript (Current Version)');
    lines.push(state.thesisSession.currentText);
    lines.push('');
  }

  return lines.join('\n');
}

export function triggerFileDownload(
  content: string,
  fileName: string,
  mimeType: string
): void {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = fileName;
  document.body.appendChild(anchor);
  anchor.click();
  document.body.removeChild(anchor);
  URL.revokeObjectURL(url);
}
