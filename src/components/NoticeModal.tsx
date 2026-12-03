import React from 'react';
import { BookOpen, Cpu, X } from 'lucide-react';
import type { FriendlyNotice } from '../types/research.ts';

interface NoticeModalProps {
  notice: FriendlyNotice | null;
  onClose: () => void;
  onOpenOllamaSettings: () => void;
}

export const NoticeModal: React.FC<NoticeModalProps> = ({
  notice,
  onClose,
  onOpenOllamaSettings,
}) => {
  if (!notice) return null;

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="notice-modal-title"
      className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-[#1C1917]/35 backdrop-blur-xs"
      onClick={onClose}
    >
      <div
        className="w-full max-w-md rounded-xl border border-[#E4DEC9] bg-[#FBF9F5] shadow-xl overflow-hidden"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="px-6 py-4 border-b border-[#E4DEC9] bg-[#F3EFE6]/70 flex items-center justify-between gap-4">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-[#1E3A8A]/10 text-[#1E3A8A] flex items-center justify-center shrink-0">
              {notice.actionType === 'ollama_settings' ? (
                <Cpu className="w-4 h-4" />
              ) : (
                <BookOpen className="w-4 h-4" />
              )}
            </div>
            <h2
              id="notice-modal-title"
              className="text-base font-semibold text-[#1C1917]"
              style={{ fontFamily: 'var(--font-display)' }}
            >
              {notice.title}
            </h2>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close notice"
            className="p-1.5 rounded-md text-[#57534E] hover:text-[#1C1917] hover:bg-[#E4DEC9]/50 transition-colors cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="p-6 space-y-4">
          <p className="text-sm text-[#292524] leading-relaxed">
            {notice.message}
          </p>

          {notice.hint && (
            <div className="rounded-lg border border-[#E4DEC9] bg-white p-3.5 text-xs text-[#57534E] leading-relaxed">
              <span className="font-semibold text-[#1C1917]">Tip: </span>
              {notice.hint}
            </div>
          )}

          <div className="pt-2 flex flex-wrap items-center justify-end gap-2.5">
            {notice.actionType === 'ollama_settings' && (
              <button
                type="button"
                onClick={() => {
                  onClose();
                  onOpenOllamaSettings();
                }}
                className="min-h-[40px] px-4 py-2 text-xs font-medium rounded-md border border-[#1E3A8A] text-[#1E3A8A] bg-white hover:bg-[#1E3A8A] hover:text-white transition-colors cursor-pointer"
              >
                Open Ollama Settings
              </button>
            )}
            <button
              type="button"
              onClick={onClose}
              className="min-h-[40px] px-4 py-2 text-xs font-medium rounded-md bg-[#1C1917] text-white hover:bg-[#292524] transition-colors cursor-pointer"
            >
              Understood
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
