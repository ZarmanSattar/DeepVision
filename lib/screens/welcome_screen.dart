// Onboarding/welcome screen shown after the splash animation completes.
// Presents an app overview with feature cards, stats, and a "Get Started" CTA
// that navigates the user directly to [HomeScreen].

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

/// Stateful onboarding screen that explains DeepVision's capabilities.
///
/// Uses three [AnimationController]s:
/// - [_fadeController] — global fade-in of the entire content area.
/// - [_slideController] — staggered upward slide for each content section.
/// - [_pulseController] — continuous pulse on the background glow orbs.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

/// State for [WelcomeScreen] managing all animation controllers and the
/// list of feature data displayed in the "How It Works" section.
class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;

  /// Looping controller that subtly pulses the background radial glows.
  late AnimationController _pulseController;

  /// Single fade animation shared by all slide children.
  late Animation<double> _fadeAnim;

  /// Six staggered slide animations, one per content section.
  late List<Animation<Offset>> _slideAnims;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// Static feature-step data displayed in the "How It Works" card list.
  final List<_FeatureData> _features = [
    _FeatureData(
      icon: Icons.upload_file_rounded,
      title: 'Upload Any Image',
      description:
          'Simply upload a photo from your device. Supports JPG and PNG formats up to 1024×1024 pixels.',
      color: Color(0xFF00D4FF),
    ),
    _FeatureData(
      icon: Icons.memory_rounded,
      title: 'AI Model Analyzes It',
      description:
          'Our deep learning model trained on FaceForensics++ scans every pixel for manipulation artifacts.',
      color: Color(0xFF7C3AED),
    ),
    _FeatureData(
      icon: Icons.thermostat_rounded,
      title: 'Grad-CAM Heatmap',
      description:
          'Explainable AI highlights exactly which regions of the image triggered the deepfake detection.',
      color: Color(0xFF2ED573),
    ),
    _FeatureData(
      icon: Icons.verified_rounded,
      title: 'Instant Verdict',
      description:
          'Get a clear REAL or FAKE result with confidence percentage in under 5 seconds.',
      color: Color(0xFFFFD32A),
    ),
  ];

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // Loop the pulse controller indefinitely so the glow orbs animate forever.
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    // Generate 6 staggered slide animations with incrementally delayed intervals
    // so each content section slides in slightly after the previous one.
    _slideAnims = List.generate(
      6,
      (i) => Tween<Offset>(
        begin: Offset(0, 0.3 + i * 0.05), // later items start further down
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _slideController,
          curve: Interval(i * 0.08, 0.6 + i * 0.06, curve: Curves.easeOutCubic),
        ),
      ),
    );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// Navigates to [HomeScreen] using a fade transition, replacing this route
  /// so the user cannot return to the welcome screen via the back button.
  void _goToHome() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Background grid
          CustomPaint(
            size: MediaQuery.of(context).size,
            painter: _GridPainter(),
          ),

          // Glow orbs — opacity pulses via [_pulseController] for a breathing effect.
          AnimatedBuilder(
            animation: _pulseController,
            builder: (_, __) => Stack(
              children: [
                // Top-right cyan glow.
                Positioned(
                  top: -60,
                  right: -60,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          // Opacity varies between 0.08 and 0.13 during the pulse cycle.
                          AppTheme.primary.withOpacity(
                              0.08 + _pulseController.value * 0.05),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom-left purple glow.
                Positioned(
                  bottom: 100,
                  left: -80,
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          // Opacity varies between 0.07 and 0.11 during the pulse cycle.
                          AppTheme.accent.withOpacity(
                              0.07 + _pulseController.value * 0.04),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main content
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 24),

                          // Top badge
                          _buildSlide(
                            0,
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: AppTheme.primary.withOpacity(0.1),
                                  border: Border.all(
                                      color:
                                          AppTheme.primary.withOpacity(0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Small dot acting as a visual status indicator.
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'AI-Powered Detection',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 12,
                                        color: AppTheme.primary,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Hero title — second line uses a gradient shader for the fill.
                          _buildSlide(
                            1,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Can You Trust',
                                  style: GoogleFonts.orbitron(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  'What You See?',
                                  style: GoogleFonts.orbitron(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                    // Paint.shader fills the text with a cyan→purple gradient.
                                    foreground: Paint()
                                      ..shader = const LinearGradient(
                                        colors: [
                                          AppTheme.primary,
                                          AppTheme.accent
                                        ],
                                      ).createShader(
                                          const Rect.fromLTWH(0, 0, 300, 40)),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Subtitle description paragraph.
                          _buildSlide(
                            2,
                            Text(
                              'DeepVision uses deep learning to detect AI-generated and manipulated images with Explainable AI visualization — so you know exactly why an image is flagged.',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 14,
                                color: AppTheme.textSecondary,
                                height: 1.7,
                              ),
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Stat chips row — accuracy, speed, and cost at a glance.
                          _buildSlide(
                            3,
                            Row(
                              children: [
                                _StatChip(
                                    value: '97%', label: 'Accuracy'),
                                const SizedBox(width: 12),
                                _StatChip(
                                    value: '<5s', label: 'Detection Time'),
                                const SizedBox(width: 12),
                                _StatChip(
                                    value: 'Free', label: 'To Use'),
                              ],
                            ),
                          ),

                          const SizedBox(height: 32),

                          // "How It Works" section heading.
                          _buildSlide(
                            4,
                            Text(
                              'How It Works',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Feature cards — one card per step in the detection pipeline.
                          _buildSlide(
                            5,
                            Column(
                              children: _features
                                  .asMap()
                                  .entries
                                  // Convert each feature to a numbered card widget.
                                  .map((e) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: _FeatureCard(
                                          step: e.key + 1, // 1-indexed step number
                                          data: e.value,
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Tech-stack card listing the underlying frameworks and models.
                          _buildSlide(
                            5,
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: AppTheme.surfaceElevated,
                                border: Border.all(color: AppTheme.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Under the Hood',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  // Wrap lays out tags in a reflowing grid.
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _TechTag(label: 'PyTorch'),
                                      _TechTag(label: 'FaceForensics++'),
                                      _TechTag(label: 'Grad-CAM'),
                                      _TechTag(label: 'Flask API'),
                                      _TechTag(label: 'Flutter'),
                                      _TechTag(label: 'EfficientNet'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),

                  // Sticky bottom CTA — always visible regardless of scroll position.
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      border: Border(
                        top: BorderSide(
                            color: AppTheme.border.withOpacity(0.5)),
                      ),
                    ),
                    child: Column(
                      children: [
                        // "Get Started" button with cyan→purple gradient and glow shadow.
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: const LinearGradient(
                                colors: [AppTheme.primary, AppTheme.accent],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withOpacity(0.35),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            // Material + InkWell adds ripple feedback over the gradient.
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: _goToHome,
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Get Started',
                                        style: GoogleFonts.spaceGrotesk(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sign up to save your analysis history',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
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

  /// Wraps [child] in a [SlideTransition] and [FadeTransition] keyed to the
  /// animation at [index] in [_slideAnims].
  ///
  /// [index] is clamped to the valid range so callers can safely reuse a high
  /// index for multiple sections that should animate together.
  Widget _buildSlide(int index, Widget child) {
    // Clamp to prevent out-of-bounds when index exceeds the animation list length.
    final safeIndex = index.clamp(0, _slideAnims.length - 1);
    return SlideTransition(
      position: _slideAnims[safeIndex],
      child: FadeTransition(
        opacity: _fadeAnim,
        child: child,
      ),
    );
  }
}

// ── Data model ──────────────────────────────────────────────

/// Immutable value object holding the display data for a single feature step.
class _FeatureData {
  final IconData icon;
  final String title;
  final String description;

  /// Accent color applied to the icon background and card border.
  final Color color;

  const _FeatureData({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });
}

// ── Feature card ─────────────────────────────────────────────

/// Displays a single how-it-works step with a colored icon, step number,
/// title, and description.
class _FeatureCard extends StatelessWidget {
  /// 1-indexed step number shown as a circular badge beside the title.
  final int step;
  final _FeatureData data;

  const _FeatureCard({required this.step, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppTheme.surfaceElevated,
        // Border tinted with the feature's accent color at low opacity.
        border: Border.all(color: data.color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          // Icon container — background tinted with the feature's accent color.
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: data.color.withOpacity(0.12),
              border: Border.all(color: data.color.withOpacity(0.3)),
            ),
            child: Icon(data.icon, color: data.color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Circular step-number badge.
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: data.color.withOpacity(0.15),
                      ),
                      child: Center(
                        child: Text(
                          '$step',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: data.color,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      data.title,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  data.description,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Stat chip ────────────────────────────────────────────────

/// Compact card showing a single key metric (value + label).
///
/// Uses [Expanded] so three chips distributed in a [Row] fill the available
/// width equally without explicit sizing.
class _StatChip extends StatelessWidget {
  /// The primary metric displayed in large Orbitron text.
  final String value;

  /// Descriptive label shown beneath [value] in smaller text.
  final String label;

  const _StatChip({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AppTheme.surfaceElevated,
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.orbitron(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tech tag ─────────────────────────────────────────────────

/// Small pill badge used in the "Under the Hood" section to list technologies.
class _TechTag extends StatelessWidget {
  final String label;

  const _TechTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: AppTheme.primary.withOpacity(0.08),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Text(
        label,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 12,
          color: AppTheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Grid painter (same as splash) ────────────────────────────

/// [CustomPainter] that renders a uniform dot-grid background texture.
///
/// Identical to the one used in [SplashScreen] — extracted per-screen to
/// avoid cross-file coupling. [shouldRepaint] returns `false` as the grid
/// is fully static.
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E2D4A).withOpacity(0.3)
      ..strokeWidth = 0.5;

    const spacing = 40.0;

    // Vertical grid lines.
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Horizontal grid lines.
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
