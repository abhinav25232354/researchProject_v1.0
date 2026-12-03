import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/research_models.dart';
import '../state/workspace_controller.dart';
import '../theme/editorial_theme.dart';
import 'notice_dialog.dart';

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
  bool _showingNotice = false;

  static const _destinations = [
    (label: 'Documents', shortLabel: 'Docs', icon: Icons.description_outlined),
    (label: 'Taxonomy', shortLabel: 'Topics', icon: Icons.account_tree_outlined),
    (label: 'Abstract', shortLabel: 'Abstract', icon: Icons.menu_book_outlined),
    (label: 'Refine Thesis', shortLabel: 'Refine', icon: Icons.spellcheck_outlined),
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AdaptiveShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    final pending = widget.controller.pendingNotice;
    if (pending != null && !_showingNotice && mounted) {
      _showingNotice = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        widget.controller.clearPendingNotice();
        await NoticeDialog.show(
          context,
          notice: pending,
          onOpenSettings: () {
            if (mounted) _openExportAndEngineSheet(context);
          },
        );
        _showingNotice = false;
      });
    }
  }

  void _openExportAndEngineSheet(BuildContext context) {
    final c = widget.controller;
    final urlController = TextEditingController(text: c.ollamaService.baseUrl);
    final modelController = TextEditingController(
      text: c.ollamaService.preferredModel ?? '',
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorialColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        OllamaStatus? checkedStatus;
        bool isChecking = false;

        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            Future<void> runStatusCheck() async {
              setSheetState(() => isChecking = true);
              final status = await c.checkOllamaStatus(urlController.text);
              if (sheetCtx.mounted) {
                setSheetState(() {
                  checkedStatus = status;
                  isChecking = false;
                  if (status.connected &&
                      modelController.text.trim().isEmpty &&
                      status.activeModel.isNotEmpty) {
                    modelController.text = status.activeModel;
                  }
                });
              }
            }

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Export & Local Ollama Engine',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final md = c.exportDossierMarkdown();
                      await Clipboard.setData(ClipboardData(text: md));
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Full Markdown dossier copied to clipboard.'),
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
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Current thesis text copied to clipboard.'),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Local Ollama Host URL',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              color: EditorialColors.inkMuted,
                            ),
                      ),
                      TextButton.icon(
                        onPressed: isChecking ? null : runStatusCheck,
                        icon: isChecking
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh, size: 15),
                        label: const Text('Check Models',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        label: const Text('Desktop / iOS (127.0.0.1)',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          urlController.text = 'http://127.0.0.1:11434';
                          runStatusCheck();
                        },
                      ),
                      ActionChip(
                        label: const Text('Android Emulator (10.0.2.2)',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          urlController.text = 'http://10.0.2.2:11434';
                          runStatusCheck();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlController,
                    style: EditorialTheme.monoStyle(
                      fontSize: 12,
                      color: EditorialColors.ink,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'http://127.0.0.1:11434',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Local Model Name (e.g. llama3.2, qwen2.5, mistral)',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          color: EditorialColors.inkMuted,
                        ),
                  ),
                  const SizedBox(height: 6),
                  if (checkedStatus != null &&
                      checkedStatus!.models.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: checkedStatus!.models
                              .contains(modelController.text.trim())
                          ? modelController.text.trim()
                          : checkedStatus!.models.first,
                      decoration: const InputDecoration(isDense: true),
                      items: checkedStatus!.models
                          .map((m) => DropdownMenuItem(
                                value: m,
                                child: Text(m,
                                    style: EditorialTheme.monoStyle(
                                        fontSize: 12,
                                        color: EditorialColors.ink)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => modelController.text = val);
                        }
                      },
                    ),
                  ] else
                    TextField(
                      controller: modelController,
                      style: EditorialTheme.monoStyle(
                        fontSize: 12,
                        color: EditorialColors.ink,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Auto-detect installed model (or llama3.2)',
                        isDense: true,
                      ),
                    ),
                  if (checkedStatus != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: EditorialColors.paper,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: EditorialColors.hairline),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            checkedStatus!.connected
                                ? Icons.check_circle_outline
                                : Icons.info_outline,
                            size: 16,
                            color: checkedStatus!.connected
                                ? EditorialColors.forest
                                : EditorialColors.lapis,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              checkedStatus!.connected
                                  ? (checkedStatus!.models.isNotEmpty
                                      ? 'Connected · ${checkedStatus!.models.length} model(s) ready offline'
                                      : checkedStatus!.hint ?? 'Connected')
                                  : (checkedStatus!.hint ??
                                      'Start Ollama locally ("ollama serve").'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: EditorialColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () async {
                      await c.updateOllamaConfig(
                        url: urlController.text,
                        model: modelController.text,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      backgroundColor: EditorialColors.lapis,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Save Offline Settings'),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () async {
                      await c.clearAll();
                      if (ctx.mounted) Navigator.pop(ctx);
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
            );
          },
        );
      },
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
                    height: 62,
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
