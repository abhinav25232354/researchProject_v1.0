import 'dotenv/config';
import express from 'express';
import fs from 'fs';
import JSZip from 'jszip';
import multer from 'multer';
import path from 'path';
import { fileURLToPath } from 'url';
import { createServer as createViteServer } from 'vite';
import crypto from 'crypto';

import {
  formatFriendlyError,
  FriendlyServerError,
  listOllamaModels,
  ollamaChatJson,
} from './server/ollama.ts';
import { extractPdfDocument } from './server/pdfExtractor.ts';
import {
  resolveIssueCoordinates,
  type RawAiThesisIssue,
} from './server/coordinateMatcher.ts';
import type {
  ExternalLinkItem,
  MainCategory,
  PageBreak,
  TaxonomyResult,
} from './src/types/research.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
app.use(express.json({ limit: '25mb' }));

// Allow cross-origin requests from local Flutter / mobile / desktop clients
app.use('/api', (req, res, next) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') {
    res.sendStatus(204);
    return;
  }
  next();
});

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 30 * 1024 * 1024,
    files: 20,
  },
  fileFilter: (_req, file, cb) => {
    const isPdf =
      file.mimetype === 'application/pdf' ||
      file.originalname.toLowerCase().endsWith('.pdf');
    if (!isPdf) {
      cb(
        new FriendlyServerError(
          400,
          'Unsupported File Type',
          `"${file.originalname}" is not a PDF document.`,
          'Please select one or more .pdf files.'
        )
      );
      return;
    }
    cb(null, true);
  },
});

// 0. Local Ollama Status & Available Models
app.get('/api/ollama/status', async (req, res) => {
  const baseUrl =
    typeof req.query.baseUrl === 'string' ? req.query.baseUrl : undefined;
  const status = await listOllamaModels(baseUrl);
  res.json(status);
});

// 1. Offline Multi-PDF Text & Link Extraction
app.post('/api/pdf/extract', (req, res) => {
  upload.array('pdfs', 20)(req, res, async (uploadErr) => {
    if (uploadErr) {
      const friendly = formatFriendlyError(uploadErr);
      res.status(friendly.status).json({
        title: friendly.title,
        error: friendly.message,
        hint: friendly.hint,
      });
      return;
    }

    const files = (req.files as Express.Multer.File[]) || [];
    if (files.length === 0) {
      res.status(400).json({
        title: 'No Files Selected',
        error: 'Please choose at least one PDF file to extract.',
      });
      return;
    }

    try {
      const documents = await Promise.all(
        files.map((file) =>
          extractPdfDocument(file.buffer, file.originalname, file.size)
        )
      );

      const embeddedLinks = Array.from(
        new Set(documents.flatMap((d) => d.embeddedLinks))
      );

      res.json({ documents, embeddedLinks });
    } catch (err) {
      const friendly = formatFriendlyError(err);
      res.status(friendly.status).json({
        title: friendly.title,
        error: friendly.message,
        hint: friendly.hint,
      });
    }
  });
});

// 2. Categorize Extracted PDFs into Main Categories & Sub-Categories via Ollama
app.post('/api/research/categorize', async (req, res) => {
  try {
    const { documents, ollamaUrl, ollamaModel } = req.body as {
      documents?: Array<{
        fileName: string;
        embeddedLinks?: string[];
        pages: Array<{ pageNumber: number; text: string }>;
      }>;
      ollamaUrl?: string;
      ollamaModel?: string;
    };

    if (!Array.isArray(documents) || documents.length === 0) {
      throw new FriendlyServerError(
        400,
        'No Documents Ready',
        'Please upload and extract at least one PDF before categorizing.'
      );
    }

    const maxCharsPerDoc = Math.floor(42000 / Math.max(1, documents.length));
    const corpusBlocks = documents.map((doc) => {
      let docBody = '';
      for (const page of doc.pages) {
        const marker = `\n[Page ${page.pageNumber}]\n${page.text}`;
        if (docBody.length + marker.length > maxCharsPerDoc) {
          const remaining = Math.max(0, maxCharsPerDoc - docBody.length);
          if (remaining > 180) {
            docBody += marker.slice(0, remaining) + '\n...[excerpt trimmed]';
          }
          break;
        }
        docBody += marker;
      }
      const linksNote =
        doc.embeddedLinks && doc.embeddedLinks.length > 0
          ? `\nExtracted PDF Links/DOIs:\n${doc.embeddedLinks.slice(0, 25).join('\n')}`
          : '';
      return `=== DOCUMENT: ${doc.fileName} ===${docBody}${linksNote}`;
    });

    interface RawCategorizeResponse {
      corpusSummary?: string;
      categories?: Array<{
        title?: string;
        summary?: string;
        subCategories?: Array<{
          title?: string;
          summary?: string;
          keyFindings?: string[];
          sourceExcerpts?: Array<{
            documentName?: string;
            pageNumber?: number;
            quote?: string;
          }>;
          extractedCitations?: Array<{
            rawCitation?: string;
            title?: string;
            authorsOrVenue?: string;
            searchQuery?: string;
          }>;
        }>;
      }>;
    }

    const { data: raw } = await ollamaChatJson<RawCategorizeResponse>({
      baseUrl: ollamaUrl,
      model: ollamaModel,
      systemPrompt:
        'You are a meticulous academic research synthesizer. Return strictly valid JSON matching the requested schema with no extra commentary.',
      userPrompt: `Analyze these research PDF texts and organize them into 2 to 4 Main Categories, each containing 2 to 3 Sub-Categories.

Return valid JSON in this exact shape:
{
  "corpusSummary": "2-3 sentence synthesis across all uploaded papers",
  "categories": [
    {
      "title": "Main Category Title",
      "summary": "Concise overview of this main theme",
      "subCategories": [
        {
          "title": "Sub-Category Title",
          "summary": "Focused explanation of this sub-topic",
          "keyFindings": ["Concrete finding 1", "Concrete finding 2"],
          "sourceExcerpts": [
            { "documentName": "file.pdf", "pageNumber": 1, "quote": "short verbatim quote" }
          ],
          "extractedCitations": [
            { "rawCitation": "citation text or reference", "title": "Work title", "authorsOrVenue": "Author / Year / Venue", "searchQuery": "DOI or URL if present in text" }
          ]
        }
      ]
    }
  ]
}

Research Corpus:
${corpusBlocks.join('\n\n')}`,
      fallback: { corpusSummary: '', categories: [] },
    });

    const categories: MainCategory[] = (raw.categories || []).map((cat) => ({
      id: crypto.randomUUID(),
      title: (cat.title || 'Research Theme').trim(),
      summary: (cat.summary || '').trim(),
      subCategories: (cat.subCategories || []).map((sub) => ({
        id: crypto.randomUUID(),
        title: (sub.title || 'Sub-Topic').trim(),
        summary: (sub.summary || '').trim(),
        keyFindings: (sub.keyFindings || []).filter(Boolean),
        sourceExcerpts: (sub.sourceExcerpts || []).map((ex) => ({
          documentName: ex.documentName || documents[0].fileName,
          pageNumber: Number(ex.pageNumber) || 1,
          quote: ex.quote || '',
        })),
        extractedCitations: (sub.extractedCitations || []).map((c) => ({
          rawCitation: c.rawCitation || '',
          title: c.title || 'Cited Work',
          authorsOrVenue: c.authorsOrVenue || '',
          searchQuery: c.searchQuery || '',
        })),
        resources: [],
        citations: [],
        enriched: false,
      })),
    }));

    if (categories.length === 0) {
      throw new FriendlyServerError(
        422,
        'Categorization Needs Retry',
        'The local model did not return structured categories for this corpus.',
        'Try running Categorize & Find Sources again or switching to a larger local model like qwen2.5 or llama3.1.'
      );
    }

    const taxonomy: TaxonomyResult = {
      corpusSummary:
        raw.corpusSummary ||
        `Synthesized ${categories.length} thematic categories across ${documents.length} PDF document(s).`,
      generatedAt: new Date().toISOString(),
      categories,
    };

    res.json({ taxonomy });
  } catch (err) {
    const friendly = formatFriendlyError(err);
    res.status(friendly.status).json({
      title: friendly.title,
      error: friendly.message,
      hint: friendly.hint,
    });
  }
});

// 3. Offline Resource & Citation Resolution via Ollama + PDF-Extracted Links/DOIs
app.post('/api/research/enrich', async (req, res) => {
  try {
    const {
      categoryTitle,
      subCategory,
      embeddedLinks = [],
      ollamaUrl,
      ollamaModel,
    } = req.body as {
      categoryTitle: string;
      subCategory: {
        id: string;
        title: string;
        summary: string;
        extractedCitations?: Array<{
          rawCitation: string;
          title: string;
          authorsOrVenue: string;
          searchQuery: string;
        }>;
      };
      embeddedLinks?: string[];
      ollamaUrl?: string;
      ollamaModel?: string;
    };

    if (!subCategory || !subCategory.title) {
      throw new FriendlyServerError(
        400,
        'Missing Sub-Category',
        'Select a sub-category before resolving resources and citations.'
      );
    }

    const citationsInput = (subCategory.extractedCitations || [])
      .slice(0, 6)
      .map(
        (c, idx) =>
          `${idx + 1}. "${c.title}" (${c.authorsOrVenue}) — ${c.rawCitation}`
      )
      .join('\n');

    const linksInput = embeddedLinks.slice(0, 30).join('\n');

    interface RawEnrichResponse {
      resources?: Array<{
        title?: string;
        description?: string;
        url?: string;
        authorsOrSource?: string;
      }>;
      citations?: Array<{
        title?: string;
        description?: string;
        url?: string;
        authorsOrSource?: string;
        origin?: string;
      }>;
    }

    const { data: parsed } = await ollamaChatJson<RawEnrichResponse>({
      baseUrl: ollamaUrl,
      model: ollamaModel,
      systemPrompt:
        'You are an offline scholarly bibliographer. Return ONLY valid JSON with no extra text. Never invent fake URLs—use URLs/DOIs found in the PDF links list or construct standard reference lookup URLs (e.g. https://scholar.google.com/scholar?q=..., https://doi.org/...).',
      userPrompt: `For the academic sub-category "${subCategory.title}" under "${categoryTitle}":
Context: ${subCategory.summary}

PDF-Extracted Citations:
${citationsInput || '(No inline citations listed — summarize key foundational works relevant to this sub-topic.)'}

URLs & DOIs Extracted Directly from the PDFs:
${linksInput || '(None embedded in PDF)'}

Return valid JSON in this exact shape:
{
  "resources": [
    {
      "title": "Authoritative textbook, monograph, or reference topic",
      "description": "Why this resource deepens understanding of ${subCategory.title}",
      "url": "PDF-extracted URL if applicable, or standard https://scholar.google.com/scholar?q=... lookup link",
      "authorsOrSource": "Publisher / Field / Handbook"
    }
  ],
  "citations": [
    {
      "title": "Citation title",
      "description": "Concise summary of what this source contributes",
      "url": "Matching PDF URL/DOI or https://scholar.google.com/scholar?q=... link",
      "authorsOrSource": "Authors · Year · Journal",
      "origin": "pdf_extracted"
    }
  ]
}`,
      fallback: { resources: [], citations: [] },
    });

    const normalizeUrl = (candidate: string | undefined, title: string): string => {
      if (candidate && /^https?:\/\/[^\s]+$/i.test(candidate.trim())) {
        return candidate.trim();
      }
      return `https://scholar.google.com/scholar?q=${encodeURIComponent(title)}`;
    };

    const resources: ExternalLinkItem[] = (parsed.resources || [])
      .map((item): ExternalLinkItem | null => {
        const title = item.title?.trim();
        if (!title) return null;
        return {
          id: crypto.randomUUID(),
          title,
          description: (
            item.description || 'Recommended scholarly reference for deeper study.'
          ).trim(),
          url: normalizeUrl(item.url, title),
          origin: 'offline_reference',
          authorsOrSource: item.authorsOrSource?.trim(),
        };
      })
      .filter((x): x is ExternalLinkItem => x !== null);

    let citations: ExternalLinkItem[] = (parsed.citations || [])
      .map((item): ExternalLinkItem | null => {
        const title = item.title?.trim();
        if (!title) return null;
        return {
          id: crypto.randomUUID(),
          title,
          description: (
            item.description || 'Primary citation referenced in the uploaded PDFs.'
          ).trim(),
          url: normalizeUrl(item.url, `${title} ${item.authorsOrSource || ''}`),
          origin:
            item.origin === 'pdf_extracted'
              ? 'pdf_extracted'
              : 'offline_reference',
          authorsOrSource: item.authorsOrSource?.trim(),
        };
      })
      .filter((x): x is ExternalLinkItem => x !== null);

    // Fallback: surface extracted PDF citation stubs directly if local model returned empty list
    if (citations.length === 0 && (subCategory.extractedCitations || []).length > 0) {
      citations = (subCategory.extractedCitations || []).map((stub) => ({
        id: crypto.randomUUID(),
        title: stub.title,
        description: stub.rawCitation || 'Citation extracted from uploaded PDF.',
        url: normalizeUrl(stub.searchQuery, stub.title),
        origin: 'pdf_extracted',
        authorsOrSource: stub.authorsOrVenue,
      }));
    }

    res.json({
      subCategoryId: subCategory.id,
      resources,
      citations,
    });
  } catch (err) {
    const friendly = formatFriendlyError(err);
    res.status(friendly.status).json({
      title: friendly.title,
      error: friendly.message,
      hint: friendly.hint,
    });
  }
});

// 4. Generate Abstract via Local Ollama
app.post('/api/research/abstract', async (req, res) => {
  try {
    const {
      text,
      style = 'structured',
      targetWords = 250,
      sourceLabel = 'Completed Manuscript',
      ollamaUrl,
      ollamaModel,
    } = req.body as {
      text?: string;
      style?: 'structured' | 'paragraph';
      targetWords?: number;
      sourceLabel?: string;
      ollamaUrl?: string;
      ollamaModel?: string;
    };

    if (!text || text.trim().length < 80) {
      throw new FriendlyServerError(
        400,
        'More Research Text Needed',
        'Please provide at least a few paragraphs of completed research before generating an abstract.',
        'Upload a completed paper PDF or paste your manuscript into the editor.'
      );
    }

    const clippedText = text.slice(0, 48000);
    const safeWordTarget = Math.max(100, Math.min(500, Number(targetWords) || 250));

    interface RawAbstractResponse {
      suggestedTitle?: string;
      abstractText?: string;
      sections?: {
        background?: string;
        objective?: string;
        methods?: string;
        results?: string;
        conclusion?: string;
      };
      keywords?: string[];
    }

    const { data: parsed } = await ollamaChatJson<RawAbstractResponse>({
      baseUrl: ollamaUrl,
      model: ollamaModel,
      systemPrompt:
        'You are an academic journal editor. Return ONLY valid JSON matching the requested schema.',
      userPrompt: `Draft a publication-grade academic abstract (~${safeWordTarget} words) for the manuscript "${sourceLabel}".
Format: ${
        style === 'structured'
          ? 'Structured IMRaD abstract clearly covering Background, Objective, Methods, Results, and Conclusion in abstractText as well as the sections object.'
          : 'Single cohesive academic paragraph in abstractText, while also populating the sections breakdown.'
      }

Return valid JSON in this exact shape:
{
  "suggestedTitle": "Academic title",
  "abstractText": "Complete ready-to-use abstract",
  "sections": {
    "background": "...",
    "objective": "...",
    "methods": "...",
    "results": "...",
    "conclusion": "..."
  },
  "keywords": ["keyword 1", "keyword 2", "keyword 3", "keyword 4"]
}

Manuscript Text:
${clippedText}`,
      fallback: {},
    });

    const abstractText = (parsed.abstractText || '').trim();
    if (!abstractText) {
      throw new FriendlyServerError(
        422,
        'Abstract Generation Needs Retry',
        'The local model did not return an abstract body.',
        'Try clicking Make Abstract again or switching to another installed Ollama model.'
      );
    }

    const actualWordCount = abstractText.split(/\s+/).filter(Boolean).length;

    res.json({
      abstract: {
        id: crypto.randomUUID(),
        sourceLabel,
        style,
        targetWords: safeWordTarget,
        suggestedTitle: (parsed.suggestedTitle || sourceLabel).trim(),
        abstractText,
        wordCount: actualWordCount,
        sections: {
          background: parsed.sections?.background || '',
          objective: parsed.sections?.objective || '',
          methods: parsed.sections?.methods || '',
          results: parsed.sections?.results || '',
          conclusion: parsed.sections?.conclusion || '',
        },
        keywords: (parsed.keywords || []).slice(0, 6),
        generatedAt: new Date().toISOString(),
      },
    });
  } catch (err) {
    const friendly = formatFriendlyError(err);
    res.status(friendly.status).json({
      title: friendly.title,
      error: friendly.message,
      hint: friendly.hint,
    });
  }
});

// 5. Refine Thesis via Local Ollama + Deterministic Coordinate Matcher
app.post('/api/thesis/refine', async (req, res) => {
  try {
    const { text, pageBreaks, ollamaUrl, ollamaModel } = req.body as {
      text?: string;
      pageBreaks?: PageBreak[];
      ollamaUrl?: string;
      ollamaModel?: string;
    };

    if (!text || text.trim().length < 20) {
      throw new FriendlyServerError(
        400,
        'Thesis Text Required',
        'Please paste your thesis text or load an uploaded PDF before running refinement.'
      );
    }

    const lines = text.split('\n');
    const numberedLines = lines.map((l, idx) => `${idx + 1}: ${l}`);

    const chunks: Array<{ startLine: number; content: string }> = [];
    let currentChunkLines: string[] = [];
    let currentCharLen = 0;
    let chunkStartLine = 1;

    for (let i = 0; i < numberedLines.length; i++) {
      const numbered = numberedLines[i];
      if (currentCharLen + numbered.length > 8500 && currentChunkLines.length > 0) {
        chunks.push({
          startLine: chunkStartLine,
          content: currentChunkLines.join('\n'),
        });
        currentChunkLines = [];
        currentCharLen = 0;
        chunkStartLine = i + 1;
      }
      currentChunkLines.push(numbered);
      currentCharLen += numbered.length + 1;
    }
    if (currentChunkLines.length > 0) {
      chunks.push({
        startLine: chunkStartLine,
        content: currentChunkLines.join('\n'),
      });
    }

    interface RawThesisResponse {
      issues?: RawAiThesisIssue[];
    }

    const allRawIssues: RawAiThesisIssue[] = [];

    for (const chunk of chunks.slice(0, 6)) {
      const { data: parsed } = await ollamaChatJson<RawThesisResponse>({
        baseUrl: ollamaUrl,
        model: ollamaModel,
        systemPrompt:
          'You are a strict academic thesis copyeditor. Return ONLY valid JSON with no markdown commentary.',
        userPrompt: `Audit this line-numbered thesis excerpt for genuine issues:
- "tense": verb tense differences or inconsistent tense shifts (include tenseNote explaining the target tense).
- "grammar": grammatical errors, wrong articles/prepositions, faulty syntax.
- "agreement": subject-verb or pronoun-antecedent disagreement.
- "punctuation": comma splices, missing punctuation, apostrophe or semicolon mistakes.
- "clarity": ambiguous or awkward academic phrasing.

RULES:
1. "originalText" MUST be copied VERBATIM (character-for-character exact substring WITHOUT the leading "LINE: " number prefix).
2. "suggestedText" must be the clean replacement for "originalText".
3. "approximateLine" must be the integer line number before the colon.

Return valid JSON:
{
  "issues": [
    {
      "type": "grammar | tense | agreement | punctuation | clarity",
      "originalText": "verbatim substring",
      "suggestedText": "corrected substring",
      "explanation": "brief explanation",
      "tenseNote": "optional note when type is tense",
      "approximateLine": 1
    }
  ]
}

Excerpt:
${chunk.content}`,
        fallback: { issues: [] },
      });

      if (Array.isArray(parsed.issues)) {
        allRawIssues.push(...parsed.issues);
      }
    }

    const resolvedIssues = resolveIssueCoordinates(text, allRawIssues, pageBreaks);

    res.json({
      issues: resolvedIssues,
      auditedAt: new Date().toISOString(),
    });
  } catch (err) {
    const friendly = formatFriendlyError(err);
    res.status(friendly.status).json({
      title: friendly.title,
      error: friendly.message,
      hint: friendly.hint,
    });
  }
});

// 6. Download Complete Offline Flutter Project (.zip)
app.get('/api/flutter/archive', async (_req, res) => {
  try {
    const flutterRoot = path.resolve(__dirname, 'flutter_app');
    if (!fs.existsSync(flutterRoot)) {
      res.status(404).json({
        title: 'Archive Unavailable',
        error: 'Flutter project folder was not found on disk.',
      });
      return;
    }

    const zip = new JSZip();
    const addDirToZip = (dirPath: string, zipFolder: JSZip) => {
      const entries = fs.readdirSync(dirPath, { withFileTypes: true });
      for (const entry of entries) {
        if (
          entry.name === 'build' ||
          entry.name === '.dart_tool' ||
          entry.name.startsWith('.')
        ) {
          continue;
        }
        const fullPath = path.join(dirPath, entry.name);
        if (entry.isDirectory()) {
          const nextFolder = zipFolder.folder(entry.name);
          if (nextFolder) addDirToZip(fullPath, nextFolder);
        } else if (entry.isFile()) {
          zipFolder.file(entry.name, fs.readFileSync(fullPath));
        }
      }
    };

    const rootFolder = zip.folder('folio_thesis_flutter');
    if (rootFolder) {
      addDirToZip(flutterRoot, rootFolder);
    }

    const buffer = await zip.generateAsync({ type: 'nodebuffer' });
    res.setHeader('Content-Type', 'application/zip');
    res.setHeader(
      'Content-Disposition',
      'attachment; filename="folio-thesis-flutter.zip"'
    );
    res.send(buffer);
  } catch (err) {
    const friendly = formatFriendlyError(err);
    res.status(friendly.status).json({
      title: friendly.title,
      error: friendly.message,
      hint: friendly.hint,
    });
  }
});

async function startServer() {
  const PORT = Number(process.env.PORT) || 3000;

  if (process.env.NODE_ENV !== 'production') {
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.resolve(__dirname, 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`Folio & Thesis offline Ollama server listening on http://0.0.0.0:${PORT}`);
  });
}

startServer().catch((err) => {
  console.error('Failed to start server:', err);
  process.exit(1);
});
