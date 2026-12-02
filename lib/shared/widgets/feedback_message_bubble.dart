import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../features/feedback/feedback_model.dart';

class FeedbackMessageBubble extends StatelessWidget {
  final FeedbackMessage message;
  const FeedbackMessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final date = message.createdAt;
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${two(date.day)}/${two(date.month)}/${date.year} · '
        '${two(date.hour)}:${two(date.minute)}';
    const foreground = AppColors.textDark;
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(widthFactor: 1, child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          border: Border.all(color: AppColors.borderSubtle),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${message.authorName} · ${message.roleLabel}',
            style: TextStyle(color: AppColors.primaryGuinda,
              fontWeight: FontWeight.w800, fontSize: 12)),
          const SizedBox(height: 6),
          SelectableText(message.comment, style: TextStyle(color: foreground, height: 1.4)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: Text(stamp,
            style: TextStyle(fontSize: 11, color: AppColors.textMuted))),
        ]),
      )),
    );
  }
}
