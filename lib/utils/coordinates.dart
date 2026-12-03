import 'dart:math' as math;
import '../models/research_models.dart';

class RawAiThesisIssue {
  final String type;
  final String originalText;
  final String suggestedText;
  final String explanation;
  final String? tenseNote;
  final int approximateLine;

  const RawAiThesisIssue({
    required this.type,
    required this.originalText,
    required this.suggestedText,
    required this.explanation,
    this.tenseNote,
    required this.approximateLine,
  });

  factory RawAiThesisIssue.fromJson(Map<String, dynamic> json) =>
      RawAiThesisIssue(
        type: (json['type'] as String?) ?? 'grammar',
        originalText: (json['originalText'] as String?) ?? '',
        suggestedText: (json['suggestedText'] as String?) ?? '',
        explanation: (json['explanation'] as String?) ?? '',
        tenseNote: json['tenseNote'] as String?,
        approximateLine: (json['approximateLine'] as num?)?.toInt() ?? 1,
      );
}

String _normalizeIssueType(String rawType) {
  final lower = rawType.toLowerCase();
  if (lower.contains('tense')) return 'tense';
  if (lower.contains('agree')) return 'agreement';
  if (lower.contains('punct')) return 'punctuation';
  if (lower.contains('clar') ||
      lower.contains('style') ||
      lower.contains('word')) {
    return 'clarity';
  }
  return 'grammar';
}

List<int> _computeLineStartOffsets(String text) {
  final offsets = <int>[0];
  for (int i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) == 10) {
      offsets.add(i + 1);
    }
  }
  return offsets;
}

List<int> _findAllOccurrences(String haystack, String needle) {
  if (needle.isEmpty) return const [];
  final results = <int>[];
  var idx = haystack.indexOf(needle);
  while (idx != -1) {
    results.add(idx);
    idx = haystack.indexOf(needle, idx + 1);
  }
  return results;
}

List<ThesisIssue> resolveIssueCoordinates(
  String text,
  List<RawAiThesisIssue> rawIssues, {
  List<PageBreak> pageBreaks = const [],
}) {
  final lineOffsets = _computeLineStartOffsets(text);
  final occupiedRanges = <({int start, int end})>[];
  final resolved = <ThesisIssue>[];
  var seq = 0;

  for (final raw in rawIssues) {
    final originalTrimmedEnd = raw.originalText.trimRight();
    final suggested = raw.suggestedText;

    if (originalTrimmedEnd.isEmpty || originalTrimmedEnd == suggested) continue;

    var candidates = _findAllOccurrences(text, raw.originalText);
    var matchedOriginal = raw.originalText;
    if (candidates.isEmpty && originalTrimmedEnd != raw.originalText) {
      candidates = _findAllOccurrences(text, originalTrimmedEnd);
      matchedOriginal = originalTrimmedEnd;
    }
    if (candidates.isEmpty) {
      final trimmedBoth = raw.originalText.trim();
      if (trimmedBoth.isNotEmpty) {
        candidates = _findAllOccurrences(text, trimmedBoth);
        matchedOriginal = trimmedBoth;
      }
    }

    if (candidates.isEmpty) continue;

    final approxLine = math.max(
      1,
      math.min(raw.approximateLine, lineOffsets.length),
    );
    final approxOffset = lineOffsets[approxLine - 1];

    final nonOverlapping = candidates.where((start) {
      final end = start + matchedOriginal.length;
      return !occupiedRanges.any(
        (occ) => math.max(occ.start, start) < math.min(occ.end, end),
      );
    }).toList();

    if (nonOverlapping.isEmpty) continue;

    var bestStart = nonOverlapping.first;
    var bestDist = (bestStart - approxOffset).abs();
    for (int i = 1; i < nonOverlapping.length; i++) {
      final dist = (nonOverlapping[i] - approxOffset).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestStart = nonOverlapping[i];
      }
    }

    final bestEnd = bestStart + matchedOriginal.length;
    occupiedRanges.add((start: bestStart, end: bestEnd));

    final coordinates = computeCoordinatesForRange(
      text,
      bestStart,
      bestEnd,
      pageBreaks: pageBreaks,
    );

    seq++;
    resolved.add(
      ThesisIssue(
        id: 'issue_${DateTime.now().microsecondsSinceEpoch}_$seq',
        type: _normalizeIssueType(raw.type),
        originalText: matchedOriginal,
        suggestedText: suggested.trim().isNotEmpty ? suggested : raw.suggestedText,
        explanation: raw.explanation.trim().isNotEmpty
            ? raw.explanation.trim()
            : 'Suggested academic refinement.',
        tenseNote:
            (raw.tenseNote?.trim().isNotEmpty ?? false) ? raw.tenseNote!.trim() : null,
        coordinates: coordinates,
        status: 'pending',
      ),
    );
  }

  resolved.sort(
    (a, b) => a.coordinates.startOffset.compareTo(b.coordinates.startOffset),
  );
  return resolved;
}

TextCoordinates computeCoordinatesForRange(
  String text,
  int startOffset,
  int endOffset, {
  List<PageBreak>? pageBreaks,
}) {
  final safeStart = math.max(0, math.min(startOffset, text.length));
  final safeEnd = math.max(safeStart, math.min(endOffset, text.length));

  int line = 1;
  int lastNewlineIdx = -1;
  for (int i = 0; i < safeStart; i++) {
    if (text.codeUnitAt(i) == 10) {
      line++;
      lastNewlineIdx = i;
    }
  }
  final startCol = safeStart - lastNewlineIdx;

  int endLine = line;
  int endLastNewlineIdx = lastNewlineIdx;
  for (int i = safeStart; i < safeEnd; i++) {
    if (text.codeUnitAt(i) == 10) {
      endLine++;
      endLastNewlineIdx = i;
    }
  }
  final endCol = safeEnd - endLastNewlineIdx;

  final prefix = text.substring(0, safeStart);
  final rawParagraphs = prefix.split(RegExp(r'\n\s*\n'));
  final paragraph =
      math.max(1, rawParagraphs.where((p) => p.trim().isNotEmpty).length);

  int? page;
  if (pageBreaks != null && pageBreaks.isNotEmpty) {
    for (final pb in pageBreaks) {
      if (safeStart >= pb.startOffset && safeStart <= pb.endOffset) {
        page = pb.pageNumber;
        break;
      }
    }
    if (page == null && safeStart >= pageBreaks.last.endOffset) {
      page = pageBreaks.last.pageNumber;
    }
  }

  return TextCoordinates(
    page: page,
    paragraph: paragraph,
    line: line,
    endLine: endLine,
    startCol: startCol,
    endCol: endCol,
    startOffset: safeStart,
    endOffset: safeEnd,
  );
}

class ThesisEditResult {
  final String nextText;
  final List<ThesisIssue> nextIssues;
  final List<PageBreak> nextPageBreaks;

  const ThesisEditResult({
    required this.nextText,
    required this.nextIssues,
    required this.nextPageBreaks,
  });
}

ThesisEditResult applyThesisFixAtIssue(
  String currentText,
  List<ThesisIssue> issues,
  String targetIssueId, {
  List<PageBreak> pageBreaks = const [],
}) {
  final targetIndex = issues.indexWhere((i) => i.id == targetIssueId);
  if (targetIndex == -1 || issues[targetIndex].status == 'approved') {
    return ThesisEditResult(
      nextText: currentText,
      nextIssues: issues,
      nextPageBreaks: pageBreaks,
    );
  }

  final target = issues[targetIndex];
  int actualStart = target.coordinates.startOffset;
  int actualEnd = target.coordinates.endOffset;

  final safeSlice = (actualStart >= 0 &&
          actualEnd <= currentText.length &&
          actualStart <= actualEnd)
      ? currentText.substring(actualStart, actualEnd)
      : '';

  if (safeSlice != target.originalText) {
    final searchFrom = math.max(0, actualStart - 80);
    int relocated = currentText.indexOf(target.originalText, searchFrom);
    if (relocated == -1) {
      relocated = currentText.indexOf(target.originalText);
    }
    if (relocated == -1) {
      return ThesisEditResult(
        nextText: currentText,
        nextIssues: issues,
        nextPageBreaks: pageBreaks,
      );
    }
    actualStart = relocated;
    actualEnd = relocated + target.originalText.length;
  }

  final nextText = currentText.substring(0, actualStart) +
      target.suggestedText +
      currentText.substring(actualEnd);

  final delta = target.suggestedText.length - (actualEnd - actualStart);

  final nextPageBreaks = pageBreaks.map((pb) {
    if (pb.endOffset < actualStart) return pb;
    if (pb.startOffset > actualEnd) {
      return pb.copyWith(
        startOffset: pb.startOffset + delta,
        endOffset: pb.endOffset + delta,
      );
    }
    return pb.copyWith(endOffset: pb.endOffset + delta);
  }).toList();

  final nextIssues = issues.map((issue) {
    if (issue.id == targetIssueId) {
      final updatedEnd = actualStart + target.suggestedText.length;
      return issue.copyWith(
        status: 'approved',
        coordinates: computeCoordinatesForRange(
          nextText,
          actualStart,
          updatedEnd,
          pageBreaks: nextPageBreaks,
        ),
      );
    }

    if (issue.coordinates.startOffset >= actualEnd) {
      final shiftedStart = issue.coordinates.startOffset + delta;
      final shiftedEnd = issue.coordinates.endOffset + delta;
      return issue.copyWith(
        coordinates: computeCoordinatesForRange(
          nextText,
          shiftedStart,
          shiftedEnd,
          pageBreaks: nextPageBreaks,
        ),
      );
    }

    return issue.copyWith(
      coordinates: computeCoordinatesForRange(
        nextText,
        issue.coordinates.startOffset,
        issue.coordinates.endOffset,
        pageBreaks: nextPageBreaks,
      ),
    );
  }).toList();

  return ThesisEditResult(
    nextText: nextText,
    nextIssues: nextIssues,
    nextPageBreaks: nextPageBreaks,
  );
}

ThesisEditResult revertThesisFixAtIssue(
  String currentText,
  List<ThesisIssue> issues,
  String targetIssueId, {
  List<PageBreak> pageBreaks = const [],
}) {
  final targetIndex = issues.indexWhere((i) => i.id == targetIssueId);
  if (targetIndex == -1) {
    return ThesisEditResult(
      nextText: currentText,
      nextIssues: issues,
      nextPageBreaks: pageBreaks,
    );
  }

  final target = issues[targetIndex];
  if (target.status == 'skipped') {
    return ThesisEditResult(
      nextText: currentText,
      nextIssues: issues
          .map((i) => i.id == targetIssueId ? i.copyWith(status: 'pending') : i)
          .toList(),
      nextPageBreaks: pageBreaks,
    );
  }

  if (target.status != 'approved') {
    return ThesisEditResult(
      nextText: currentText,
      nextIssues: issues,
      nextPageBreaks: pageBreaks,
    );
  }

  int actualStart = target.coordinates.startOffset;
  int actualEnd = target.coordinates.endOffset;
  final safeSlice = (actualStart >= 0 &&
          actualEnd <= currentText.length &&
          actualStart <= actualEnd)
      ? currentText.substring(actualStart, actualEnd)
      : '';

  if (safeSlice != target.suggestedText) {
    final relocated = currentText.indexOf(
      target.suggestedText,
      math.max(0, actualStart - 80),
    );
    if (relocated == -1) {
      return ThesisEditResult(
        nextText: currentText,
        nextIssues: issues,
        nextPageBreaks: pageBreaks,
      );
    }
    actualStart = relocated;
    actualEnd = relocated + target.suggestedText.length;
  }

  final nextText = currentText.substring(0, actualStart) +
      target.originalText +
      currentText.substring(actualEnd);

  final delta = target.originalText.length - (actualEnd - actualStart);

  final nextPageBreaks = pageBreaks.map((pb) {
    if (pb.endOffset < actualStart) return pb;
    if (pb.startOffset > actualEnd) {
      return pb.copyWith(
        startOffset: pb.startOffset + delta,
        endOffset: pb.endOffset + delta,
      );
    }
    return pb.copyWith(endOffset: pb.endOffset + delta);
  }).toList();

  final nextIssues = issues.map((issue) {
    if (issue.id == targetIssueId) {
      final restoredEnd = actualStart + target.originalText.length;
      return issue.copyWith(
        status: 'pending',
        coordinates: computeCoordinatesForRange(
          nextText,
          actualStart,
          restoredEnd,
          pageBreaks: nextPageBreaks,
        ),
      );
    }

    if (issue.coordinates.startOffset >= actualEnd) {
      final shiftedStart = issue.coordinates.startOffset + delta;
      final shiftedEnd = issue.coordinates.endOffset + delta;
      return issue.copyWith(
        coordinates: computeCoordinatesForRange(
          nextText,
          shiftedStart,
          shiftedEnd,
          pageBreaks: nextPageBreaks,
        ),
      );
    }

    return issue.copyWith(
      coordinates: computeCoordinatesForRange(
        nextText,
        issue.coordinates.startOffset,
        issue.coordinates.endOffset,
        pageBreaks: nextPageBreaks,
      ),
    );
  }).toList();

  return ThesisEditResult(
    nextText: nextText,
    nextIssues: nextIssues,
    nextPageBreaks: nextPageBreaks,
  );
}
