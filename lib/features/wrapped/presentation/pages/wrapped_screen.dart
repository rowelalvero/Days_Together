import 'package:days_together/core/ui/material.dart';
import 'package:flutter/services.dart';
import 'package:days_together/features/wrapped/domain/wrapped_data.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_welcome.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_days.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_growth.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_memories.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_notes.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_bucket.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_mood.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_calendar.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_capsule.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_stats.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_milestones.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_featured_memory.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_letter.dart';
import 'package:days_together/features/wrapped/presentation/pages/wrapped_page_finale.dart';
import 'package:days_together/features/wrapped/presentation/widgets/wrapped_progress_bar.dart';
import 'package:days_together/features/wrapped/presentation/widgets/wrapped_nav_overlay.dart';
import 'package:days_together/features/wrapped/presentation/widgets/wrapped_cinematic_bg.dart';

/// The main Wrapped story experience.
/// Accepts a pre-computed [WrappedData] snapshot.
/// Displays 14 pages in a full-screen PageView with progress bar and nav overlay.
class WrappedScreen extends StatefulWidget {
  final WrappedData data;

  const WrappedScreen({super.key, required this.data});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> {
  late PageController _pageController;
  int _currentPage = 0;
  static const int _totalPages = 14;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _goNext() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goPrevious() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  void _replay() {
    _pageController.jumpToPage(0);
  }

  void _skip() {
    Navigator.of(context).pop();
  }

  List<Widget> _buildPages() => [
    WrappedPageWelcome(data: widget.data),
    WrappedPageDays(data: widget.data),
    WrappedPageGrowth(data: widget.data),
    WrappedPageMemories(data: widget.data),
    WrappedPageNotes(data: widget.data),
    WrappedPageBucket(data: widget.data),
    WrappedPageMood(data: widget.data),
    WrappedPageCalendar(data: widget.data),
    WrappedPageCapsule(data: widget.data),
    WrappedPageStats(data: widget.data),
    WrappedPageMilestones(data: widget.data),
    WrappedPageFeaturedMemory(data: widget.data),
    WrappedPageLetter(data: widget.data),
    WrappedPageFinale(data: widget.data, onReplay: _replay),
  ];

  @override
  Widget build(BuildContext context) {
    final gradient = WrappedGradients
        .all[_currentPage.clamp(0, WrappedGradients.all.length - 1)];

    return Scaffold(
      backgroundColor: Colors.black,
      body: WrappedCinematicBg(
        colors: gradient,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // PageView
            PageView(
              controller: _pageController,
              onPageChanged: (i) => setState(() => _currentPage = i),
              children: _buildPages(),
            ),
            // Nav overlay (tap zones + skip button)
            WrappedNavOverlay(
              onNext: _goNext,
              onPrevious: _goPrevious,
              onSkip: _skip,
              isLastPage: _currentPage == _totalPages - 1,
            ),
            // Progress bar + close button at top
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 16,
              right: 16,
              child: Column(
                children: [
                  WrappedProgressBar(
                    totalPages: _totalPages,
                    currentPage: _currentPage,
                    onNext: _goNext,
                    onPrevious: _goPrevious,
                  ),
                ],
              ),
            ),
            // Close (X) button
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              right: 16,
              // An IconButton (was a bare 36px GestureDetector): labeled for
              // screen readers via the tooltip, 48dp tap target, same look.
              child: IconButton(
                tooltip: 'Close Wrapped',
                onPressed: _skip,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  fixedSize: const Size.square(36),
                  minimumSize: const Size.square(36),
                ),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white54,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
