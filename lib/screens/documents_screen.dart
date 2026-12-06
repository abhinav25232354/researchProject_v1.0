import 'package:flutter/material.dart';
import '../models/research_models.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';

class DocumentsScreen extends StatefulWidget {
  final WorkspaceController controller;

  const DocumentsScreen({super.key, required this.controller});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  String? _selectedDocId;
  int? _selectedPage;
  String _searchQuery = '';
  int _mobilePaneIndex = 0; // 0 = Documents, 1 = Text Reader

  ResearchDocument? get _activeDoc {
    final docs = widget.controller.documents;
    if (docs.isEmpty) return null;
    if (_selectedDocId != null) {
      for (final d in docs) {
        if (d.id == _selectedDocId) return d;
      }
    }
    return docs.first;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final docs = c.documents;
    final totalPages = docs.fold<int>(0, (sum, d) => sum + d.pageCount);
    final totalWords = docs.fold<int>(0, (sum, d) => sum + d.wordCount);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;
        final isNarrow = constraints.maxWidth < 600;
        final pageHeader = _buildTopCards(context, c, docs.length, totalPages,
            totalWords, isDesktop, isNarrow);

        if (!isDesktop) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pageHeader,
                const SizedBox(height: 12),
                if (docs.isEmpty)
                  _buildEmptyState(context)
                else ...[
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text('Files (${docs.length})')),
                      const ButtonSegment(value: 1, label: Text('Extracted Text')),
                    ],
                    selected: {_mobilePaneIndex},
                    onSelectionChanged: (sel) => setState(() => _mobilePaneIndex = sel.first),
                  ),
                  const SizedBox(height: 12),
                  _mobilePaneIndex == 0
                      ? _buildDocumentList(c, docs, false, mobile: true)
                      : _buildTextReader(_activeDoc, mobile: true),
                ],
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pageHeader,
            const SizedBox(height: 16),
            if (docs.isEmpty)
              Expanded(child: _buildEmptyState(context))
            else ...[
              if (!isDesktop) ...[
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      label: Text(isNarrow
                          ? 'Files (${docs.length})'
                          : 'Documents (${docs.length})'),
                    ),
                    const ButtonSegment(
                      value: 1,
                      label: Text('Extracted Text'),
                    ),
                  ],
                  selected: {_mobilePaneIndex},
                  onSelectionChanged: (sel) =>
                      setState(() => _mobilePaneIndex = sel.first),
                ),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 340,
                            child: _buildDocumentList(c, docs, isDesktop),
                          ),
                          const SizedBox(width: 20),
                          Expanded(child: _buildTextReader(_activeDoc)),
                        ],
                      )
                    : _mobilePaneIndex == 0
                        ? _buildDocumentList(c, docs, isDesktop)
                        : _buildTextReader(_activeDoc),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildTopCards(
    BuildContext context,
    WorkspaceController c,
    int docCount,
    int totalPages,
    int totalWords,
    bool isDesktop,
    bool isNarrow,
  ) {
    final uploadCard = Card(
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
                    'MULTI-DOCUMENT INGESTION',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: EditorialColors.inkMuted,
                          letterSpacing: 1.0,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upload Research PDFs',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Extract page-indexed text from one or more PDFs for categorization, citations, abstract drafting, and thesis refinement.',
                    style: TextStyle(
                      fontSize: 13,
                      color: EditorialColors.inkMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: c.isExtracting
                  ? null
                  : () => c.pickAndExtractPdfs(allowMultiple: true),
              icon: c.isExtracting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(
                  c.isExtracting ? 'Extracting...' : 'Select PDF Files'),
              style: FilledButton.styleFrom(
                backgroundColor: EditorialColors.lapis,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final corpusCard = Card(
      color: EditorialColors.limestone.withValues(alpha: 0.7),
      child: Padding(
        padding: EdgeInsets.all(isNarrow ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CORPUS OVERVIEW',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: EditorialColors.inkMuted,
                        letterSpacing: 1.0,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$docCount PDFs · $totalPages pages · $totalWords words',
                  style: EditorialTheme.monoStyle(
                    fontSize: 13,
                    color: EditorialColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: (docCount == 0 || c.isCategorizing || c.isExtracting)
                  ? null
                  : c.categorizeAll,
              icon: c.isCategorizing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined, size: 18),
              label: Text(
                c.isCategorizing
                    ? 'Categorizing...'
                    : 'Categorize & Find Sources',
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: Colors.white,
                foregroundColor: EditorialColors.lapis,
                side: const BorderSide(color: EditorialColors.lapis),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 8, child: uploadCard),
          const SizedBox(width: 20),
          Expanded(flex: 4, child: corpusCard),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        uploadCard,
        const SizedBox(height: 12),
        corpusCard,
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return SingleChildScrollView(
      child: Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.menu_book_outlined,
                    size: 36, color: EditorialColors.inkMuted),
                const SizedBox(height: 12),
                Text(
                  'No Research PDFs Loaded Yet',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Select one or more PDF files above to extract text, organize findings into categories, draft an abstract, or refine a thesis.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: EditorialColors.inkMuted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentList(
    WorkspaceController c,
    List<ResearchDocument> docs,
    bool isDesktop,
    {bool mobile = false}
  ) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: EditorialColors.limestone,
              border: Border(
                bottom: BorderSide(color: EditorialColors.hairline),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Extracted Documents',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${docs.length} loaded',
                  style: EditorialTheme.monoStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          if (mobile)
            ...List.generate(docs.length, (index) => _documentRow(c, docs, isDesktop, index))
          else
          Expanded(
            child: ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, color: EditorialColors.hairline),
              itemBuilder: (context, index) => _documentRow(c, docs, isDesktop, index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _documentRow(WorkspaceController c, List<ResearchDocument> docs, bool isDesktop, int index) {
                final doc = docs[index];
                final isSelected = _activeDoc?.id == doc.id;
                return Container(
                  color: isSelected
                      ? EditorialColors.limestone.withValues(alpha: 0.6)
                      : Colors.transparent,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () {
                          setState(() {
                            _selectedDocId = doc.id;
                            _selectedPage = null;
                            if (!isDesktop) _mobilePaneIndex = 1;
                          });
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 18,
                              color: isSelected
                                  ? EditorialColors.lapis
                                  : EditorialColors.inkMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.fileName,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? EditorialColors.lapis
                                          : EditorialColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${doc.pageCount} pp · ${doc.wordCount} words',
                                    style: EditorialTheme.monoStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          TextButton(
                            onPressed: () => c.sendDocToAbstract(doc),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: const Text('Make Abstract',
                                style: TextStyle(fontSize: 12)),
                          ),
                          TextButton(
                            onPressed: () => c.sendDocToThesis(doc),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: const Text('Refine Thesis',
                                style: TextStyle(fontSize: 12)),
                          ),
                          TextButton(
                            onPressed: () => c.removeDocument(doc.id),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              foregroundColor: EditorialColors.terracotta,
                            ),
                            child: const Text('Remove',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
  }

  Widget _buildTextReader(ResearchDocument? doc, {bool mobile = false}) {
    if (doc == null) return const SizedBox.shrink();

    final pages = doc.pages.where((p) {
      if (_selectedPage != null && p.pageNumber != _selectedPage) return false;
      if (_searchQuery.trim().isNotEmpty &&
          !p.text.toLowerCase().contains(_searchQuery.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: EditorialColors.limestone,
              border: Border(
                bottom: BorderSide(color: EditorialColors.hairline),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Extracted Text Viewer · ${doc.pageCount} pages',
                      style: EditorialTheme.monoStyle(fontSize: 11),
                    ),
                    Text(
                      doc.fileName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 160,
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(fontSize: 12),
                        decoration: const InputDecoration(
                          hintText: 'Filter pages...',
                          isDense: true,
                          prefixIcon: Icon(Icons.search, size: 16),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                    DropdownButton<int?>(
                      value: _selectedPage,
                      onChanged: (v) => setState(() => _selectedPage = v),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('All Pages', style: TextStyle(fontSize: 12)),
                        ),
                        ...doc.pages.map(
                          (p) => DropdownMenuItem<int?>(
                            value: p.pageNumber,
                            child: Text(
                              'Page ${p.pageNumber}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (mobile)
            pages.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No extracted text matches your filter.', textAlign: TextAlign.center),
                  )
                : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: pages.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Page ${p.pageNumber} of ${doc.pageCount}', style: EditorialTheme.monoStyle(fontSize: 11)),
                    const SizedBox(height: 10),
                    SelectableText(p.text.isEmpty ? '(No readable text detected on this page.)' : p.text, style: EditorialTheme.proseStyle(fontSize: 15)),
                  ]),
                )).toList(),
              ),
            )
          else
          Expanded(
            child: pages.isEmpty
                ? const Center(
                    child: Text(
                      'No extracted text matches your filter.',
                      style: TextStyle(color: EditorialColors.inkMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: pages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 24),
                    itemBuilder: (context, idx) {
                      final p = pages[idx];
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.only(bottom: 6),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                        color: EditorialColors.hairline),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Page ${p.pageNumber} of ${doc.pageCount}',
                                      style: EditorialTheme.monoStyle(
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              SelectableText(
                                p.text.isEmpty
                                    ? '(No readable text detected on this page.)'
                                    : p.text,
                                style: EditorialTheme.proseStyle(fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
