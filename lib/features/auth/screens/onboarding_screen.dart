import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  final _pages = [
    const _OnboardingPage(
      emoji: '🗺️',
      title: 'Discover Your City',
      description: 'Find the best restaurants, cafes, lounges, salons and more around you — all in one place.',
      color: Color(0xFF1DB954),
    ),
    const _OnboardingPage(
      emoji: '🎉',
      title: 'Never Miss an Event',
      description: 'Stay up to date with concerts, exhibitions, sports, community events and more happening near you.',
      color: Color(0xFFFF6B35),
    ),
    const _OnboardingPage(
      emoji: '⭐',
      title: 'Share Your Experience',
      description: 'Write reviews, upload photos, and help your community discover the best spots in town.',
      color: Color(0xFF6C63FF),
    ),
    const _OnboardingPage(
      emoji: '🏪',
      title: 'Own a Business?',
      description: 'List your business for free and reach thousands of customers looking for exactly what you offer.',
      color: Color(0xFF00B4D8),
    ),
  ];

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    // Land guests straight in the app — they can browse freely and are only
    // asked to sign in when they take a personal action.
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _pages.length - 1;
    return Scaffold(
      body: Stack(children: [
        // Pages
        PageView.builder(
          controller: _controller,
          itemCount: _pages.length,
          onPageChanged: (i) => setState(() => _currentPage = i),
          itemBuilder: (_, i) => _buildPage(_pages[i]),
        ),

        // Skip button
        Positioned(
          top: MediaQuery.of(context).padding.top + 16,
          right: 20,
          child: TextButton(
            onPressed: _finish,
            child: const Text('Skip', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
          ),
        ),

        // Bottom controls
        Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 32,
          left: 24, right: 24,
          child: Column(children: [
            SmoothPageIndicator(
              controller: _controller,
              count: _pages.length,
              effect: ExpandingDotsEffect(
                activeDotColor: _pages[_currentPage].color,
                dotColor: Colors.grey.shade300,
                dotHeight: 8,
                dotWidth: 8,
                expansionFactor: 3,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                if (isLast) {
                  _finish();
                } else {
                  _controller.nextPage(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _pages[_currentPage].color,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(
                isLast ? 'Get Started' : 'Next',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _buildPage(_OnboardingPage page) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            page.color.withValues(alpha: 0.15),
            Colors.white,
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 80, 32, 140),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Emoji illustration
              Container(
                width: 140, height: 140,
                decoration: BoxDecoration(
                  color: page.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(child: Text(page.emoji, style: const TextStyle(fontSize: 64))),
              ),
              const SizedBox(height: 48),
              Text(page.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.2)),
              const SizedBox(height: 16),
              Text(page.description,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey.shade600, height: 1.6)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage {
  final String emoji, title, description;
  final Color color;
  const _OnboardingPage({
    required this.emoji, required this.title,
    required this.description, required this.color,
  });
}