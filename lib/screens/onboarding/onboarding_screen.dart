import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onComplete,
  });

  static const completedKey = 'has_completed_onboarding';

  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _isCompleting = false;

  static const List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      title: 'Create & Share Your Digital Card',
      body:
          'Build a polished profile with your photo, company, links, phone, email, and QR code. Share it instantly anywhere.',
      imagePath: 'assets/images/onboarding/digital-card.png',
    ),
    _OnboardingPageData(
      title: 'Capture Contacts in Seconds',
      body:
          'Scan paper business cards, event badges, or QR codes and turn them into saved contacts.',
      imagePath: 'assets/images/onboarding/scan-capture.png',
    ),
    _OnboardingPageData(
      title: 'Never Miss a Follow-Up',
      body:
          'Organize contacts, track high-priority leads, add reminders, export contacts, and follow up smarter.',
      imagePath: 'assets/images/onboarding/leads-follow-up.png',
    ),
  ];

  bool get _isLastPage => _pageIndex == _pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handlePrimaryAction() async {
    if (_isCompleting) {
      return;
    }

    if (!_isLastPage) {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    setState(() => _isCompleting = true);
    await widget.onComplete();
    if (mounted) {
      setState(() => _isCompleting = false);
    }
  }

  Future<void> _skip() async {
    if (_isCompleting) {
      return;
    }
    setState(() => _isCompleting = true);
    await widget.onComplete();
    if (mounted) {
      setState(() => _isCompleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textStrong = AppTheme.textStrong(context);
    final textSoft = AppTheme.textSoft(context);
    final compact = MediaQuery.sizeOf(context).height < 720;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: -110,
            child: _Glow(size: 300, color: AppTheme.glowPrimary(context)),
          ),
          Positioned(
            bottom: -130,
            right: -120,
            child: _Glow(size: 320, color: AppTheme.glowSecondary(context)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isCompleting ? null : _skip,
                      child: const Text('Skip'),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (index) =>
                          setState(() => _pageIndex = index),
                      itemCount: _pages.length,
                      itemBuilder: (context, index) {
                        final page = _pages[index];
                        return _OnboardingPage(
                          data: page,
                          compact: compact,
                          textStrong: textStrong,
                          textSoft: textSoft,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  _PageIndicators(
                    count: _pages.length,
                    activeIndex: _pageIndex,
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isCompleting ? null : _handlePrimaryAction,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: _isCompleting
                            ? const SizedBox(
                                key: ValueKey('loading'),
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _isLastPage ? 'Get Started' : 'Next',
                                key: ValueKey(_isLastPage),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.data,
    required this.compact,
    required this.textStrong,
    required this.textSoft,
  });

  final _OnboardingPageData data;
  final bool compact;
  final Color textStrong;
  final Color textSoft;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageHeight = (constraints.maxHeight * (compact ? 0.48 : 0.54))
            .clamp(250.0, 430.0);

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: imageHeight,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.panel(context),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppTheme.outline(context)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(
                      AppTheme.isDark(context) ? 0.18 : 0.07,
                    ),
                    blurRadius: 30,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Image.asset(
                data.imagePath,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(height: compact ? 24 : 34),
            Text(
              data.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textStrong,
                fontSize: compact ? 27 : 31,
                fontWeight: FontWeight.w900,
                height: 1.08,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Text(
                data.body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textSoft,
                  fontSize: compact ? 14.5 : 16,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PageIndicators extends StatelessWidget {
  const _PageIndicators({
    required this.count,
    required this.activeIndex,
  });

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = activeIndex == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: isActive ? 26 : 8,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.primary
                : AppTheme.textSoft(context).withOpacity(0.28),
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: size,
              spreadRadius: size * 0.35,
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.title,
    required this.body,
    required this.imagePath,
  });

  final String title;
  final String body;
  final String imagePath;
}
