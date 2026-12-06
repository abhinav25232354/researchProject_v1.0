import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/research_models.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';

class TaxonomyScreen extends StatefulWidget {
  final WorkspaceController controller;

  const TaxonomyScreen({super.key, required this.controller});

  @override
  State<TaxonomyScreen> createState() => _TaxonomyScreenState();
}

class _TaxonomyScreenState extends State<TaxonomyScreen> {
  String? _selectedCatId;
  String? _selectedSubId;
  String _filter = '';
  int _mobilePaneIndex = 1; // 0 = Categories, 1 = Detail & Sources

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error, stackTrace) {
      debugPrint(
          'Folio & Thesis: could not open external link: $error\n$stackTrace');
      widget.controller
          .reportFailure('Opening the source link', error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final taxonomy = c.taxonomy;

    if (taxonomy == null) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_tree_outlined,
                    size: 36, color: EditorialColors.inkMuted),
                const SizedBox(height: 12),
                Text(
                  'Categorized Taxonomy & Citations',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  c.documents.isNotEmpty
                      ? 'Your PDFs are ready. Use the configured AI provider to organize them into Main & Sub-Categories with resource and citation links.'
                      : 'Upload PDFs in the Documents tab first, then generate your research taxonomy.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: EditorialColors.inkMuted,
                    height: 1.5,
                  ),
                ),
                if (c.documents.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: c.isCategorizing ? null : c.categorizeAll,
                    icon: c.isCategorizing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.account_tree_outlined, size: 18),
                    label: Text(c.isCategorizing
                        ? 'Categorizing...'
                        : 'Generate Categories & Sources'),
                    style: FilledButton.styleFrom(
                      backgroundColor: EditorialColors.lapis,
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final q = _filter.trim().toLowerCase();
    final filteredCats = taxonomy.categories.where((cat) {
      if (q.isEmpty) return true;
      if (cat.title.toLowerCase().contains(q) ||
          cat.summary.toLowerCase().contains(q)) {
        return true;
      }
      return cat.subCategories.any((sub) =>
          sub.title.toLowerCase().contains(q) ||
          sub.summary.toLowerCase().contains(q));
    }).toList();

    final activeCat = filteredCats.isEmpty
        ? null
        : filteredCats.firstWhere(
            (cat) => cat.id == _selectedCatId,
            orElse: () => filteredCats.first,
          );

    final activeSub = (activeCat == null || activeCat.subCategories.isEmpty)
        ? null
        : activeCat.subCategories.firstWhere(
            (sub) => sub.id == _selectedSubId,
            orElse: () => activeCat.subCategories.first,
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;

        final header = Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Text(
                      'Research Taxonomy & Cited Resources',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: 200,
                          child: TextField(
                            onChanged: (v) => setState(() => _filter = v),
                            style: const TextStyle(fontSize: 12),
                            decoration: const InputDecoration(
                              hintText: 'Search categories...',
                              isDense: true,
                              prefixIcon: Icon(Icons.search, size: 16),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: c.enrichingSubIds.isNotEmpty
                              ? null
                              : c.enrichAllPending,
                          icon: const Icon(Icons.menu_book_outlined, size: 16),
                          label: const Text('Resolve Pending Sources',
                              style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  taxonomy.corpusSummary,
                  style: EditorialTheme.proseStyle(
                    fontSize: 14,
                    color: EditorialColors.inkMuted,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        );

        if (!isDesktop) {
          final mobileContent = _mobilePaneIndex == 0
              ? _buildTree(c, filteredCats, activeCat, activeSub, false, mobile: true)
              : _buildDetail(c, activeCat, activeSub, mobile: true);
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 0, label: Text('Categories (${filteredCats.length})')),
                    ButtonSegment(value: 1, label: Text(activeSub?.title ?? 'Details & Sources', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                  selected: {_mobilePaneIndex},
                  onSelectionChanged: (sel) => setState(() => _mobilePaneIndex = sel.first),
                ),
                const SizedBox(height: 12),
                mobileContent,
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (constraints.maxHeight < 560)
              SizedBox(
                height: constraints.maxHeight * 0.42,
                child: SingleChildScrollView(child: header),
              )
            else
              header,
            const SizedBox(height: 12),
            if (!isDesktop) ...[
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text(
                      'Categories (${filteredCats.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text(
                      activeSub?.title ?? 'Details & Sources',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                          width: 320,
                          child: _buildTree(
                              c, filteredCats, activeCat, activeSub, isDesktop),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildDetail(c, activeCat, activeSub),
                        ),
                      ],
                    )
                  : _mobilePaneIndex == 0
                      ? _buildTree(
                          c, filteredCats, activeCat, activeSub, isDesktop)
                      : _buildDetail(c, activeCat, activeSub),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTree(
    WorkspaceController c,
    List<MainCategory> categories,
    MainCategory? activeCat,
    SubCategory? activeSub,
    bool isDesktop,
    {bool mobile = false}
  ) {
    return Card(
      child: mobile ? Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: categories.asMap().entries.map((entry) {
          final index = entry.key;
          final cat = entry.value;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${(index + 1).toString().padLeft(2, '0')}. Main Category', style: EditorialTheme.monoStyle(fontSize: 11)),
            Text(cat.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ...cat.subCategories.map((sub) => ListTile(
              dense: true,
              title: Text(sub.title),
              selected: sub.id == activeSub?.id,
              onTap: () => setState(() { _selectedCatId = cat.id; _selectedSubId = sub.id; _mobilePaneIndex = 1; }),
            )),
            const Divider(height: 20),
          ]);
        }).toList()),
      ) : ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: categories.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 20, color: EditorialColors.hairline),
        itemBuilder: (context, catIdx) {
          final cat = categories[catIdx];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${(catIdx + 1).toString().padLeft(2, '0')}. Main Category',
                style: EditorialTheme.monoStyle(fontSize: 11),
              ),
              const SizedBox(height: 2),
              Text(
                cat.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 16,
                      color: activeCat?.id == cat.id
                          ? EditorialColors.lapis
                          : EditorialColors.ink,
                    ),
              ),
              const SizedBox(height: 8),
              ...cat.subCategories.asMap().entries.map((entry) {
                final subIdx = entry.key;
                final sub = entry.value;
                final isSelected = activeSub?.id == sub.id;
                final isEnriching = c.enrichingSubIds.contains(sub.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedCatId = cat.id;
                        _selectedSubId = sub.id;
                        if (!isDesktop) _mobilePaneIndex = 1;
                      });
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 42),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? EditorialColors.lapis
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${catIdx + 1}.${subIdx + 1} ${sub.title}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: isSelected
                                    ? Colors.white
                                    : EditorialColors.ink,
                              ),
                            ),
                          ),
                          if (isEnriching)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else if (sub.enriched)
                            Icon(
                              Icons.check_circle_outline,
                              size: 16,
                              color: isSelected
                                  ? Colors.white
                                  : EditorialColors.forest,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDetail(
    WorkspaceController c,
    MainCategory? category,
    SubCategory? sub,
    {bool mobile = false}
  ) {
    if (category == null || sub == null) {
      return const Card(
        child: Center(
          child:
              Text('Select a sub-category to inspect resources and citations.'),
        ),
      );
    }

    final isEnriching = c.enrichingSubIds.contains(sub.id);

    final detailChildren = <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Text(
                      '${category.title} / Sub-Category',
                      style: const TextStyle(
                        fontSize: 12,
                        color: EditorialColors.inkMuted,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: isEnriching
                          ? null
                          : () => c.enrichSubCategory(category, sub),
                      icon: isEnriching
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_stories_outlined, size: 15),
                      label: Text(
                        sub.enriched
                            ? 'Refresh Sources'
                            : 'Resolve Resources & Citations',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  sub.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  sub.summary,
                  style: EditorialTheme.proseStyle(fontSize: 15),
                ),
                if (sub.keyFindings.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Key Findings',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...sub.keyFindings.asMap().entries.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${(e.key + 1).toString().padLeft(2, '0')}. ',
                                style: EditorialTheme.monoStyle(fontSize: 12),
                              ),
                              Expanded(
                                child: Text(
                                  e.value,
                                  style: const TextStyle(
                                      fontSize: 14, height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
                if (sub.sourceExcerpts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Grounded Document Excerpts',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...sub.sourceExcerpts.map(
                    (ex) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: EditorialColors.paper,
                        border: Border.all(color: EditorialColors.hairline),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '“${ex.quote}”',
                            style: EditorialTheme.proseStyle(
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${ex.documentName} · Page ${ex.pageNumber}',
                            style: EditorialTheme.monoStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildLinkCard(
          title: 'Resources for Further Detail',
          icon: Icons.auto_stories_outlined,
          iconColor: EditorialColors.lapis,
          items: sub.resources,
          emptyText:
              'Tap Resolve Resources & Citations above to find relevant reference guides and surveys with your configured AI provider.',
        ),
        const SizedBox(height: 16),
        _buildLinkCard(
          title: 'Sources & Citations',
          icon: Icons.bookmark_border,
          iconColor: EditorialColors.terracotta,
          items: sub.citations,
          emptyText:
              'Tap Resolve Resources & Citations above to organize primary citations and PDF-extracted links.',
        ),
      ];
    return mobile ? Column(children: detailChildren) : ListView(children: detailChildren);
  }

  Widget _buildLinkCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<ExternalLinkItem> items,
    required String emptyText,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${items.length}',
                  style: EditorialTheme.monoStyle(fontSize: 12),
                ),
              ],
            ),
            const Divider(height: 22, color: EditorialColors.hairline),
            if (items.isEmpty)
              Text(
                emptyText,
                style: const TextStyle(
                  fontSize: 13,
                  color: EditorialColors.inkMuted,
                ),
              )
            else
              ...items.asMap().entries.map((entry) {
                final item = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                      bottom: entry.key == items.length - 1 ? 0 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => _launchExternal(item.url),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: EditorialColors.lapis,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.open_in_new,
                                size: 15, color: EditorialColors.lapis),
                          ],
                        ),
                      ),
                      if (item.authorsOrSource != null &&
                          item.authorsOrSource!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.authorsOrSource!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: EditorialColors.inkMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: EditorialColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () => _launchExternal(item.url),
                        child: Text(
                          item.url,
                          style: EditorialTheme.monoStyle(
                            fontSize: 11,
                            color: EditorialColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
