import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'screens/abstract_screen.dart';
import 'screens/documents_screen.dart';
import 'screens/taxonomy_screen.dart';
import 'screens/thesis_refiner_screen.dart';
import 'services/ollama_service.dart';
import 'services/pdf_extractor_service.dart';
import 'services/workspace_storage.dart';
import 'state/workspace_controller.dart';
import 'theme/editorial_theme.dart';
import 'widgets/adaptive_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (_) => const SizedBox.shrink();
  runApp(const FolioThesisApp());
}

class FolioThesisApp extends StatefulWidget {
  const FolioThesisApp({super.key});

  @override
  State<FolioThesisApp> createState() => _FolioThesisAppState();
}

class _FolioThesisAppState extends State<FolioThesisApp> {
  late final WorkspaceController _controller;
  final _navigatorKey = GlobalKey<NavigatorState>();
  bool _showingError = false;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _controller = WorkspaceController(
      pdfExtractor: PdfExtractorService(),
      ollamaService: OllamaService(),
      storage: WorkspaceStorage(),
    );
    _controller.addListener(_presentPendingError);
    _controller.addListener(_syncThemeMode);
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      _controller.reportFailure('Application error', details.exception,
          details.stack ?? StackTrace.current);
    };
    PlatformDispatcher.instance.onError = (error, stackTrace) {
      _controller.reportFailure('Application error', error, stackTrace);
      return true;
    };
    unawaited(_controller.init().catchError((Object error, StackTrace stack) {
      debugPrint('Folio & Thesis: startup failed: $error\n$stack');
      _controller.reportFailure('Workspace setup', error, stack);
    }));
  }

  void _syncThemeMode() {
    if (!mounted || _isDarkMode == _controller.isDarkMode) return;
    setState(() => _isDarkMode = _controller.isDarkMode);
  }

  void _presentPendingError() {
    final error = _controller.pendingError;
    if (error == null || _showingError) return;
    _controller.clearPendingError();
    _showingError = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final context = _navigatorKey.currentContext;
      if (context != null && mounted) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: EditorialColors.terracotta.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.info_outline_rounded,
                  color: EditorialColors.terracotta),
            ),
            title: Text(error.title, textAlign: TextAlign.center),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(error.message, textAlign: TextAlign.center),
                  if (error.hint?.isNotEmpty == true) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: EditorialColors.limestone,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: EditorialColors.hairline),
                      ),
                      child: Text(error.hint!,
                          style: const TextStyle(height: 1.45)),
                    ),
                  ],
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Understood'),
              ),
            ],
          ),
        );
      }
      _showingError = false;
      if (_controller.pendingError != null && mounted) {
        _presentPendingError();
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_presentPendingError);
    _controller.removeListener(_syncThemeMode);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'ThesisMate',
      debugShowCheckedModeBanner: false,
      theme: EditorialTheme.buildTheme(isDark: _isDarkMode),
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final screens = [
            DocumentsScreen(controller: _controller),
            TaxonomyScreen(controller: _controller),
            AbstractScreen(controller: _controller),
            ThesisRefinerScreen(controller: _controller),
          ];

          return AdaptiveShell(
            controller: _controller,
            child: IndexedStack(
              index: _controller.activeTabIndex,
              children: screens,
            ),
          );
        },
      ),
    );
  }
}
