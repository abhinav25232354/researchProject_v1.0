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
  FlutterError.onError = (details) => FlutterError.presentError(details);
  ErrorWidget.builder = (_) => const SizedBox.shrink();
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('Folio & Thesis: uncaught platform error: $error\n$stackTrace');
    return true;
  };
  runApp(const FolioThesisApp());
}

class FolioThesisApp extends StatefulWidget {
  const FolioThesisApp({super.key});

  @override
  State<FolioThesisApp> createState() => _FolioThesisAppState();
}

class _FolioThesisAppState extends State<FolioThesisApp> {
  late final WorkspaceController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WorkspaceController(
      pdfExtractor: PdfExtractorService(),
      ollamaService: OllamaService(),
      storage: WorkspaceStorage(),
    );
    unawaited(_controller.init().catchError((Object error, StackTrace stack) {
      debugPrint('Folio & Thesis: startup failed: $error\n$stack');
    }));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Folio & Thesis',
      debugShowCheckedModeBanner: false,
      theme: EditorialTheme.buildLightTheme(),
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
