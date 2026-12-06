import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workspace_controller.dart';
import '../services/document_export_service.dart';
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
    (
      label: 'Taxonomy',
      shortLabel: 'Topics',
      icon: Icons.account_tree_outlined
    ),
    (label: 'Abstract', shortLabel: 'Abstract', icon: Icons.menu_book_outlined),
    (
      label: 'Refine Thesis',
      shortLabel: 'Refine',
      icon: Icons.spellcheck_outlined
    ),
  ];

  void _openExportAndEngineSheet(BuildContext context) {
    final useAppleGlass =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      backgroundColor:
          useAppleGlass ? Colors.transparent : EditorialColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => ListenableBuilder(
        listenable: widget.controller,
        builder: (sheetContext, _) {
          final sheet = _ExportAndEngineSheet(
            controller: widget.controller,
            parentContext: context,
          );
          if (!useAppleGlass) return sheet;
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: ColoredBox(
                color: EditorialColors.card.withValues(alpha: 0.78),
                child: sheet,
              ),
            ),
          );
        },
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
        final useAppleGlass =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(isDesktop ? 64 : 54),
            child: _platformSurface(
              useAppleGlass: useAppleGlass,
              fallbackColor: EditorialColors.paper,
              border:
                  Border(bottom: BorderSide(color: EditorialColors.hairline)),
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
                          Semantics(
                            label: 'ThesisMate',
                            child: Image.asset(
                              'Thesis.png',
                              width: isPhone ? 48 : 58,
                              height: isPhone ? 48 : 58,
                              fit: BoxFit.contain,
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
                          IconButton(
                            tooltip: c.isDarkMode
                                ? 'Switch to light mode'
                                : 'Switch to dark mode',
                            onPressed: () => c.setDarkMode(!c.isDarkMode),
                            icon: Icon(c.isDarkMode
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined),
                          ),
                          const SizedBox(width: 6),
                          FilledButton.icon(
                            onPressed: () => _openExportAndEngineSheet(context),
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: const Text('Export'),
                            style: FilledButton.styleFrom(
                              backgroundColor: EditorialColors.ink,
                              foregroundColor: EditorialColors.paper,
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
                  decoration: BoxDecoration(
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
                    selectedLabelTextStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: EditorialColors.lapis,
                    ),
                    unselectedLabelTextStyle: TextStyle(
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
                      padding: isPhone
                          ? const EdgeInsets.fromLTRB(12, 24, 12, 16)
                          : const EdgeInsets.all(24),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: isPhone
              ? _platformSurface(
                  useAppleGlass: useAppleGlass,
                  fallbackColor: EditorialColors.paper,
                  border:
                      Border(top: BorderSide(color: EditorialColors.hairline)),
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

Widget _platformSurface({
  required Widget child,
  required bool useAppleGlass,
  required Color fallbackColor,
  required Border border,
}) =>
    ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: useAppleGlass ? 18 : 0,
          sigmaY: useAppleGlass ? 18 : 0,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: useAppleGlass
                ? EditorialColors.paper.withValues(alpha: 0.72)
                : fallbackColor,
            border: border,
          ),
          child: child,
        ),
      ),
    );

class _ExportAndEngineSheet extends StatefulWidget {
  final WorkspaceController controller;
  final BuildContext parentContext;

  const _ExportAndEngineSheet({
    required this.controller,
    required this.parentContext,
  });

  @override
  State<_ExportAndEngineSheet> createState() => _ExportAndEngineSheetState();
}

class _ExportAndEngineSheetState extends State<_ExportAndEngineSheet> {
  final _exporter = DocumentExportService();
  late final TextEditingController _apiKeyController;
  String _selectedExport = 'dossier_pdf';
  bool _saving = false;
  bool _edgeBackArmed = false;

  @override
  void initState() {
    super.initState();
    _apiKeyController = TextEditingController();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _runSelectedExport(WorkspaceController c) async {
    try {
      switch (_selectedExport) {
        case 'dossier_pdf':
          await _exporter.savePdf(
              fileName: 'research-dossier', text: c.exportDossierMarkdown());
        case 'dossier_docx':
          await _exporter.saveDocx(
              fileName: 'research-dossier', text: c.exportDossierMarkdown());
        case 'thesis_pdf':
          await _exporter.savePdf(
              fileName: 'thesis', text: c.thesisSession.currentText);
        case 'thesis_docx':
          await _exporter.saveDocx(
              fileName: 'thesis', text: c.thesisSession.currentText);
        case 'dossier_md':
          await Clipboard.setData(
              ClipboardData(text: c.exportDossierMarkdown()));
        case 'thesis_text':
          await Clipboard.setData(
              ClipboardData(text: c.thesisSession.currentText));
      }
      final isCopyAction =
          _selectedExport == 'dossier_md' || _selectedExport == 'thesis_text';
      if (isCopyAction && mounted) {
        Navigator.of(context).pop();
      }
      if (mounted && widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
          SnackBar(
              content: Text(isCopyAction
                  ? 'Text copied to the clipboard.'
                  : 'Your document is ready.')),
        );
      }
    } catch (error, stackTrace) {
      c.reportFailure('Document export', error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return PopScope(
      canPop: true,
      child: GestureDetector(
        onHorizontalDragStart: (details) {
          _edgeBackArmed = details.localPosition.dx <= 28;
        },
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (_edgeBackArmed && velocity > 500 && mounted) {
            Navigator.of(context).maybePop();
          }
          _edgeBackArmed = false;
        },
        child: SafeArea(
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
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back to workspace',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Export & AI Provider',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'Choose an export',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedExport,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.file_download_outlined),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                            ),
                            items: const [
                              DropdownMenuItem(
                                  value: 'dossier_pdf',
                                  child: Text('Research dossier · PDF')),
                              DropdownMenuItem(
                                  value: 'dossier_docx',
                                  child: Text('Research dossier · DOCX')),
                              DropdownMenuItem(
                                  value: 'thesis_pdf',
                                  child: Text('Current thesis · PDF')),
                              DropdownMenuItem(
                                  value: 'thesis_docx',
                                  child: Text('Current thesis · DOCX')),
                              DropdownMenuItem(
                                  value: 'dossier_md',
                                  child:
                                      Text('Copy research dossier · Markdown')),
                              DropdownMenuItem(
                                  value: 'thesis_text',
                                  child: Text('Copy clean thesis text')),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedExport = value);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _runSelectedExport(c),
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: Text(
                        _selectedExport == 'dossier_md' ||
                                _selectedExport == 'thesis_text'
                            ? 'Copy selected text'
                            : 'Export selected file',
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListenableBuilder(
                      listenable: c,
                      builder: (context, _) => SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(c.isDarkMode
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined),
                        title: const Text('Dark mode'),
                        subtitle: const Text(
                            'Use a darker appearance throughout the app'),
                        value: c.isDarkMode,
                        onChanged: c.setDarkMode,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Divider(color: EditorialColors.hairline),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: EditorialColors.paper,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: EditorialColors.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('GEMINI API KEY',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: EditorialColors.inkMuted)),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _apiKeyController,
                            obscureText: true,
                            keyboardType: TextInputType.visiblePassword,
                            autofillHints: const [AutofillHints.password],
                            decoration: const InputDecoration(
                              labelText: 'Paste your Gemini API key',
                              hintText: 'Leave blank to keep the current key',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'AI requests are sent directly to the provider. On the web, browser users can inspect and extract the API key; use a server-side proxy for public deployment.',
                            style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: EditorialColors.inkMuted),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _saving
                                ? null
                                : () async {
                                    setState(() => _saving = true);
                                    try {
                                      await c.updateAiProviderConfig(
                                        provider: 'gemini',
                                        apiKey: _apiKeyController.text,
                                        model: 'gemini-3.8-flash',
                                        baseUrl:
                                            'https://generativelanguage.googleapis.com/v1beta',
                                      );
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                      }
                                    } catch (error, stackTrace) {
                                      c.reportFailure(
                                          'Saving AI provider settings',
                                          error,
                                          stackTrace);
                                    } finally {
                                      if (mounted) {
                                        setState(() => _saving = false);
                                      }
                                    }
                                  },
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.save_outlined, size: 18),
                            label: Text(
                                _saving ? 'Saving...' : 'Save AI Settings'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () async {
                        await c.clearAll();
                        if (context.mounted) Navigator.pop(context);
                      },
                      icon: Icon(Icons.delete_outline,
                          size: 18, color: EditorialColors.terracotta),
                      label: Text(
                        'Clear Local Session',
                        style: TextStyle(color: EditorialColors.terracotta),
                      ),
                    ),
                  ],
                ),
              ),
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
