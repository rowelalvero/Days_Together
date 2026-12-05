import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_controller.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/love_studio/domain/entities/time_capsule_model.dart';
import 'package:days_together/features/love_studio/presentation/dialogs/capsule_detail_dialog.dart';
import 'package:days_together/features/love_studio/presentation/widgets/time_capsule_card.dart';
import 'package:days_together/features/love_studio/time_capsule_controller.dart';
import 'package:days_together/features/love_studio/time_capsule_state.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';

/// The ready/sealed/opened capsule sections on [TimeCapsuleScreen].
/// Extracted from its `_buildCapsuleLists`/`_buildSectionHeader`
/// (Migration audit item 6).
class TimeCapsuleLists extends ConsumerWidget {
  const TimeCapsuleLists({
    super.key,
    required this.state,
    required this.notifier,
    required this.theme,
  });

  final TimeCapsuleState state;
  final TimeCapsuleController notifier;
  final LoveStoryTheme theme;

  void _openCapsule(BuildContext context, TimeCapsule capsule) {
    if (!capsule.isOpened && capsule.canOpen) {
      notifier.openCapsule(capsule.id);
    }
    showDialog(
      context: context,
      builder: (ctx) => CapsuleDetailDialog(capsule: capsule, theme: theme),
    );
  }

  /// One capsule's card. Only its author deletes a capsule; the partner's
  /// Delete asks them to instead.
  Widget _card(
    BuildContext context,
    WidgetRef ref,
    TimeCapsule c, {
    required bool isOpenable,
    required String? userId,
    required String partnerName,
  }) {
    final askAuthor = c.isPartners(userId) ? partnerName : null;
    return TimeCapsuleCard(
      capsule: c,
      theme: theme,
      isOpenable: isOpenable,
      onOpen: () => _openCapsule(context, c),
      askAuthorName: askAuthor,
      onDelete: askAuthor == null
          ? () => notifier.deleteCapsule(c.id)
          : () async {
              final result = await ref
                  .read(deletionRequestsControllerProvider.notifier)
                  .request(DeletableKind.timeCapsule, c.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(result.message(partnerName))),
              );
            },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(sessionControllerProvider).userId;
    final partnerName =
        ref.watch(profileControllerProvider).partnerName ?? 'Your partner';
    Widget card(TimeCapsule c, {bool isOpenable = false}) => _card(
      context,
      ref,
      c,
      isOpenable: isOpenable,
      userId: userId,
      partnerName: partnerName,
    );
    final openable = state.openableCapsules;
    final locked = state.lockedCapsules;
    final opened = state.openedCapsules;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 96),
      children: [
        if (openable.isNotEmpty) ...[
          _SectionHeader(title: 'Ready to open', theme: theme),
          const SizedBox(height: 8),
          ...openable.map((c) => card(c, isOpenable: true)),
          const SizedBox(height: 20),
        ],
        if (locked.isNotEmpty) ...[
          _SectionHeader(title: 'Sealed', theme: theme),
          const SizedBox(height: 8),
          ...locked.map(card),
          const SizedBox(height: 20),
        ],
        if (opened.isNotEmpty) ...[
          _SectionHeader(title: 'Opened', theme: theme),
          const SizedBox(height: 8),
          ...opened.map(card),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.theme});

  final String title;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTypography.heading(
        fontSize: 16,
        color: theme.textColor.withValues(alpha: 0.7),
      ),
    );
  }
}
