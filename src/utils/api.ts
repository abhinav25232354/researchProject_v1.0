import type {
  AbstractResult,
  ExternalLinkItem,
  FriendlyNotice,
  MainCategory,
  OllamaStatus,
  PageBreak,
  ResearchDocument,
  SubCategory,
  TaxonomyResult,
  ThesisIssue,
} from '../types/research.ts';

export class FriendlyClientError extends Error {
  notice: FriendlyNotice;

  constructor(notice: FriendlyNotice) {
    super(notice.message);
    this.notice = notice;
  }
}

async function handleApiResponse<T>(res: Response): Promise<T> {
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const title =
      (data && typeof data.title === 'string' && data.title) ||
      'Unable to Complete Action';
    const message =
      (data && typeof data.error === 'string' && data.error) ||
      'Please check your input or local Ollama connection and try again.';
    const hint =
      data && typeof data.hint === 'string' ? data.hint : undefined;
    const isOllama =
      title.toLowerCase().includes('ollama') ||
      message.toLowerCase().includes('ollama') ||
      res.status === 503;

    throw new FriendlyClientError({
      title,
      message,
      hint,
      actionType: isOllama ? 'ollama_settings' : undefined,
    });
  }
  return data as T;
}

export function toFriendlyNotice(err: unknown): FriendlyNotice {
  if (err instanceof FriendlyClientError) {
    return err.notice;
  }
  const msg = err instanceof Error ? err.message : String(err);
  if (msg.toLowerCase().includes('fetch') || msg.toLowerCase().includes('network')) {
    return {
      title: 'Local Server Unreachable',
      message: 'Could not reach the local processing service.',
      hint: 'Ensure the application server and Ollama are running locally.',
      actionType: 'ollama_settings',
    };
  }
  return {
    title: 'Processing Notice',
    message: msg || 'Something interrupted this operation.',
  };
}

export async function fetchOllamaStatus(baseUrl?: string): Promise<OllamaStatus> {
  try {
    const query = baseUrl ? `?baseUrl=${encodeURIComponent(baseUrl)}` : '';
    const res = await fetch(`/api/ollama/status${query}`);
    return (await res.json()) as OllamaStatus;
  } catch {
    return {
      connected: false,
      baseUrl: baseUrl || 'http://127.0.0.1:11434',
      models: [],
      activeModel: '',
      hint: 'Unable to reach local server status endpoint.',
    };
  }
}

export async function uploadAndExtractPdfs(
  files: File[]
): Promise<{ documents: ResearchDocument[]; embeddedLinks: string[] }> {
  const formData = new FormData();
  for (const file of files) {
    formData.append('pdfs', file);
  }
  const res = await fetch('/api/pdf/extract', {
    method: 'POST',
    body: formData,
  });
  return handleApiResponse<{ documents: ResearchDocument[]; embeddedLinks: string[] }>(res);
}

export async function categorizeDocuments(
  documents: ResearchDocument[],
  ollamaUrl?: string,
  ollamaModel?: string
): Promise<TaxonomyResult> {
  const payload = documents.map((d) => ({
    fileName: d.fileName,
    embeddedLinks: d.embeddedLinks,
    pages: d.pages,
  }));
  const res = await fetch('/api/research/categorize', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ documents: payload, ollamaUrl, ollamaModel }),
  });
  const data = await handleApiResponse<{ taxonomy: TaxonomyResult }>(res);
  return data.taxonomy;
}

export async function enrichSubCategoryLinks(
  category: MainCategory,
  subCategory: SubCategory,
  embeddedLinks: string[],
  ollamaUrl?: string,
  ollamaModel?: string
): Promise<{
  subCategoryId: string;
  resources: ExternalLinkItem[];
  citations: ExternalLinkItem[];
}> {
  const res = await fetch('/api/research/enrich', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      categoryTitle: category.title,
      subCategory,
      embeddedLinks,
      ollamaUrl,
      ollamaModel,
    }),
  });
  return handleApiResponse<{
    subCategoryId: string;
    resources: ExternalLinkItem[];
    citations: ExternalLinkItem[];
  }>(res);
}

export async function generateResearchAbstract(params: {
  text: string;
  style: 'structured' | 'paragraph';
  targetWords: number;
  sourceLabel: string;
  ollamaUrl?: string;
  ollamaModel?: string;
}): Promise<AbstractResult> {
  const res = await fetch('/api/research/abstract', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(params),
  });
  const data = await handleApiResponse<{ abstract: AbstractResult }>(res);
  return data.abstract;
}

export async function auditThesisText(params: {
  text: string;
  pageBreaks?: PageBreak[];
  ollamaUrl?: string;
  ollamaModel?: string;
}): Promise<{ issues: ThesisIssue[]; auditedAt: string }> {
  const res = await fetch('/api/thesis/refine', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(params),
  });
  return handleApiResponse<{ issues: ThesisIssue[]; auditedAt: string }>(res);
}
