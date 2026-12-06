import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/research_models.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';

class ThesisRefinerScreen extends StatefulWidget {
  final WorkspaceController controller;

  const ThesisRefinerScreen({super.key, required this.controller});

  @override
  State<ThesisRefinerScreen> createState() => _ThesisRefinerScreenState();
}

class _ThesisRefinerScreenState extends State<ThesisRefinerScreen> {
  late final TextEditingController _textController;
  String _editorMode = 'edit'; // 'edit' | 'review'
  int _mobilePaneIndex = 0; // 0 = Manuscript, 1 = Approval Queue
  String _filter = 'pending';
  String? _activeIssueId;
  String? _lastAuditedAt;
  final Map<String, TapGestureRecognizer> _issueRecognizers = {};

  TapGestureRecognizer _recognizerForIssue(String issueId) {
    return _issueRecognizers.putIfAbsent(
      issueId,
      () => TapGestureRecognizer(debugOwner: this)
        ..onTap = () {
          if (!mounted) return;
          setState(() {
            _activeIssueId = issueId;
            _mobilePaneIndex = 1;
          });
        },
    );
  }

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
        text: widget.controller.thesisSession.currentText);
    _lastAuditedAt = widget.controller.thesisSession.auditedAt;
    if (widget.controller.thesisSession.issues.isNotEmpty) {
      _editorMode = 'review';
      _mobilePaneIndex = 1;
      _activeIssueId = widget.controller.thesisSession.issues.first.id;
    }
    widget.controller.addListener(_syncFromController);
  }

  void _syncFromController() {
    final session = widget.controller.thesisSession;
    if (_textController.text != session.currentText) {
      _textController.text = session.currentText;
    }
    if (session.auditedAt != _lastAuditedAt) {
      _lastAuditedAt = session.auditedAt;
      if (session.issues.isNotEmpty && mounted) {
        setState(() {
          _editorMode = 'review';
          _mobilePaneIndex = 1;
          final firstPending =
              session.issues.where((i) => i.status == 'pending').firstOrNull;
          _activeIssueId = firstPending?.id ?? session.issues.first.id;
        });
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    for (final recognizer in _issueRecognizers.values) {
      recognizer.dispose();
    }
    _textController.dispose();
    super.dispose();
  }

  void _advanceAfterDecision(String decidedId) {
    final issues = widget.controller.thesisSession.issues;
    final remaining =
        issues.where((i) => i.status == 'pending' && i.id != decidedId).toList();
    if (remaining.isNotEmpty) {
      final idx = issues.indexWhere((i) => i.id == decidedId);
      final nextAfter = remaining
              .where((i) => issues.indexWhere((s) => s.id == i.id) > idx)
              .firstOrNull ??
          remaining.first;
      setState(() => _activeIssueId = nextAfter.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final session = c.thesisSession;
    final issues = session.issues;

    final pendingCount = issues.where((i) => i.status == 'pending').length;
    final approvedCount = issues.where((i) => i.status == 'approved').length;
    final skippedCount = issues.where((i) => i.status == 'skipped').length;
    final tenseCount = issues.where((i) => i.type == 'tense').length;

    final filteredIssues = issues.where((i) {
      if (_filter == 'all') return true;
      if (_filter == 'tense') return i.type == 'tense';
      return i.status == _filter;
    }).toList();

    final activeIssue = filteredIssues.isEmpty
        ? issues.where((i) => i.id == _activeIssueId).firstOrNull
        : filteredIssues.firstWhere(
            (i) => i.id == _activeIssueId,
            orElse: () => filteredIssues.first,
          );

    final wordCount = session.currentText.trim().isEmpty
        ? 0
        : session.currentText.trim().split(RegExp(r'\s+')).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;
        final isNarrow = constraints.maxWidth < 600;
        final compactHeight = constraints.maxHeight < 560;

        if (!isDesktop) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, c, wordCount, isNarrow),
                const SizedBox(height: 12),
                if (issues.isNotEmpty) SegmentedButton<int>(
                  segments: [
                    const ButtonSegment(value: 0, label: Text('Manuscript')),
                    ButtonSegment(value: 1, label: Text('Queue ($pendingCount)')),
                  ],
                  selected: {_mobilePaneIndex},
                  onSelectionChanged: (s) => setState(() => _mobilePaneIndex = s.first),
                ),
                const SizedBox(height: 12),
                if (issues.isEmpty || _mobilePaneIndex == 0)
                  _buildManuscriptCard(context, c, session, activeIssue, mobile: true)
                else
                  _buildQueuePanel(context, c, session, filteredIssues, activeIssue,
                      pendingCount, approvedCount, skippedCount, tenseCount, mobile: true),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compactHeight)
              SizedBox(
                height: constraints.maxHeight * 0.42,
                child: SingleChildScrollView(
                  child: _buildHeader(context, c, wordCount, isNarrow),
                ),
              )
            else
              _buildHeader(context, c, wordCount, isNarrow),
            const SizedBox(height: 12),
            if (!isDesktop && issues.isNotEmpty) ...[
              SegmentedButton<int>(
                segments: [
                  const ButtonSegment(value: 0, label: Text('Manuscript')),
                  ButtonSegment(
                    value: 1,
                    label: Text(isNarrow
                        ? 'Queue ($pendingCount)'
                        : 'Queue ($pendingCount pending)'),
                  ),
                ],
                selected: {_mobilePaneIndex},
                onSelectionChanged: (s) =>
                    setState(() => _mobilePaneIndex = s.first),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 7,
                          child: _buildManuscriptCard(
                              context, c, session, activeIssue),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 5,
                          child: _buildQueuePanel(
                            context,
                            c,
                            session,
                            filteredIssues,
                            activeIssue,
                            pendingCount,
                            approvedCount,
                            skippedCount,
                            tenseCount,
                          ),
                        ),
                      ],
                    )
                  : (issues.isEmpty || _mobilePaneIndex == 0)
                      ? _buildManuscriptCard(context, c, session, activeIssue)
                      : _buildQueuePanel(
                          context,
                          c,
                          session,
                          filteredIssues,
                          activeIssue,
                          pendingCount,
                          approvedCount,
                          skippedCount,
                          tenseCount,
                        ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WorkspaceController c,
    int wordCount,
    bool isNarrow,
  ) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(isNarrow ? 16 : 20),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'COORDINATE-EXACT COPYEDITING',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: EditorialColors.inkMuted,
                          letterSpacing: 1.0,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Refine Thesis',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Checks grammar, tense shifts, agreement, and punctuation with exact coordinates—approve or skip each fix.',
                    style: TextStyle(
                      fontSize: 13,
                      color: EditorialColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (c.documents.isNotEmpty)
                  DropdownButton<String>(
                    hint: const Text('Load PDF...',
                        style: TextStyle(fontSize: 12)),
                    onChanged: (id) {
                      if (id == null) return;
                      final doc = c.documents.firstWhere((d) => d.id == id);
                      c.sendDocToThesis(doc);
                      setState(() {
                        _editorMode = 'edit';
                        _mobilePaneIndex = 0;
                      });
                    },
                    items: c.documents
                        .map(
                          (d) => DropdownMenuItem(
                            value: d.id,
                            child: Text(
                              d.fileName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                OutlinedButton.icon(
                  onPressed: c.isExtracting ? null : c.pickPdfForThesis,
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: const Text('Upload Thesis PDF',
                      style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                ),
                FilledButton.icon(
                  onPressed: (c.isAuditingThesis || wordCount < 5)
                      ? null
                      : c.runThesisAudit,
                  icon: c.isAuditingThesis
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.spellcheck, size: 18),
                  label: Text(
                      c.isAuditingThesis ? 'Auditing...' : 'Refine Thesis'),
                  style: FilledButton.styleFrom(
                    backgroundColor: EditorialColors.lapis,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManuscriptCard(
    BuildContext context,
    WorkspaceController c,
    ThesisReviewSession session,
    ThesisIssue? activeIssue,
    {bool mobile = false}
  ) {
    final lines = session.currentText.split('\n');
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: EditorialColors.limestone,
              border: Border(
                bottom: BorderSide(color: EditorialColors.hairline),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Text(
                  '${session.sourceLabel} · ${lines.length} lines',
                  style: EditorialTheme.monoStyle(fontSize: 12),
                ),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<String>(
                      segments: [
                        const ButtonSegment(value: 'edit', label: Text('Edit')),
                        ButtonSegment(
                          value: 'review',
                          enabled: session.issues.isNotEmpty,
                          label: const Text('Coordinates'),
                        ),
                      ],
                      selected: {_editorMode},
                      onSelectionChanged: (s) =>
                          setState(() => _editorMode = s.first),
                    ),
                    IconButton(
                      tooltip: 'Copy clean thesis text',
                      onPressed: session.currentText.trim().isEmpty
                          ? null
                          : () async {
                              await Clipboard.setData(
                                  ClipboardData(text: session.currentText));
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Thesis text copied.')),
                                );
                              }
                            },
                      icon: const Icon(Icons.copy_outlined, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (mobile)
            _editorMode == 'edit'
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: TextField(controller: _textController, onChanged: (value) { c.updateThesisText(value); setState(() {}); }, minLines: 8, maxLines: null, style: EditorialTheme.proseStyle(fontSize: 15), decoration: const InputDecoration(hintText: 'Write or paste your thesis draft here...')),
                  )
                : _buildLineNumberedView(session, activeIssue, mobile: true)
          else
          Expanded(
            child: _editorMode == 'edit'
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: TextField(
                      controller: _textController,
                      onChanged: (value) {
                        c.updateThesisText(value);
                        setState(() {});
                      },
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: EditorialTheme.proseStyle(fontSize: 15),
                      decoration: const InputDecoration(
                        hintText:
                            'Paste your thesis draft here or upload a PDF above, then tap Refine Thesis...',
                      ),
                    ),
                  )
                : _buildLineNumberedView(session, activeIssue),
          ),
        ],
      ),
    );
  }

  Widget _buildLineNumberedView(
    ThesisReviewSession session,
    ThesisIssue? activeIssue,
    {bool mobile = false}
  ) {
    final text = session.currentText;
    final rawLines = text.split('\n');
    final visibleIssues = session.issues
        .where((i) => i.status == 'pending' || i.status == 'approved')
        .toList();

    final lineOffsets = <int>[];
    var cursor = 0;
    for (final lineStr in rawLines) {
      lineOffsets.add(cursor);
      cursor += lineStr.length + 1;
    }

    return ListView.separated(
      shrinkWrap: mobile,
      physics: mobile ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: rawLines.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, color: EditorialColors.limestone),
      itemBuilder: (context, idx) {
        final lineStart = lineOffsets[idx];
        final lineStr = rawLines[idx];
        final lineEnd = lineStart + lineStr.length;

        final intersecting = visibleIssues
            .where((issue) =>
                issue.coordinates.endOffset > lineStart &&
                issue.coordinates.startOffset < lineEnd)
            .toList()
          ..sort((a, b) =>
              a.coordinates.startOffset.compareTo(b.coordinates.startOffset));

        final spans = <InlineSpan>[];
        var pos = lineStart;
        for (final issue in intersecting) {
          final segStart = math.max(lineStart, issue.coordinates.startOffset);
          final segEnd = math.min(lineEnd, issue.coordinates.endOffset);
          if (segStart > pos) {
            spans.add(TextSpan(text: text.substring(pos, segStart)));
          }
          if (segEnd > segStart) {
            final isSelected = activeIssue?.id == issue.id;
            final isApproved = issue.status == 'approved';
            spans.add(
              TextSpan(
                text: text.substring(segStart, segEnd),
                recognizer: _recognizerForIssue(issue.id),
                style: TextStyle(
                  backgroundColor: isApproved
                      ? EditorialColors.forest.withValues(alpha: 0.14)
                      : isSelected
                          ? EditorialColors.terracotta.withValues(alpha: 0.24)
                          : EditorialColors.terracotta.withValues(alpha: 0.10),
                  color: isApproved
                      ? EditorialColors.forest
                      : EditorialColors.ink,
                  decoration: TextDecoration.underline,
                  decorationColor: isApproved
                      ? EditorialColors.forest
                      : EditorialColors.terracotta,
                  decorationThickness: isSelected ? 2.0 : 1.0,
                ),
              ),
            );
          }
          pos = math.max(pos, segEnd);
        }
        if (pos < lineEnd) {
          spans.add(TextSpan(text: text.substring(pos, lineEnd)));
        }
        if (spans.isEmpty) {
          spans.add(TextSpan(text: lineStr.isEmpty ? ' ' : lineStr));
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              alignment: Alignment.topRight,
              color: EditorialColors.paper,
              child: Text(
                '${idx + 1}',
                style: EditorialTheme.monoStyle(fontSize: 11),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
                child: RichText(
                  text: TextSpan(
                    style: EditorialTheme.proseStyle(fontSize: 15),
                    children: spans,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildQueuePanel(
    BuildContext context,
    WorkspaceController c,
    ThesisReviewSession session,
    List<ThesisIssue> filteredIssues,
    ThesisIssue? activeIssue,
    int pendingCount,
    int approvedCount,
    int skippedCount,
    int tenseCount,
    {bool mobile = false}
  ) {
    if (session.issues.isEmpty) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              session.auditedAt != null
                  ? 'No grammatical or tense issues detected.'
                  : 'Enter or upload your thesis and tap Refine Thesis to inspect coordinate-exact suggestions.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: EditorialColors.inkMuted),
            ),
          ),
        ),
      );
    }

    final activeIdx = activeIssue == null
        ? -1
        : filteredIssues.indexWhere((i) => i.id == activeIssue.id);

    final queueChildren = <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$pendingCount pending · $approvedCount approved · $skippedCount skipped',
                  style: EditorialTheme.monoStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                          value: 'pending', label: Text('Pending ($pendingCount)')),
                      ButtonSegment(
                          value: 'tense', label: Text('Tense ($tenseCount)')),
                      ButtonSegment(
                          value: 'approved',
                          label: Text('Approved ($approvedCount)')),
                      ButtonSegment(
                          value: 'skipped', label: Text('Skipped ($skippedCount)')),
                      ButtonSegment(
                          value: 'all',
                          label: Text('All (${session.issues.length})')),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (s) {
                      setState(() {
                        _filter = s.first;
                        final list = session.issues.where((i) {
                          if (_filter == 'all') return true;
                          if (_filter == 'tense') return i.type == 'tense';
                          return i.status == _filter;
                        }).toList();
                        if (list.isNotEmpty) _activeIssueId = list.first.id;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (activeIssue != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${activeIssue.typeLabel} · ${activeIssue.status == 'approved' ? 'Approved' : activeIssue.status == 'skipped' ? 'Skipped' : 'Pending Review'}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: activeIssue.status == 'approved'
                                ? EditorialColors.forest
                                : EditorialColors.terracotta,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: activeIdx > 0
                            ? () => setState(() => _activeIssueId =
                                filteredIssues[activeIdx - 1].id)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        '${activeIdx >= 0 ? activeIdx + 1 : 1}/${math.max(1, filteredIssues.length)}',
                        style: EditorialTheme.monoStyle(fontSize: 12),
                      ),
                      IconButton(
                        onPressed: (activeIdx >= 0 &&
                                activeIdx < filteredIssues.length - 1)
                            ? () => setState(() => _activeIssueId =
                                filteredIssues[activeIdx + 1].id)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: EditorialColors.paper,
                      border: Border.all(color: EditorialColors.hairline),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      [
                        if (activeIssue.coordinates.page != null)
                          'Page ${activeIssue.coordinates.page}',
                        'Para ${activeIssue.coordinates.paragraph}',
                        activeIssue.coordinates.line ==
                                activeIssue.coordinates.endLine
                            ? 'Line ${activeIssue.coordinates.line}'
                            : 'Lines ${activeIssue.coordinates.line}–${activeIssue.coordinates.endLine}',
                        'Col ${activeIssue.coordinates.startCol}–${activeIssue.coordinates.endCol}',
                        'Chars ${activeIssue.coordinates.startOffset}–${activeIssue.coordinates.endOffset}',
                      ].join(' · '),
                      style: EditorialTheme.monoStyle(
                        fontSize: 12,
                        color: EditorialColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: EditorialColors.terracotta.withValues(alpha: 0.06),
                      border: Border.all(
                        color: EditorialColors.terracotta.withValues(alpha: 0.25),
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ORIGINAL TEXT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.terracotta,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          activeIssue.originalText,
                          style: EditorialTheme.proseStyle(
                            fontSize: 14,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: EditorialColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: EditorialColors.forest.withValues(alpha: 0.06),
                      border: Border.all(
                        color: EditorialColors.forest.withValues(alpha: 0.25),
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PROPOSED REPLACEMENT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.forest,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          activeIssue.suggestedText,
                          style: EditorialTheme.proseStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    activeIssue.explanation,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                  if (activeIssue.tenseNote != null &&
                      activeIssue.tenseNote!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: EditorialColors.limestone,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Tense Guidance: ${activeIssue.tenseNote}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: EditorialColors.terracotta,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (activeIssue.status == 'pending')
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              c.approveIssue(activeIssue.id);
                              _advanceAfterDecision(activeIssue.id);
                            },
                            icon: const Icon(Icons.check, size: 17),
                            label: const Text('Approve Fix'),
                            style: FilledButton.styleFrom(
                              backgroundColor: EditorialColors.forest,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 44),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              c.skipIssue(activeIssue.id);
                              _advanceAfterDecision(activeIssue.id);
                            },
                            icon: const Icon(Icons.skip_next, size: 17),
                            label: const Text('Skip'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              foregroundColor: EditorialColors.ink,
                              side: const BorderSide(
                                  color: EditorialColors.hairline),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => c.undoIssueDecision(activeIssue.id),
                      icon: const Icon(Icons.undo, size: 16),
                      label: Text(activeIssue.status == 'approved'
                          ? 'Revert Fix & Re-Open'
                          : 'Restore to Pending Queue'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  color: EditorialColors.limestone,
                  border: Border(
                    bottom: BorderSide(color: EditorialColors.hairline),
                  ),
                ),
                child: const Text(
                  'Coordinate Index',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              ...filteredIssues.map((issue) {
                final isSelected = activeIssue?.id == issue.id;
                return InkWell(
                  onTap: () => setState(() => _activeIssueId = issue.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? EditorialColors.limestone
                          : Colors.transparent,
                      border: const Border(
                        bottom: BorderSide(color: EditorialColors.hairline),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ln ${issue.coordinates.line}:${issue.coordinates.startCol} · ${issue.typeLabel}',
                                style: EditorialTheme.monoStyle(fontSize: 11),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '“${issue.originalText}” → “${issue.suggestedText}”',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          issue.status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: issue.status == 'approved'
                                ? EditorialColors.forest
                                : issue.status == 'skipped'
                                    ? EditorialColors.inkMuted
                                    : EditorialColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ];
    return mobile ? Column(children: queueChildren) : ListView(children: queueChildren);
  }
}
