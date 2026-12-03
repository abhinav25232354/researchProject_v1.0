import React, { useEffect, useState } from 'react';
import { Cpu, RefreshCw, CheckCircle2, X, Loader2 } from 'lucide-react';
import type { OllamaStatus } from '../types/research.ts';
import { fetchOllamaStatus } from '../utils/api.ts';

interface OllamaSettingsModalProps {
  open: boolean;
  currentUrl: string;
  currentModel: string;
  onClose: () => void;
  onSave: (url: string, model: string) => void;
}

export const OllamaSettingsModal: React.FC<OllamaSettingsModalProps> = ({
  open,
  currentUrl,
  currentModel,
  onClose,
  onSave,
}) => {
  const [urlInput, setUrlInput] = useState(currentUrl);
  const [selectedModel, setSelectedModel] = useState(currentModel);
  const [status, setStatus] = useState<OllamaStatus | null>(null);
  const [checking, setChecking] = useState(false);

  const checkConnection = async (targetUrl: string) => {
    setChecking(true);
    try {
      const res = await fetchOllamaStatus(targetUrl);
      setStatus(res);
      if (!selectedModel && res.activeModel) {
        setSelectedModel(res.activeModel);
      }
    } finally {
      setChecking(false);
    }
  };

  useEffect(() => {
    if (open) {
      setUrlInput(currentUrl);
      setSelectedModel(currentModel);
      void checkConnection(currentUrl);
    }
  }, [open, currentUrl, currentModel]);

  if (!open) return null;

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="ollama-settings-title"
      className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-[#1C1917]/35 backdrop-blur-xs"
      onClick={onClose}
    >
      <div
        className="w-full max-w-lg rounded-xl border border-[#E4DEC9] bg-[#FBF9F5] shadow-xl overflow-hidden"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="px-6 py-4 border-b border-[#E4DEC9] bg-[#F3EFE6]/70 flex items-center justify-between gap-4">
          <div className="flex items-center gap-2.5">
            <Cpu className="w-4 h-4 text-[#1E3A8A]" />
            <h2
              id="ollama-settings-title"
              className="text-base font-semibold text-[#1C1917]"
              style={{ fontFamily: 'var(--font-display)' }}
            >
              Offline Ollama Engine
            </h2>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close Ollama settings"
            className="p-1.5 rounded-md text-[#57534E] hover:text-[#1C1917] hover:bg-[#E4DEC9]/50 cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="p-6 space-y-5">
          <div className="space-y-1.5">
            <label
              htmlFor="ollama-url-input"
              className="block text-xs font-semibold text-[#1C1917]"
            >
              Local Ollama Server Address
            </label>
            <div className="flex items-center gap-2">
              <input
                id="ollama-url-input"
                type="text"
                value={urlInput}
                onChange={(e) => setUrlInput(e.target.value)}
                placeholder="http://127.0.0.1:11434"
                className="flex-1 px-3 py-2 text-xs font-mono rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] focus:outline-none focus:border-[#1E3A8A]"
              />
              <button
                type="button"
                disabled={checking}
                onClick={() => void checkConnection(urlInput)}
                className="min-h-[38px] inline-flex items-center gap-1.5 px-3 py-2 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] hover:border-[#1E3A8A] cursor-pointer whitespace-nowrap"
              >
                {checking ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <RefreshCw className="w-3.5 h-3.5" />
                )}
                <span>Check</span>
              </button>
            </div>
          </div>

          {status && (
            <div className="rounded-lg border border-[#E4DEC9] bg-white p-4 space-y-2 text-xs">
              <div className="flex items-center gap-2 font-medium text-[#1C1917]">
                <CheckCircle2
                  className={`w-4 h-4 ${
                    status.connected ? 'text-[#14532D]' : 'text-[#57534E]'
                  }`}
                />
                <span>
                  {status.connected
                    ? `Connected · ${status.models.length} local model(s) ready`
                    : 'Ollama not currently detected at this address'}
                </span>
              </div>
              {status.hint && (
                <p className="text-[#57534E] leading-relaxed">{status.hint}</p>
              )}
            </div>
          )}

          <div className="space-y-1.5">
            <label
              htmlFor="ollama-model-select"
              className="block text-xs font-semibold text-[#1C1917]"
            >
              Active Local Model
            </label>
            {status && status.models.length > 0 ? (
              <select
                id="ollama-model-select"
                value={selectedModel || status.activeModel}
                onChange={(e) => setSelectedModel(e.target.value)}
                className="w-full px-3 py-2 text-xs font-mono rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] focus:outline-none focus:border-[#1E3A8A]"
              >
                {status.models.map((m) => (
                  <option key={m} value={m}>
                    {m}
                  </option>
                ))}
              </select>
            ) : (
              <input
                id="ollama-model-select"
                type="text"
                value={selectedModel}
                onChange={(e) => setSelectedModel(e.target.value)}
                placeholder="llama3.2 (or auto-detect on connect)"
                className="w-full px-3 py-2 text-xs font-mono rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] focus:outline-none focus:border-[#1E3A8A]"
              />
            )}
          </div>

          <div className="pt-2 flex items-center justify-end gap-2.5">
            <button
              type="button"
              onClick={onClose}
              className="min-h-[40px] px-4 py-2 text-xs font-medium rounded-md border border-[#E4DEC9] bg-white text-[#1C1917] cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              onClick={() => {
                onSave(
                  urlInput.trim() || 'http://127.0.0.1:11434',
                  selectedModel.trim()
                );
                onClose();
              }}
              className="min-h-[40px] px-4 py-2 text-xs font-medium rounded-md bg-[#1E3A8A] text-white hover:bg-[#172D6B] cursor-pointer"
            >
              Save Local Settings
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
