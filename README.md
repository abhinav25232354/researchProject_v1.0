# Folio & Thesis

A cross-platform Flutter research workspace for PDF extraction, thematic organization, academic abstract drafting, and thesis refinement.

## AI provider setup

Abstract drafting, thesis refinement, categorization, and bibliography assistance use the provider in `assets/ai_credentials.json`. Copy `assets/ai_credentials.example.json` to that name and fill in your API key. The local credentials file is ignored by Git so it is not accidentally committed. Rebuild the app after editing the file.

Supported provider values:

- `gemini`: Gemini Developer API, using `x-goog-api-key` and `generateContent`.
- `openai_compatible`: any provider exposing the OpenAI chat completions format. Set its `baseUrl`, `apiKey`, and `model` accordingly.

Gemini chat subscriptions and Gemini Developer API access are separate products. The API key must be enabled for the Gemini Developer API, and API usage may have separate limits or billing. A Flutter app packages its JSON asset into the client, where a determined user can extract the key; use this setup for a private/local build. For public distribution, proxy AI calls through a server and keep the key there.

## Run

```sh
flutter pub get
flutter run
```

The app also uses local PDF extraction and saves workspace content on-device. AI features require an internet connection.

