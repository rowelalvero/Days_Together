import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/features/relationship/presentation/license/painters/watermark_painter.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// Shown when no relationship license exists yet, offering to create one.
/// Extracted out of
/// `RelationshipLicenseScreenState._buildFirstTimeWelcomeScreen`
/// (Migration Phase 8).
class FirstTimeLicenseWelcomeScreen extends ConsumerWidget {
  const FirstTimeLicenseWelcomeScreen({
    super.key,
    required this.theme,
    required this.onCreatePressed,
  });

  final LoveStoryTheme theme;
  final VoidCallback onCreatePressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Relationship License',
          style: AppTypography.cormorant(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: theme.textColor,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: theme.textColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: ref.watch(themeControllerProvider).currentGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 280,
                    height: 176,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.accentColor.withValues(alpha: 0.3),
                        width: 2.0,
                        style: BorderStyle.solid,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: theme.accentColor.withValues(alpha: 0.1),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: CustomPaint(painter: WatermarkPainter()),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.favorite_rounded,
                                size: 48,
                                color: theme.accentColor.withValues(alpha: 0.8),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Official love license',
                                style: AppTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  // License gold, deepened where it falls short of 4.5:1
                                  // (1.9:1 on Keepsake Paper).
                                  color: theme.readableText(
                                    const Color(0xFFD4AF37),
                                  ),
                                ).copyWith(letterSpacing: 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    'No License Found',
                    style: AppTypography.heading(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Fill in your details, sign it together, and get a license card you can print or share.',
                      textAlign: TextAlign.center,
                      style: AppTypography.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: theme.secondaryTextColor,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: onCreatePressed,
                      icon: const Icon(Icons.add_card_rounded, size: 22),
                      label: Text(
                        'Create License ID',
                        style: AppTypography.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.accentColor,
                        foregroundColor: theme.onAccentColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
