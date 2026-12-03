import 'package:flutter/material.dart';
import '../models/research_models.dart';
import '../theme/editorial_theme.dart';

class NoticeDialog extends StatelessWidget {
  final FriendlyNotice notice;
  final VoidCallback? onOpenSettings;

  const NoticeDialog({
    super.key,
    required this.notice,
    this.onOpenSettings,
  });

  static Future<void> show(
    BuildContext context, {
    required FriendlyNotice notice,
    VoidCallback? onOpenSettings,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => NoticeDialog(
        notice: notice,
        onOpenSettings: onOpenSettings,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: EditorialColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: EditorialColors.hairline),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: EditorialColors.limestone,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: EditorialColors.hairline),
                    ),
                    child: const Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: EditorialColors.lapis,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notice.title,
                          style: EditorialTheme.displayStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          notice.message,
                          style: const TextStyle(
                            fontSize: 14,
                            color: EditorialColors.inkMuted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (notice.hint != null && notice.hint!.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: EditorialColors.paper,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: EditorialColors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'HELPFUL TIP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: EditorialColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notice.hint!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: EditorialColors.ink,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (onOpenSettings != null && notice.isModelIssue)
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onOpenSettings!.call();
                      },
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text('Local Ollama Settings'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        foregroundColor: EditorialColors.lapis,
                        side: const BorderSide(color: EditorialColors.lapis),
                      ),
                    ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(110, 42),
                      backgroundColor: EditorialColors.ink,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Understood'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
