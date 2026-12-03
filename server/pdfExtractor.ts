import { extractText, extractLinks } from 'unpdf';
import crypto from 'crypto';
import type { ExtractedPage, PageBreak, ResearchDocument } from '../src/types/research.ts';
import { FriendlyServerError } from './ollama.ts';

function normalizePageText(raw: string): string {
  return raw
    .replace(/\r\n/g, '\n')
    .replace(/\r/g, '\n')
    .replace(/[ \t]+\n/g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

function buildConcatenatedDocument(pages: ExtractedPage[]): {
  fullText: string;
  pageBreaks: PageBreak[];
} {
  const pageBreaks: PageBreak[] = [];
  let cursor = 0;
  const segments: string[] = [];

  for (let i = 0; i < pages.length; i++) {
    const page = pages[i];
    const cleanText = page.text;
    const startOffset = cursor;
    const endOffset = startOffset + cleanText.length;
    pageBreaks.push({
      pageNumber: page.pageNumber,
      startOffset,
      endOffset,
    });
    segments.push(cleanText);
    cursor = endOffset;
    if (i < pages.length - 1) {
      cursor += 2;
    }
  }

  return {
    fullText: segments.join('\n\n'),
    pageBreaks,
  };
}

function extractUrlsAndDoisFromText(text: string): string[] {
  const found = new Set<string>();

  const urlRegex = /https?:\/\/[^\s<>()[\]"']+/gi;
  for (const match of text.matchAll(urlRegex)) {
    const cleaned = match[0].replace(/[.,;:\])}]+$/, '');
    if (cleaned.length > 10) {
      found.add(cleaned);
    }
  }

  const doiRegex = /\b(10\.\d{4,9}\/[-._;()/:A-Za-z0-9]+)\b/g;
  for (const match of text.matchAll(doiRegex)) {
    const cleanedDoi = match[1].replace(/[.,;:\])}]+$/, '');
    if (cleanedDoi.length > 7) {
      found.add(`https://doi.org/${cleanedDoi}`);
    }
  }

  return Array.from(found);
}

export async function extractPdfDocument(
  buffer: Buffer,
  fileName: string,
  fileSize: number
): Promise<ResearchDocument> {
  const uint8 = new Uint8Array(buffer);
  let pages: ExtractedPage[] = [];
  let embeddedLinks: string[] = [];

  try {
    const [textResult, linkResult] = await Promise.all([
      extractText(uint8, { mergePages: false }),
      extractLinks(uint8).catch(() => ({ totalPages: 0, links: [] as string[][] })),
    ]);

    const annotationLinks = (linkResult.links || [])
      .flat()
      .filter((url) => typeof url === 'string' && /^https?:\/\//i.test(url));

    pages = (textResult.text || []).map((pageStr, idx) => ({
      pageNumber: idx + 1,
      text: normalizePageText(pageStr || ''),
    }));

    const textCombined = pages.map((p) => p.text).join('\n\n');
    const inlineLinks = extractUrlsAndDoisFromText(textCombined);

    embeddedLinks = Array.from(new Set([...annotationLinks, ...inlineLinks]));
  } catch {
    throw new FriendlyServerError(
      400,
      'Could Not Read PDF File',
      `"${fileName}" appears corrupted, encrypted, or not a valid PDF document.`,
      'Try re-saving the PDF without password protection or exporting a fresh copy.'
    );
  }

  if (pages.length === 0) {
    pages = [{ pageNumber: 1, text: '' }];
  }

  const { fullText, pageBreaks } = buildConcatenatedDocument(pages);
  const totalReadableChars = fullText.replace(/[^a-zA-Z0-9]/g, '').length;

  if (totalReadableChars < 20) {
    throw new FriendlyServerError(
      422,
      'PDF Contains Scanned Images Only',
      `"${fileName}" does not contain selectable text for offline extraction.`,
      'Run local OCR on the PDF first or paste the text directly into the Abstract or Thesis editors.'
    );
  }

  const wordCount = fullText
    .trim()
    .split(/\s+/)
    .filter(Boolean).length;

  return {
    id: crypto.randomUUID(),
    fileName,
    fileSize,
    uploadedAt: new Date().toISOString(),
    pageCount: pages.length,
    wordCount,
    pages,
    pageBreaks,
    fullText,
    embeddedLinks,
    extractionMethod: 'parser',
  };
}
