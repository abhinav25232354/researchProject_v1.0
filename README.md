# ThesisMate

ThesisMate is a cross-platform academic research workspace for extracting text from PDFs, organizing research, drafting abstracts, and refining thesis writing. The same Flutter app runs as a web application, an installable web app (PWA), and native Android, iOS, Windows, macOS, and Linux apps.

`Thesis.png` is the shared brand image used for the in-app header, browser/PWA icons, desktop and mobile app icons, and launch screens. Replace it and rebuild the platform targets to update the branding.

## Run locally

```sh
flutter pub get
flutter run
```

## AI provider settings

Open **Export & AI Provider** in the app and paste your Gemini API key. The app selects its Gemini model and service URL automatically. Keys are not bundled with the app; settings are kept on the device (in browser storage on web). The app works independently for local PDF reading and writing without configuring an AI key. Choose an export format from the dropdown to save the research dossier or current thesis as PDF or DOCX, or copy either text version.

AI requests go from the app directly to the selected provider. A key bundled in a native app can be extracted; a key used by a website can be inspected by visitors and browser storage can be read. Use a trusted server-side proxy for public deployments. Some provider endpoints also require CORS support for browser requests. A Gemini chat subscription is separate from Gemini Developer API access, which may have separate usage limits and billing.

Document categorization makes one AI request. Resource and citation enrichment is a separate, optional action in the taxonomy view; choosing **Resolve Resources & Citations** sends one request per sub-category, sequentially, to avoid a burst of provider requests.

## Build outputs

On a machine with Flutter installed and platform tooling configured:

```sh
flutter build web --release
flutter build apk --release
```

The web files are written to `build/web`. The Android APK is under `build/app/outputs/flutter-apk/` and is debug-signed for sideload testing; configure a release keystore before publishing to Google Play. iOS builds require macOS and Xcode. `.github/workflows/ios.yml` builds the unsigned iOS app and packages it as an IPA in `build/ios/ipa/`. Flutter skips IPA export when codesigning is disabled, so the workflow packages the `.app` into the IPA layout itself. An unsigned IPA is a packaging artifact and must be signed before it can be installed on a physical iPhone or distributed. GitHub Actions builds web, Android, Windows, macOS, and Linux artifacts in `.github/workflows/build-platforms.yml`.

The web app should be hosted over HTTPS for installation and browser storage behavior. PDF text extraction runs locally; AI features require an internet connection.
