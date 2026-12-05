import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_controller.dart';
import 'package:days_together/features/deletion_requests/domain/entities/deletion_request.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// Requests to delete something one partner created, made by the other.
/// The author approves (the item is deleted for both) or declines; the
/// requester can withdraw a pending request or dismiss a declined one.
class DeletionRequestsScreen extends ConsumerWidget {
  const DeletionRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final theme = themeState.currentLoveTheme;
    final state = ref.watch(deletionRequestsControllerProvider);
    final userId = ref.watch(sessionControllerProvider).userId;
    final partnerName =
        ref.watch(profileControllerProvider).partnerName ?? 'Your partner';

    final incoming = state.incoming(userId);
    final outgoing = state.outgoing(userId);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: themeState.currentGradient),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: theme.textColor,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        'Deletion requests',
                        style: AppTypography.heading(
                          fontSize: 24,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : incoming.isEmpty && outgoing.isEmpty
                    ? _Empty(theme: theme, partnerName: partnerName)
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                        children: [
                          if (incoming.isNotEmpty) ...[
                            _SectionLabel('Waiting for you', theme: theme),
                            for (final request in incoming)
                              _RequestCard(
                                request: request,
                                theme: theme,
                                line:
                                    '$partnerName asked to delete your ${request.kind.noun}',
                                actions: [
                                  _Action(
                                    label: 'Keep',
                                    onPressed: () => _answer(
                                      context,
                                      ref,
                                      request,
                                      approve: false,
                                    ),
                                    theme: theme,
                                  ),
                                  _Action(
                                    label: 'Delete',
                                    destructive: true,
                                    onPressed: () => _answer(
                                      context,
                                      ref,
                                      request,
                                      approve: true,
                                    ),
                                    theme: theme,
                                  ),
                                ],
                              ),
                            const SizedBox(height: 24),
                          ],
                          if (outgoing.isNotEmpty) ...[
                            _SectionLabel('You asked', theme: theme),
                            for (final request in outgoing)
                              _RequestCard(
                                request: request,
                                theme: theme,
                                line: request.isDeclined
                                    ? '$partnerName kept this ${request.kind.noun}'
                                    : 'Waiting for $partnerName',
                                actions: [
                                  _Action(
                                    label: request.isDeclined
                                        ? 'Dismiss'
                                        : 'Withdraw',
                                    onPressed: () => ref
                                        .read(
                                          deletionRequestsControllerProvider
                                              .notifier,
                                        )
                                        .withdraw(request),
                                    theme: theme,
                                  ),
                                ],
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    DeletionRequest request, {
    required bool approve,
  }) async {
    final ok = await ref
        .read(deletionRequestsControllerProvider.notifier)
        .answer(request, approve: approve);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't answer the request. Try again."),
        ),
      );
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.theme});

  final String text;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: AppTypography.body(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: theme.secondaryTextColor,
      ),
    ),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.theme,
    required this.line,
    required this.actions,
  });

  final DeletionRequest request;
  final LoveStoryTheme theme;
  final String line;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassContainer(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.itemLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              line,
              style: AppTypography.body(
                fontSize: 13,
                color: theme.secondaryTextColor,
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.onPressed,
    required this.theme,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onPressed;
  final LoveStoryTheme theme;
  final bool destructive;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: destructive ? theme.errorTextColor : theme.textColor,
    ),
    child: Text(label),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.theme, required this.partnerName});

  final LoveStoryTheme theme;
  final String partnerName;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Text(
        'Nothing waiting. To remove something $partnerName added, swipe it '
        'or open it and choose Ask to delete.',
        textAlign: TextAlign.center,
        style: AppTypography.body(color: theme.secondaryTextColor),
      ),
    ),
  );
}
