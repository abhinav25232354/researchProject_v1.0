# Folio & Thesis — 100% Offline Flutter Cross-Platform App

Standalone, offline-first Flutter workspace for **Folio & Thesis**, powered by on-device PDF extraction (`syncfusion_flutter_pdf`) and local **Ollama** inference — zero cloud APIs or external font downloads required.

Adapts responsively across every screen size:
- **Phones (`< 600dp`)**: Compact top bar, bottom navigation bar, and single-pane tab switchers.
- **Tablets (`600dp – 1023dp`)**: Adaptive vertical `NavigationRail` and balanced workspace columns.
- **Desktop & Web (`>= 1024dp`)**: Editorial 3-zone top bar and full split-pane reading and copyediting views.

## Offline Capabilities

1. **On-Device Multi-PDF Extraction**: Pick one or more PDF files (`file_picker`), extract page-indexed text plus embedded URLs/DOIs purely offline in Dart, and browse page-by-page.
2. **Categorization & Citation Organization**: Categorize your corpus into Main Categories and Sub-Categories using your local Ollama model, with resources and citations organized from extracted references.
3. **Make Abstract**: Generate Structured (IMRaD) or Single-Paragraph abstracts offline from uploaded PDFs or pasted manuscripts.
4. **Refine Thesis**: Audit grammar, verb tense shifts, agreement, punctuation, and clarity with deterministic exact coordinates (`Page`, `Paragraph`, `Line`, `Column`, `Character Offset`) and per-issue **Approve Fix** or **Skip** controls.
5. **Calm Notice Modals & Local Persistence**: Auto-saves workspace state via `SharedPreferences` and presents friendly editorial popups instead of intrusive red error banners.

## Cross-Platform Setup

1. Generate platform runners (Android, iOS, Web, macOS, Windows, Linux):
   ```bash
   flutter create . --project-name folio_thesis
   ```
2. Install Dart packages:
   ```bash
   flutter pub get
   ```
3. Start Ollama locally with a model installed:
   ```bash
   ollama pull llama3.2
   ollama serve
   ```
4. Platform host notes:
   - **Desktop / iOS / macOS / Linux / Windows**: Default host `http://127.0.0.1:11434` works out of the box.
   - **Android Emulator**: Inside **Export -> Local Ollama Host URL**, tap the `Android Emulator (10.0.2.2)` preset chip (`http://10.0.2.2:11434`). For release Android builds targeting local HTTP Ollama on LAN/loopback, ensure `android:usesCleartextTraffic="true"` is enabled in `android/app/src/main/AndroidManifest.xml`.
   - **Flutter Web**: Start Ollama with `OLLAMA_ORIGINS=* ollama serve` so local browser requests are allowed.
