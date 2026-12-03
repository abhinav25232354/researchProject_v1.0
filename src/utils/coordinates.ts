import type { PageBreak, TextCoordinates, ThesisIssue } from '../types/research.ts';

/**
 * Computes exact 1-indexed line, column, paragraph, and optional PDF page
 * for a given [startOffset, endOffset) UTF-16 range inside `text`.
 */
export function computeCoordinatesForRange(
  text: string,
  startOffset: number,
  endOffset: number,
  pageBreaks?: PageBreak[]
): TextCoordinates {
  const safeStart = Math.max(0, Math.min(startOffset, text.length));
  const safeEnd = Math.max(safeStart, Math.min(endOffset, text.length));

  let line = 1;
  let lastNewlineIdx = -1;
  for (let i = 0; i < safeStart; i++) {
    if (text.charCodeAt(i) === 10) {
      line++;
      lastNewlineIdx = i;
    }
  }
  const startCol = safeStart - lastNewlineIdx;

  let endLine = line;
  let endLastNewlineIdx = lastNewlineIdx;
  for (let i = safeStart; i < safeEnd; i++) {
    if (text.charCodeAt(i) === 10) {
      endLine++;
      endLastNewlineIdx = i;
    }
  }
  const endCol = safeEnd - endLastNewlineIdx;

  // Paragraph index: count non-empty paragraph blocks up to safeStart
  const prefix = text.slice(0, safeStart);
  const rawParagraphs = prefix.split(/\n\s*\n/);
  const paragraph = Math.max(
    1,
    rawParagraphs.filter((p) => p.trim().length > 0).length
  );

  let page: number | undefined;
  if (pageBreaks && pageBreaks.length > 0) {
    const matched = pageBreaks.find(
      (pb) => safeStart >= pb.startOffset && safeStart <= pb.endOffset
    );
    if (matched) {
      page = matched.pageNumber;
    } else if (safeStart >= pageBreaks[pageBreaks.length - 1].endOffset) {
      page = pageBreaks[pageBreaks.length - 1].pageNumber;
    }
  }

  return {
    page,
    paragraph,
    line,
    endLine,
    startCol,
    endCol,
    startOffset: safeStart,
    endOffset: safeEnd,
  };
}

/**
 * Applies an approved fix to `currentText` and shifts coordinates for all
 * remaining pending/other issues cleanly.
 */
export function applyThesisFixAtIssue(
  currentText: string,
  issues: ThesisIssue[],
  targetIssueId: string,
  pageBreaks?: PageBreak[]
): { nextText: string; nextIssues: ThesisIssue[]; nextPageBreaks: PageBreak[] } {
  const target = issues.find((i) => i.id === targetIssueId);
  if (!target || target.status === 'approved') {
    return { nextText: currentText, nextIssues: issues, nextPageBreaks: pageBreaks ?? [] };
  }

  const { startOffset, endOffset } = target.coordinates;
  const currentSlice = currentText.slice(startOffset, endOffset);

  // Verify slice still aligns; if shifted externally, re-locate near startOffset
  let actualStart = startOffset;
  let actualEnd = endOffset;
  if (currentSlice !== target.originalText) {
    const searchFrom = Math.max(0, startOffset - 80);
    const relocated = currentText.indexOf(target.originalText, searchFrom);
    if (relocated === -1) {
      // Fallback exact search
      const globalIdx = currentText.indexOf(target.originalText);
      if (globalIdx === -1) {
        return { nextText: currentText, nextIssues: issues, nextPageBreaks: pageBreaks ?? [] };
      }
      actualStart = globalIdx;
      actualEnd = globalIdx + target.originalText.length;
    } else {
      actualStart = relocated;
      actualEnd = relocated + target.originalText.length;
    }
  }

  const nextText =
    currentText.slice(0, actualStart) +
    target.suggestedText +
    currentText.slice(actualEnd);

  const delta = target.suggestedText.length - (actualEnd - actualStart);

  const nextPageBreaks: PageBreak[] = (pageBreaks ?? []).map((pb) => {
    if (pb.endOffset < actualStart) {
      return pb;
    }
    if (pb.startOffset > actualEnd) {
      return {
        ...pb,
        startOffset: pb.startOffset + delta,
        endOffset: pb.endOffset + delta,
      };
    }
    return {
      ...pb,
      endOffset: pb.endOffset + delta,
    };
  });

  const nextIssues: ThesisIssue[] = issues.map((issue) => {
    if (issue.id === targetIssueId) {
      const updatedEnd = actualStart + target.suggestedText.length;
      return {
        ...issue,
        status: 'approved',
        coordinates: computeCoordinatesForRange(
          nextText,
          actualStart,
          updatedEnd,
          nextPageBreaks
        ),
      };
    }

    if (issue.coordinates.startOffset >= actualEnd) {
      const shiftedStart = issue.coordinates.startOffset + delta;
      const shiftedEnd = issue.coordinates.endOffset + delta;
      return {
        ...issue,
        coordinates: computeCoordinatesForRange(
          nextText,
          shiftedStart,
          shiftedEnd,
          nextPageBreaks
        ),
      };
    }

    return {
      ...issue,
      coordinates: computeCoordinatesForRange(
        nextText,
        issue.coordinates.startOffset,
        issue.coordinates.endOffset,
        nextPageBreaks
      ),
    };
  });

  return { nextText, nextIssues, nextPageBreaks };
}

/**
 * Reverts a previously approved fix back to its original text and recalculates offsets.
 */
export function revertThesisFixAtIssue(
  currentText: string,
  issues: ThesisIssue[],
  targetIssueId: string,
  pageBreaks?: PageBreak[]
): { nextText: string; nextIssues: ThesisIssue[]; nextPageBreaks: PageBreak[] } {
  const target = issues.find((i) => i.id === targetIssueId);
  if (!target) {
    return { nextText: currentText, nextIssues: issues, nextPageBreaks: pageBreaks ?? [] };
  }

  if (target.status === 'skipped') {
    return {
      nextText: currentText,
      nextIssues: issues.map((i) =>
        i.id === targetIssueId ? { ...i, status: 'pending' } : i
      ),
      nextPageBreaks: pageBreaks ?? [],
    };
  }

  if (target.status !== 'approved') {
    return { nextText: currentText, nextIssues: issues, nextPageBreaks: pageBreaks ?? [] };
  }

  const { startOffset, endOffset } = target.coordinates;
  let actualStart = startOffset;
  let actualEnd = endOffset;
  if (currentText.slice(actualStart, actualEnd) !== target.suggestedText) {
    const relocated = currentText.indexOf(
      target.suggestedText,
      Math.max(0, startOffset - 80)
    );
    if (relocated === -1) {
      return { nextText: currentText, nextIssues: issues, nextPageBreaks: pageBreaks ?? [] };
    }
    actualStart = relocated;
    actualEnd = relocated + target.suggestedText.length;
  }

  const nextText =
    currentText.slice(0, actualStart) +
    target.originalText +
    currentText.slice(actualEnd);

  const delta = target.originalText.length - (actualEnd - actualStart);

  const nextPageBreaks: PageBreak[] = (pageBreaks ?? []).map((pb) => {
    if (pb.endOffset < actualStart) return pb;
    if (pb.startOffset > actualEnd) {
      return {
        ...pb,
        startOffset: pb.startOffset + delta,
        endOffset: pb.endOffset + delta,
      };
    }
    return { ...pb, endOffset: pb.endOffset + delta };
  });

  const nextIssues: ThesisIssue[] = issues.map((issue) => {
    if (issue.id === targetIssueId) {
      const restoredEnd = actualStart + target.originalText.length;
      return {
        ...issue,
        status: 'pending',
        coordinates: computeCoordinatesForRange(
          nextText,
          actualStart,
          restoredEnd,
          nextPageBreaks
        ),
      };
    }

    if (issue.coordinates.startOffset >= actualEnd) {
      const shiftedStart = issue.coordinates.startOffset + delta;
      const shiftedEnd = issue.coordinates.endOffset + delta;
      return {
        ...issue,
        coordinates: computeCoordinatesForRange(
          nextText,
          shiftedStart,
          shiftedEnd,
          nextPageBreaks
        ),
      };
    }

    return {
      ...issue,
      coordinates: computeCoordinatesForRange(
        nextText,
        issue.coordinates.startOffset,
        issue.coordinates.endOffset,
        nextPageBreaks
      ),
    };
  });

  return { nextText, nextIssues, nextPageBreaks };
}
