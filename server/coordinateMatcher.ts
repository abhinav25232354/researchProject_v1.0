import crypto from 'crypto';
import { computeCoordinatesForRange } from '../src/utils/coordinates.ts';
import type { PageBreak, ThesisIssue, ThesisIssueType } from '../src/types/research.ts';

export interface RawAiThesisIssue {
  type: string;
  originalText: string;
  suggestedText: string;
  explanation: string;
  tenseNote?: string;
  approximateLine?: number;
}

function normalizeIssueType(rawType: string): ThesisIssueType {
  const lower = (rawType || '').toLowerCase();
  if (lower.includes('tense')) return 'tense';
  if (lower.includes('agree')) return 'agreement';
  if (lower.includes('punct')) return 'punctuation';
  if (lower.includes('clar') || lower.includes('style') || lower.includes('word')) {
    return 'clarity';
  }
  return 'grammar';
}

function computeLineStartOffsets(text: string): number[] {
  const offsets = [0];
  for (let i = 0; i < text.length; i++) {
    if (text.charCodeAt(i) === 10) {
      offsets.push(i + 1);
    }
  }
  return offsets;
}

function findAllOccurrences(haystack: string, needle: string): number[] {
  if (!needle) return [];
  const results: number[] = [];
  let idx = haystack.indexOf(needle);
  while (idx !== -1) {
    results.push(idx);
    idx = haystack.indexOf(needle, idx + 1);
  }
  return results;
}

/**
 * Resolves AI-returned issues to exact non-overlapping character ranges and coordinates
 * inside the live thesis text.
 */
export function resolveIssueCoordinates(
  text: string,
  rawIssues: RawAiThesisIssue[],
  pageBreaks?: PageBreak[]
): ThesisIssue[] {
  const lineOffsets = computeLineStartOffsets(text);
  const occupiedRanges: Array<{ start: number; end: number }> = [];
  const resolved: ThesisIssue[] = [];

  for (const raw of rawIssues) {
    const original = (raw.originalText ?? '').trimEnd();
    const suggested = raw.suggestedText ?? '';

    if (!original || original === suggested) continue;

    // Try exact match first, then trimmed match
    let candidates = findAllOccurrences(text, raw.originalText);
    let matchedOriginal = raw.originalText;
    if (candidates.length === 0 && original !== raw.originalText) {
      candidates = findAllOccurrences(text, original);
      matchedOriginal = original;
    }
    if (candidates.length === 0) {
      const trimmedBoth = raw.originalText.trim();
      if (trimmedBoth) {
        candidates = findAllOccurrences(text, trimmedBoth);
        matchedOriginal = trimmedBoth;
      }
    }

    if (candidates.length === 0) continue;

    // Target approximate offset based on approximateLine
    const approxLine = Math.max(
      1,
      Math.min(raw.approximateLine || 1, lineOffsets.length)
    );
    const approxOffset = lineOffsets[approxLine - 1] ?? 0;

    // Filter out overlapping candidates, then pick nearest to approxOffset
    const nonOverlapping = candidates.filter((start) => {
      const end = start + matchedOriginal.length;
      return !occupiedRanges.some(
        (occ) => Math.max(occ.start, start) < Math.min(occ.end, end)
      );
    });

    if (nonOverlapping.length === 0) continue;

    let bestStart = nonOverlapping[0];
    let bestDist = Math.abs(bestStart - approxOffset);
    for (let i = 1; i < nonOverlapping.length; i++) {
      const dist = Math.abs(nonOverlapping[i] - approxOffset);
      if (dist < bestDist) {
        bestDist = dist;
        bestStart = nonOverlapping[i];
      }
    }

    const bestEnd = bestStart + matchedOriginal.length;
    occupiedRanges.push({ start: bestStart, end: bestEnd });

    const coordinates = computeCoordinatesForRange(
      text,
      bestStart,
      bestEnd,
      pageBreaks
    );

    resolved.push({
      id: crypto.randomUUID(),
      type: normalizeIssueType(raw.type),
      originalText: matchedOriginal,
      suggestedText: suggested.trim() ? suggested : raw.suggestedText,
      explanation: (raw.explanation || 'Suggested academic refinement.').trim(),
      tenseNote: raw.tenseNote?.trim() || undefined,
      coordinates,
      status: 'pending',
    });
  }

  // Sort strictly in document order
  resolved.sort((a, b) => a.coordinates.startOffset - b.coordinates.startOffset);
  return resolved;
}
