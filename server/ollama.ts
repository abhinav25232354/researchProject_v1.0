export class FriendlyServerError extends Error {
  status: number;
  title: string;
  hint?: string;

  constructor(status: number, title: string, message: string, hint?: string) {
    super(message);
    this.status = status;
    this.title = title;
    this.hint = hint;
  }
}

export function getDefaultOllamaUrl(): string {
  return (process.env.OLLAMA_BASE_URL || 'http://127.0.0.1:11434').replace(/\/+$/, '');
}

export function getDefaultOllamaModel(): string {
  return process.env.OLLAMA_MODEL || 'llama3.2';
}

function normalizeBaseUrl(raw?: string): string {
  const candidate = (raw || getDefaultOllamaUrl()).trim();
  return candidate.replace(/\/+$/, '');
}

export async function listOllamaModels(baseUrl?: string): Promise<{
  connected: boolean;
  baseUrl: string;
  models: string[];
  activeModel: string;
  hint?: string;
}> {
  const resolvedUrl = normalizeBaseUrl(baseUrl);
  try {
    const res = await fetch(`${resolvedUrl}/api/tags`, {
      method: 'GET',
      signal: AbortSignal.timeout(4000),
    });
    if (!res.ok) {
      return {
        connected: false,
        baseUrl: resolvedUrl,
        models: [],
        activeModel: getDefaultOllamaModel(),
        hint: `Ollama responded with status ${res.status}. Check that Ollama is running locally.`,
      };
    }

    const data = (await res.json()) as {
      models?: Array<{ name?: string; model?: string }>;
    };
    const models = (data.models || [])
      .map((m) => m.name || m.model || '')
      .filter(Boolean);

    const preferred = getDefaultOllamaModel();
    const activeModel = pickBestModel(models, preferred);

    return {
      connected: true,
      baseUrl: resolvedUrl,
      models,
      activeModel,
      hint:
        models.length === 0
          ? 'Ollama is running, but no local models are installed yet. Run "ollama pull llama3.2" in your terminal.'
          : undefined,
    };
  } catch {
    return {
      connected: false,
      baseUrl: resolvedUrl,
      models: [],
      activeModel: getDefaultOllamaModel(),
      hint: `Start Ollama locally ("ollama serve") on ${resolvedUrl} or configure your local Ollama host in Settings.`,
    };
  }
}

export function pickBestModel(models: string[], preferred?: string): string {
  if (models.length === 0) return preferred || getDefaultOllamaModel();
  if (preferred) {
    const exact = models.find((m) => m === preferred);
    if (exact) return exact;
    const prefix = models.find((m) => m.startsWith(preferred));
    if (prefix) return prefix;
  }
  const priority = ['qwen2.5', 'llama3.2', 'llama3.1', 'gemma3', 'gemma2', 'mistral', 'phi4'];
  for (const tag of priority) {
    const found = models.find((m) => m.toLowerCase().includes(tag));
    if (found) return found;
  }
  return models[0];
}

export function parseJsonLoose<T>(rawText: string, fallback: T): T {
  const trimmed = (rawText ?? '').trim();
  if (!trimmed) return fallback;

  const tryParse = (candidate: string): T | null => {
    try {
      return JSON.parse(candidate) as T;
    } catch {
      // Remove trailing commas before } or ] that local LLMs occasionally emit
      const repaired = candidate.replace(/,\s*([}\]])/g, '$1');
      try {
        return JSON.parse(repaired) as T;
      } catch {
        return null;
      }
    }
  };

  const direct = tryParse(trimmed);
  if (direct !== null) return direct;

  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fenced?.[1]) {
    const parsedFence = tryParse(fenced[1].trim());
    if (parsedFence !== null) return parsedFence;
  }

  const firstBrace = trimmed.indexOf('{');
  const lastBrace = trimmed.lastIndexOf('}');
  if (firstBrace !== -1 && lastBrace > firstBrace) {
    const parsedObj = tryParse(trimmed.slice(firstBrace, lastBrace + 1));
    if (parsedObj !== null) return parsedObj;
  }

  const firstBracket = trimmed.indexOf('[');
  const lastBracket = trimmed.lastIndexOf(']');
  if (firstBracket !== -1 && lastBracket > firstBracket) {
    const parsedArr = tryParse(trimmed.slice(firstBracket, lastBracket + 1));
    if (parsedArr !== null) return parsedArr;
  }

  return fallback;
}

export async function ollamaChatJson<T>(params: {
  baseUrl?: string;
  model?: string;
  systemPrompt: string;
  userPrompt: string;
  fallback: T;
}): Promise<{ data: T; modelUsed: string }> {
  const resolvedUrl = normalizeBaseUrl(params.baseUrl);
  const status = await listOllamaModels(resolvedUrl);

  if (!status.connected) {
    throw new FriendlyServerError(
      503,
      'Local Ollama Service Not Reachable',
      `Could not connect to Ollama at ${resolvedUrl}.`,
      'Make sure Ollama is running on this machine ("ollama serve"), or open Local Model Settings to point to your Ollama address.'
    );
  }

  if (status.models.length === 0) {
    throw new FriendlyServerError(
      400,
      'No Local Ollama Models Installed',
      'Ollama is running, but no language models were found locally.',
      'Install a local model by running "ollama pull llama3.2" or "ollama pull qwen2.5" in your terminal.'
    );
  }

  const modelToUse = pickBestModel(status.models, params.model);

  const runChat = async (useJsonFormat: boolean): Promise<string> => {
    const response = await fetch(`${resolvedUrl}/api/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      signal: AbortSignal.timeout(180000),
      body: JSON.stringify({
        model: modelToUse,
        stream: false,
        ...(useJsonFormat ? { format: 'json' } : {}),
        options: {
          temperature: 0.2,
          num_ctx: 16384,
        },
        messages: [
          { role: 'system', content: params.systemPrompt },
          { role: 'user', content: params.userPrompt },
        ],
      }),
    });

    if (!response.ok) {
      const text = await response.text().catch(() => '');
      throw new FriendlyServerError(
        response.status,
        'Local Model Returned a Notice',
        text || `Model "${modelToUse}" could not process this request.`,
        'Try choosing a different installed Ollama model or shortening the input text.'
      );
    }

    const payload = (await response.json()) as {
      message?: { content?: string };
      response?: string;
    };
    return payload.message?.content ?? payload.response ?? '';
  };

  let rawContent = '';
  try {
    rawContent = await runChat(true);
  } catch (err) {
    if (err instanceof FriendlyServerError) throw err;
    rawContent = await runChat(false);
  }

  const parsed = parseJsonLoose<T>(rawContent, params.fallback);
  return { data: parsed, modelUsed: modelToUse };
}

export function formatFriendlyError(err: unknown): {
  status: number;
  title: string;
  message: string;
  hint?: string;
} {
  if (err instanceof FriendlyServerError) {
    return {
      status: err.status,
      title: err.title,
      message: err.message,
      hint: err.hint,
    };
  }

  const raw = err instanceof Error ? err.message : String(err);
  if (raw.includes('ECONNREFUSED') || raw.includes('fetch failed')) {
    return {
      status: 503,
      title: 'Local Ollama Connection Needed',
      message: 'The local Ollama engine is not currently responding.',
      hint: 'Start Ollama on your device ("ollama serve") and verify the model URL in Settings.',
    };
  }
  if (raw.includes('TimeoutError') || raw.includes('aborted')) {
    return {
      status: 504,
      title: 'Processing Took Longer Than Expected',
      message: 'The local model needed extra time on a large document.',
      hint: 'Try processing fewer pages at once or switching to a faster local model.',
    };
  }

  return {
    status: 500,
    title: 'Unable to Complete Action',
    message: raw || 'Something interrupted local processing.',
    hint: 'Check that your PDF is readable and your local Ollama model is active.',
  };
}
