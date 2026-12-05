import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/utils/date_helper.dart';
import 'package:days_together/features/chat/love_chat_controller.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/core/models/scrapbook_ref.dart';

/// Dashboard row for the couple chat: the latest message and when it came.
class LoveChatBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const LoveChatBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final messages = ref.watch(loveChatControllerProvider).messages;
        final latest = messages.firstOrNull;
        final partnerName = ref.watch(profileControllerProvider).partnerName;

        String detail = 'Send a note or a love tap';
        String? meta;
        if (latest != null) {
          var content = latest.content;
          if (ScrapbookRef.fromChatPayload(content) != null ||
              content.trim().startsWith('{')) {
            content = 'Shared a scrapbook page';
          }
          // Incoming messages carry a generic 'Partner' sender name; the
          // profile has the real one.
          final who = latest.senderId == 'you'
              ? 'You'
              : (partnerName == null || partnerName.trim().isEmpty)
              ? latest.senderName
              : partnerName.trim();
          detail = '$who: $content';
          meta = DateHelper.formatRelativeTimeShort(latest.createdAt);
        }

        return DashboardRow(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Chat',
          detail: detail,
          meta: meta,
          theme: theme,
          onTap: () => context.push(Routes.chat),
        );
      },
    );
  }
}
