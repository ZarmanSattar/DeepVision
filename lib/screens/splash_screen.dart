// Animated splash screen displayed for ~3 seconds on app launch.
// Plays a coordinated fade + scale + slide entrance animation, then navigates
// to [WelcomeScreen] via a fade transition.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'welcome_screen.dart'; // ← changed from home_screen.dart

/// Full-screen splash widget shown while the app initialises.
/// Uses a single [AnimationController] with three derived animations to
/// orchestrate the logo scale, text fade, and subtitle slide simultaneously.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

/// State for [SplashScreen] — owns the animation controller and the
/// timer that triggers navigation to [WelcomeScreen].
class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  /// Drives the opacity of logo, title, and subtitle from invisible to visible.
  late Animation<double> _fadeAnim;

  /// Scales the logo icon from 60% to 100% with an elastic overshoot.
  late Animation<double> _scaleAnim;

  /// Slides the text content upward from +40 px to its final position.
  late Animation<double> _slideAnim;

  @override
  void initState() {
    super.initState();

    // Single controller drives all three animations over 2.2 seconds.
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    );

    // Fade spans the first half of the animation timeline.
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.5)),
    );

    // Logo pops in with an elastic curve during the first 60% of the timeline.
    _scaleAnim = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
      ),
    );

    // Text slides up slightly later, giving a staggered feel.
    _slideAnim = Tween<double>(begin: 40, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 0.7, curve: Curves.easeOut),
      ),
    );

    _controller.forward();

    // After 3 seconds, replace the splash with the welcome screen.
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return; // Guard against widget being disposed before delay fires.

      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const WelcomeScreen(), // ← changed
          // Custom fade transition instead of the default slide.
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 600),
        ),
      );
    });
  }

  @override
  void dispose() {
    // Always dispose controllers to free animation resources.
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Subtle tech-grid drawn across the full canvas as a background texture.
          CustomPaint(
            size: MediaQuery.of(context).size,
            painter: _GridPainter(),
          ),

          // Top-left radial glow in the primary cyan color.
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.primary.withOpacity(0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Bottom-right radial glow in the accent purple color.
          Positioned(
            bottom: -80,
            right: -80,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.accent.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Centered animated content — rebuilds on every animation tick.
          Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo icon fades in and scales up simultaneously.
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: ScaleTransition(
                        scale: _scaleAnim,
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [AppTheme.primary, AppTheme.accent],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withOpacity(0.4),
                                blurRadius: 30,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.remove_red_eye_outlined,
                            color: Colors.white,
                            size: 52,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // App name fades in while sliding up from below.
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: Transform.translate(
                        offset: Offset(0, _slideAnim.value),
                        child: Text(
                          'DeepVision',
                          style: GoogleFonts.orbitron(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Tagline slides in slightly after the app name.
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: Transform.translate(
                        offset: Offset(0, _slideAnim.value),
                        child: Text(
                          'AI-Powered Deepfake Detection',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 14,
                            color: AppTheme.primary,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 80),

                    // Indeterminate loading bar signals activity while timing out.
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: SizedBox(
                        width: 160,
                        child: LinearProgressIndicator(
                          backgroundColor: AppTheme.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.primary,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Status label beneath the loading bar.
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: Text(
                        'Initializing AI Engine...',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Version and institution label pinned to the bottom of the screen.
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'v1.0.0 • COMSATS University Islamabad',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  color: AppTheme.textSecondary.withOpacity(0.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [CustomPainter] that draws a uniform dot-grid across the canvas.
///
/// Rendered at full screen size as a subtle background texture on the splash
/// and welcome screens. [shouldRepaint] returns `false` because the grid is
/// static — it never needs to be redrawn after the first frame.
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E2D4A).withOpacity(0.3)
      ..strokeWidth = 0.5;

    const spacing = 40.0;

    // Draw vertical lines at every [spacing] interval across the canvas width.
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Draw horizontal lines at every [spacing] interval across the canvas height.
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  /// Grid is static — no repaint needed when the parent widget rebuilds.
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
