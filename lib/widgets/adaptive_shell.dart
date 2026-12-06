import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/research_models.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';

class AdaptiveShell extends StatefulWidget {
  final WorkspaceController controller;
  final Widget child;

  const AdaptiveShell({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  static const _destinations = [
    (label: 'Documents', shortLabel: 'Docs', icon: Icons.description_outlined),
    (label: 'Taxonomy', shortLabel: 'Topics', icon: Icons.account_tree_outlined),
    (label: 'Abstract', shortLabel: 'Abstract', icon: Icons.menu_book_outlined),
    (label: 'Refine Thesis', shortLabel: 'Refine', icon: Icons.spellcheck_outlined),
  ];

  void _openExportAndEngineSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorialColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ExportAndEngineSheet(
        controller: widget.controller,
        parentContext: context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isPhone = width < 600;
        final isTablet = width >= 600 && width < 1024;
        final isDesktop = width >= 1024;

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(isDesktop ? 64 : 54),
            child: Container(
              decoration: const BoxDecoration(
                color: EditorialColors.paper,
                border: Border(
                  bottom: BorderSide(color: EditorialColors.hairline),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1440),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isPhone ? 16 : 24,
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Folio & Thesis',
                            style: EditorialTheme.displayStyle(
                              fontSize: isPhone ? 18 : 20,
                              fontWeight: FontWeight.w600,
                              color: EditorialColors.ink,
                            ),
                          ),
                          if (isDesktop) ...[
                            const Spacer(),
                            for (var i = 0; i < _destinations.length; i++) ...[
                              _DesktopNavTab(
                                label: _destinations[i].label,
                                active: c.activeTabIndex == i,
                                onTap: () => c.setTab(i),
                              ),
                              if (i < _destinations.length - 1)
                                const SizedBox(width: 24),
                            ],
                            const Spacer(),
                          ] else
                            const Spacer(),
                          FilledButton.icon(
                            onPressed: () => _openExportAndEngineSheet(context),
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: const Text('Export'),
                            style: FilledButton.styleFrom(
                              backgroundColor: EditorialColors.ink,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          body: Row(
            children: [
              if (isTablet)
                Container(
                  decoration: const BoxDecoration(
                    color: EditorialColors.limestone,
                    border: Border(
                      right: BorderSide(color: EditorialColors.hairline),
                    ),
                  ),
                  child: NavigationRail(
                    backgroundColor: Colors.transparent,
                    selectedIndex: c.activeTabIndex,
                    onDestinationSelected: c.setTab,
                    labelType: NavigationRailLabelType.all,
                    indicatorColor: EditorialColors.lapis,
                    selectedIconTheme: const IconThemeData(color: Colors.white),
                    selectedLabelTextStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: EditorialColors.lapis,
                    ),
                    unselectedLabelTextStyle: const TextStyle(
                      fontSize: 11,
                      color: EditorialColors.inkMuted,
                    ),
                    destinations: _destinations
                        .map(
                          (d) => NavigationRailDestination(
                            icon: Icon(d.icon),
                            label: Text(d.shortLabel),
                          ),
                        )
                        .toList(),
                  ),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1440),
                    child: Padding(
                      padding: EdgeInsets.all(isPhone ? 12 : 24),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: isPhone
              ? Container(
                  decoration: const BoxDecoration(
                    color: EditorialColors.paper,
                    border: Border(
                      top: BorderSide(color: EditorialColors.hairline),
                    ),
                  ),
                  child: NavigationBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    selectedIndex: c.activeTabIndex,
                    onDestinationSelected: c.setTab,
                    indicatorColor:
                        EditorialColors.lapis.withValues(alpha: 0.12),
                    destinations: _destinations
                        .map(
                          (d) => NavigationDestination(
                            icon: Icon(d.icon, color: EditorialColors.inkMuted),
                            selectedIcon:
                                Icon(d.icon, color: EditorialColors.lapis),
                            label: d.shortLabel,
                          ),
                        )
                        .toList(),
                  ),
                )
              : null,
        );
      },
    );
  }
}

class _ExportAndEngineSheet extends StatelessWidget {
  final WorkspaceController controller;
  final BuildContext parentContext;

  const _ExportAndEngineSheet({
    required this.controller,
    required this.parentContext,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          Text(
            'Export & AI Provider',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              final md = c.exportDossierMarkdown();
              await Clipboard.setData(ClipboardData(text: md));
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(parentContext).showSnackBar(
                  const SnackBar(
                    content: Text('Full Markdown dossier copied to clipboard.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_all_outlined, size: 18),
            label: const Text('Copy Full Research Dossier (.md)'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: EditorialColors.ink,
              side: const BorderSide(color: EditorialColors.hairline),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final thesis = c.thesisSession.currentText;
              await Clipboard.setData(ClipboardData(text: thesis));
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(parentContext).showSnackBar(
                  const SnackBar(
                    content: Text('Current thesis text copied to clipboard.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.article_outlined, size: 18),
            label: const Text('Copy Clean Thesis Text'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: EditorialColors.ink,
              side: const BorderSide(color: EditorialColors.hairline),
            ),
          ),
          const SizedBox(height: 18),
          const Divider(color: EditorialColors.hairline),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EditorialColors.paper,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: EditorialColors.hairline),
            ),
            child: const Text(
              'AI writing and refinement use assets/ai_credentials.json. Edit that file and rebuild the app to change provider, API key, model, or endpoint. AI features need an internet connection.',
              style: TextStyle(fontSize: 13, height: 1.5),
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () async {
              await c.clearAll();
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.delete_outline,
                size: 18, color: EditorialColors.terracotta),
            label: const Text(
              'Clear Local Session',
              style: TextStyle(color: EditorialColors.terracotta),
            ),
          ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopNavTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _DesktopNavTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? EditorialColors.lapis : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: active ? EditorialColors.lapis : EditorialColors.inkMuted,
          ),
        ),
      ),
    );
  }
}
