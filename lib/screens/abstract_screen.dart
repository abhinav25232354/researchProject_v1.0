import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';

class AbstractScreen extends StatefulWidget {
  final WorkspaceController controller;

  const AbstractScreen({super.key, required this.controller});

  @override
  State<AbstractScreen> createState() => _AbstractScreenState();
}

class _AbstractScreenState extends State<AbstractScreen> {
  late final TextEditingController _textController;
  String _style = 'structured';
  int _targetWords = 250;

  @override
  void initState() {
    super.initState();
    _textController =
        TextEditingController(text: widget.controller.abstractDraftSourceText);
    widget.controller.addListener(_syncFromController);
  }

  void _syncFromController() {
    final nextText = widget.controller.abstractDraftSourceText;
    if (_textController.text != nextText) {
      _textController.text = nextText;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final wordCount = c.abstractDraftSourceText.trim().isEmpty
        ? 0
        : c.abstractDraftSourceText.trim().split(RegExp(r'\s+')).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;
        final isNarrow = constraints.maxWidth < 600;

        final headerCard = Card(
          child: Padding(
            padding: EdgeInsets.all(isNarrow ? 16 : 20),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 14,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COMPLETED RESEARCH SUMMARIZER',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: EditorialColors.inkMuted,
                              letterSpacing: 1.0,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Make Abstract from Completed Research',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Select an uploaded PDF or paste your completed manuscript to generate a structured or single-paragraph abstract.',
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
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'structured', label: Text('IMRaD')),
                        ButtonSegment(value: 'paragraph', label: Text('Paragraph')),
                      ],
                      selected: {_style},
                      onSelectionChanged: (s) => setState(() => _style = s.first),
                    ),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 150, label: Text('150w')),
                        ButtonSegment(value: 250, label: Text('250w')),
                        ButtonSegment(value: 350, label: Text('350w')),
                      ],
                      selected: {_targetWords},
                      onSelectionChanged: (s) =>
                          setState(() => _targetWords = s.first),
                    ),
                    FilledButton.icon(
                      onPressed: (c.isGeneratingAbstract || wordCount < 20)
                          ? null
                          : () => c.generateAbstract(
                                style: _style,
                                targetWords: _targetWords,
                              ),
                      icon: c.isGeneratingAbstract
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: Text(c.isGeneratingAbstract
                          ? 'Drafting...'
                          : 'Make Abstract'),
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

        final inputCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text(
                      'Full Research Input · $wordCount words',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (c.documents.isNotEmpty)
                          DropdownButton<String>(
                            value: c.documents.any(
                                    (d) => d.id == c.abstractDraftSourceDocId)
                                ? c.abstractDraftSourceDocId
                                : 'custom',
                            onChanged: (val) {
                              if (val == null || val == 'custom') {
                                c.updateAbstractSource(
                                    'custom', _textController.text);
                              } else {
                                final doc =
                                    c.documents.firstWhere((d) => d.id == val);
                                c.updateAbstractSource(doc.id, doc.fullText);
                              }
                              setState(() {});
                            },
                            items: [
                              const DropdownMenuItem(
                                value: 'custom',
                                child: Text('Custom / Pasted Text',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              ...c.documents.map(
                                (d) => DropdownMenuItem(
                                  value: d.id,
                                  child: Text(
                                    d.fileName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        OutlinedButton.icon(
                          onPressed: c.isExtracting ? null : c.pickPdfForAbstract,
                          icon: const Icon(Icons.upload_file_outlined, size: 16),
                          label: const Text('Upload PDF',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _textController,
                  onChanged: (v) {
                    c.updateAbstractSource('custom', v);
                    setState(() {});
                  },
                  maxLines: isDesktop ? 18 : 10,
                  style: EditorialTheme.proseStyle(fontSize: 14),
                  decoration: const InputDecoration(
                    hintText:
                        'Paste your completed research paper here or upload a PDF above...',
                  ),
                ),
              ],
            ),
          ),
        );

        final abs = c.abstractResult;
        final outputCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: abs == null
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: Text(
                        'Load your completed research and tap Make Abstract to draft a summary.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: EditorialColors.inkMuted,
                        ),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Text(
                            '${abs.sourceLabel} · ${abs.wordCount} words',
                            style: EditorialTheme.monoStyle(fontSize: 12),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(
                                  text:
                                      '${abs.suggestedTitle}\n\n${abs.abstractText}\n\nKeywords: ${abs.keywords.join(', ')}'));
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Abstract copied.')),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_outlined, size: 15),
                            label: const Text('Copy',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        abs.suggestedTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Divider(height: 22, color: EditorialColors.hairline),
                      SelectableText(
                        abs.abstractText,
                        style: EditorialTheme.proseStyle(fontSize: 15),
                      ),
                      if (abs.keywords.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Keywords: ${abs.keywords.join(' · ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: EditorialColors.inkMuted,
                          ),
                        ),
                      ],
                      const Divider(height: 26, color: EditorialColors.hairline),
                      const Text(
                        'SECTIONAL BREAKDOWN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: EditorialColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final entry in [
                        ('Background', abs.sections.background),
                        ('Objective', abs.sections.objective),
                        ('Methods', abs.sections.methods),
                        ('Results', abs.sections.results),
                        ('Conclusion', abs.sections.conclusion),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.$1,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: EditorialColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entry.$2,
                                style: const TextStyle(
                                    fontSize: 13, height: 1.45),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        );

        return ListView(
          children: [
            headerCard,
            const SizedBox(height: 16),
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: inputCard),
                  const SizedBox(width: 20),
                  Expanded(child: outputCard),
                ],
              )
            else ...[
              inputCard,
              const SizedBox(height: 16),
              outputCard,
            ],
          ],
        );
      },
    );
  }
}
