import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kural_controller.dart';
import 'kural_theme.dart';
import 'quote.dart';
import 'sheets.dart';

class QuoteCard extends StatelessWidget {
  const QuoteCard({
    super.key,
    required this.quote,
    required this.controller,
    this.featured = false,
    this.onShare,
    this.onDetails,
  });

  final Quote quote;
  final KuralController controller;
  final bool featured;
  final VoidCallback? onShare;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final saved = controller.isFavorite(quote);
    return Container(
      decoration: BoxDecoration(
        gradient: featured
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1E4453),
                  Color(0xFF17283F),
                  Color(0xFF24334B),
                ],
              )
            : null,
        color: featured ? null : KuralColors.surface,
        border: Border.all(
          color: featured ? const Color(0xFF416A76) : KuralColors.line,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: EdgeInsets.all(featured ? 20 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: KuralColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Text(
                    (quote.reference.isEmpty ? quote.category : quote.reference)
                        .toUpperCase(),
                    style: const TextStyle(
                      color: KuralColors.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const Spacer(),
                if (quote.pro)
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: KuralColors.accent,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              quote.tamil,
              style: TextStyle(
                fontFamily: 'NotoSansTamil',
                // Four-line verses wrap badly at the size of a couplet.
                fontSize: quote.tamil.split('\n').length >= 4
                    ? 15
                    : featured
                    ? 21
                    : 18,
                fontWeight: FontWeight.w600,
                height: 1.42,
                color: KuralColors.text,
              ),
            ),
            if (quote.english.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                quote.english,
                style: TextStyle(
                  fontSize: featured ? 13 : 12,
                  height: 1.45,
                  color: KuralColors.muted,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              quote.source,
              style: const TextStyle(color: KuralColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            const Divider(color: KuralColors.line, height: 1),
            const SizedBox(height: 8),
            // The actions wrap rather than overflow on narrow screens and
            // with large text.
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      _Action(
                        icon: saved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: saved ? 'Saved' : 'Favorite',
                        onTap: () => controller.toggleFavorite(quote),
                      ),
                      _Action(
                        icon: Icons.ios_share_rounded,
                        label: 'Share',
                        onTap: onShare,
                      ),
                      _Action(
                        icon: Icons.copy_rounded,
                        label: 'Copy',
                        onTap: () async {
                          await Clipboard.setData(
                            ClipboardData(text: quote.asText),
                          );
                          if (context.mounted) toast(context, 'Quote copied');
                        },
                      ),
                    ],
                  ),
                ),
                if (onDetails != null)
                  IconButton(
                    tooltip: 'Quote details',
                    onPressed: onDetails,
                    icon: const Icon(Icons.more_horiz_rounded, size: 20),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(
      foregroundColor: KuralColors.muted,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 42),
      visualDensity: VisualDensity.compact,
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 17),
    label: Text(label, style: const TextStyle(fontSize: 11)),
  );
}

IconData moodIcon(String mood) => switch (mood) {
  'sad' => Icons.sentiment_dissatisfied_outlined,
  'focus' => Icons.local_fire_department_outlined,
  'calm' => Icons.spa_outlined,
  'anxious' => Icons.psychology_alt_outlined,
  'angry' => Icons.bolt_outlined,
  _ => Icons.auto_awesome_outlined,
};
