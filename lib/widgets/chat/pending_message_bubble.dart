import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/theme/app_text_styles.dart';
import 'package:roost_app/utils/pending_send_queue.dart';

/// An outgoing text message the server has not confirmed yet.
///
/// Looks like the user's own [MessageBubble] but shows "Sending…" while the
/// request is in flight, and the reason plus Retry and Delete once it fails.
class PendingMessageBubble extends StatelessWidget {
  const PendingMessageBubble({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onDiscard,
  });

  final PendingMessage message;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final failed = message.status == PendingStatus.failed;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: failed ? 0.6 : 0.85),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Text(
                  message.text,
                  style: AppTextStyles.body.copyWith(color: AppColors.black),
                ),
              ),
              const SizedBox(height: 4),
              if (failed) ...[
                Text(
                  message.error ?? 'Not sent',
                  textAlign: TextAlign.end,
                  style: AppTextStyles.meta.copyWith(
                    fontSize: 11,
                    color: AppColors.destructive,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(onPressed: onRetry, child: const Text('Retry')),
                    TextButton(onPressed: onDiscard, child: const Text('Delete')),
                  ],
                ),
              ] else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: AppColors.grey500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sending…',
                      style: AppTextStyles.meta.copyWith(fontSize: 11),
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
