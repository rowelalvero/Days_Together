import 'dart:math';

import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_controller.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/topic_cards/domain/entities/topic_card_model.dart';
import 'package:days_together/features/topic_cards/topic_cards_controller.dart';

/// The revealed side of the interactive topic card -- the question itself,
/// a delete action for custom cards, and share/favorite controls. Extracted
/// from [TopicCardsScreen]'s `_buildCardBack` (Migration audit item 6).
///
/// The `Transform(..rotateY(pi))` at the root un-mirrors this content: the
/// parent flip animation rotates the whole card past 180 degrees to reveal
/// this side, which would otherwise read backwards.
class TopicCardBack extends ConsumerWidget {
  const TopicCardBack({
    super.key,
    required this.theme,
    required this.card,
    required this.notifier,
  });

  final LoveStoryTheme theme;
  final TopicCard card;
  final TopicCardsController notifier;

  /// Deletes the card -- or, when [askAuthorName] is set (the partner wrote
  /// it), asks them to: only a card's author deletes it.
  void _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String? askAuthorName,
  ) {
    final author = askAuthorName;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.backgroundColor,
        title: Text(
          author == null ? 'Delete Card?' : 'Ask $author to delete it?',
          style: AppTypography.title(
            fontWeight: FontWeight.w600,
            color: theme.textColor,
          ),
        ),
        content: Text(
          author == null
              ? 'Are you sure you want to delete this custom topic card?'
              : '$author wrote this card, so it’s deleted only once they approve.',
          style: AppTypography.body(
            color: theme.textColor.withValues(alpha: 0.8),
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          TextButton(
            child: Text(
              author == null ? 'Delete' : 'Ask',
              style: AppTypography.button(color: theme.errorTextColor),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (author == null) {
                notifier.deleteCard(card.id);
                return;
              }
              final messenger = ScaffoldMessenger.of(context);
              final result = await ref
                  .read(deletionRequestsControllerProvider.notifier)
                  .request(DeletableKind.topicCard, card.id);
              messenger.showSnackBar(
                SnackBar(content: Text(result.message(author))),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final askAuthorName =
        card.isPartners(ref.watch(sessionControllerProvider).userId)
        ? ref.watch(profileControllerProvider).partnerName ?? 'Your partner'
        : null;
    return Transform(
      // We flip Y axis of the content so it reads correctly when Y-rotated 180 degrees
      transform: Matrix4.identity()..rotateY(pi),
      alignment: Alignment.center,
      child: Container(
        width: 300,
        height: 400,
        decoration: BoxDecoration(
          color: theme.backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFD4AF37), // elegant gold border
            width: 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.accentColor.withValues(alpha: 0.1),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Row: Category label & Delete (if custom)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.accentColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.accentColor.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        card.category,
                        style: AppTypography.caption(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.accentTextColor,
                        ),
                      ),
                    ),
                    if (card.isCustom)
                      // Default IconButton constraints keep the 48dp minimum
                      // tap target; the icon itself stays 20px.
                      IconButton(
                        tooltip: askAuthorName == null
                            ? 'Delete card'
                            : 'Ask to delete card',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: theme.semantic.error,
                          size: 20,
                        ),
                        onPressed: () =>
                            _confirmDelete(context, ref, askAuthorName),
                      ),
                  ],
                ),
                const Spacer(),

                // Question Text
                Text(
                  card.question,
                  textAlign: TextAlign.center,
                  style: AppTypography.heading(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                    height: 1.4,
                  ),
                ),
                const Spacer(),

                // Bottom Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Share Button
                    IconButton(
                      tooltip: 'Share topic',
                      icon: Icon(
                        Icons.share_outlined,
                        color: theme.textColor.withValues(alpha: 0.6),
                      ),
                      onPressed: () {
                        Share.share(
                          'Here is a relationship topic for us: "${card.question}" 💕',
                          subject: 'Deep Connection Topic',
                        );
                      },
                    ),

                    // Like/Favorite Toggle Button
                    IconButton(
                      tooltip: card.isLiked
                          ? 'Remove from favorites'
                          : 'Add to favorites',
                      icon: Icon(
                        card.isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: card.isLiked
                            ? theme.accentColor
                            : theme.textColor.withValues(alpha: 0.6),
                      ),
                      onPressed: () {
                        notifier.toggleLikeCard(card.id);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
