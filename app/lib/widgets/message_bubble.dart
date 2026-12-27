import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/message.dart';

/// Gaya Editorial Q&A (tanpa balon chat kiri/kanan seperti aplikasi chat klasik).
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String? streamingStatus;
  final VoidCallback? onRetry;

  const MessageBubble({
    super.key,
    required this.message,
    this.streamingStatus,
    this.onRetry,
  });

  void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Jawaban disalin ke clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        backgroundColor: AppTheme.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppTheme.border),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final timeLabel = DateFormat('HH:mm').format(message.createdAt.toLocal());

    if (isUser) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 18, bottom: 8),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 24,
              margin: const EdgeInsets.only(right: 12, top: 2),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'ANDA',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppTheme.accentCyan,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    message.content,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Assistant editorial reading column
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 18),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppTheme.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: message.isError
                      ? const Color(0xFFEF4444).withOpacity(0.15)
                      : AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: message.isError
                        ? const Color(0xFFF87171).withOpacity(0.4)
                        : AppTheme.primary.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      message.isError
                          ? Icons.error_outline_rounded
                          : Icons.auto_awesome_rounded,
                      size: 13,
                      color: message.isError
                          ? const Color(0xFFFCA5A5)
                          : AppTheme.accentCyan,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      message.isError ? 'KENDALA' : 'JAWABAN AI',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: message.isError
                            ? const Color(0xFFFCA5A5)
                            : AppTheme.accentCyan,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                timeLabel,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF6B7280),
                ),
              ),
              const Spacer(),
              if (message.content.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _copy(context, message.content),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: const Text('Salin'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textMuted,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (message.content.isEmpty && streamingStatus != null)
            Row(
              children: [
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.accentCyan,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  streamingStatus!,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            )
          else
            MarkdownBody(
              data: message.content,
              selectable: true,
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                p: const TextStyle(
                  color: Color(0xFFE5E7EB),
                  fontSize: 15,
                  height: 1.65,
                ),
                h1: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
                h2: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                h3: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                listBullet: const TextStyle(color: AppTheme.accentCyan),
                strong: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                blockquoteDecoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(
                    left: BorderSide(color: AppTheme.accentCyan, width: 3),
                  ),
                ),
                code: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  backgroundColor: Color(0xFF0E1320),
                  color: AppTheme.accentCyan,
                ),
                codeblockPadding: const EdgeInsets.all(14),
                codeblockDecoration: BoxDecoration(
                  color: const Color(0xFF0E1320),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
              ),
            ),
          if (message.isError && message.retryable && onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba Lagi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.accentCyan,
                side: BorderSide(color: AppTheme.accentCyan.withOpacity(0.5)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
