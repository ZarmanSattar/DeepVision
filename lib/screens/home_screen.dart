// Main screen of the DeepVision application.
// Allows users to select an image from their gallery, triggers the backend
// AI analysis, and navigates to [ResultScreen] with the detection outcome.

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../models/detection_result.dart';
import 'result_screen.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'profile_screen.dart';

/// Primary screen where users upload and analyze images for deepfake detection.
///
/// Uses [TickerProviderStateMixin] to run two concurrent animation controllers:
/// - [_pulseController] — continuously pulses the hero card gradient border.
/// - [_scanController] — drives the scan-line overlay shown during analysis.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// State for [HomeScreen] — manages image selection, API calls, and animations.
class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  /// The file handle of the currently selected image (web-compatible).
  XFile? _selectedXFile;

  /// Raw bytes of the selected image, used for both preview and upload.
  Uint8List? _selectedImageBytes;

  /// `true` while the API call is in progress — gates the analyze button.
  bool _isAnalyzing = false;

  /// `true` when the Flask backend responds to the health check.
  bool _backendOnline = true;

  String? _userName;
  String? _token;

  /// Human-readable status message shown inside the scan overlay during analysis.
  String _statusText = '';

  /// Animates the hero card border opacity between two values indefinitely.
  late AnimationController _pulseController;

  /// Used to drive the animated scan overlay shown on top of the preview image.
  late AnimationController _scanController;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();

    // Pulse loops between 0 and 1 with a 2-second period.
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    Future.delayed(const Duration(milliseconds: 500), _checkBackend);
    _loadUser();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() {
      _token = prefs.getString('token');
      final name = prefs.getString('user_name');
      _userName = (name != null && name.isNotEmpty) ? name : null;
    });
  }

  Future<void> _checkBackend() async {
    final online = await ApiService.checkHealth();
    if (mounted) setState(() => _backendOnline = online);
  }

  /// Opens the device gallery and stores the selected image bytes in state.
  ///
  /// Images are downscaled to a maximum of 1024×1024 px at 90% quality before
  /// being stored, reducing upload payload size without noticeable quality loss.
  /// Gallery is used instead of camera because camera is unreliable on web.
  Future<void> _pickImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery, // gallery works on web; camera does not reliably
        imageQuality: 90,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (picked != null) {
        // Read the image as raw bytes so it can be previewed and uploaded.
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedXFile = picked;
          _selectedImageBytes = bytes;
          _statusText = ''; // Clear any previous status message.
        });
      }
    } catch (e) {
      _showError('Could not pick image: $e');
    }
  }

  /// Uploads the selected image to the backend and navigates to [ResultScreen].
  ///
  /// While the request is in flight, cycles through human-readable status
  /// strings every 900 ms via a periodic [Stream] to keep the user informed.
  /// Cancels the stream and stops the scan animation regardless of success or
  /// failure to avoid resource leaks.
  Future<void> _analyzeImage() async {
    if (_selectedXFile == null || _selectedImageBytes == null) return;

    setState(() {
      _isAnalyzing = true;
      _statusText = 'Uploading image...';
    });

    _scanController.repeat();

    // Ordered list of status messages cycled during the analysis wait.
    final steps = [
      'Uploading image...',
      'Preprocessing image...',
      'Running AI model...',
      'Generating heatmap...',
      'Finalizing results...',
    ];

    int step = 0;
    // Emit an incrementing counter every 900 ms to advance the status label.
    final timer =
        Stream.periodic(const Duration(milliseconds: 900), (_) => step++);
    final sub = timer.listen((i) {
      if (mounted && i < steps.length) {
        setState(() => _statusText = steps[i]);
      }
    });

    try {
      final DetectionResult result = await ApiService.analyzeImage(
        _selectedImageBytes!,
        _selectedXFile!.name,
        token: _token,
      );

      sub.cancel();
      _scanController.stop();

      if (!mounted) return;

      setState(() => _isAnalyzing = false);

      // Navigate to results using a slide-in transition from the right.
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => ResultScreen(
            result: result,
            imageBytes: _selectedImageBytes!,
            imageName: _selectedXFile!.name,
          ),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0), // slide in from right
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    } catch (e) {
      // Always clean up the stream and animation on failure.
      sub.cancel();
      _scanController.stop();

      if (!mounted) return;

      setState(() {
        _isAnalyzing = false;
        _statusText = '';
      });

      // Strip the 'Exception: ' prefix Flutter adds to thrown exceptions.
      _showError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Displays a bottom sheet prompting the user to log in or sign up.
  ///
  /// Used to gate history-saving features behind authentication without
  /// blocking image analysis (which remains freely available).
  void _showAuthSheet() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle indicator.
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Account',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Login or create an account to save your history',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context); // Dismiss the sheet first.
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Login',
                      style: GoogleFonts.spaceGrotesk(
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context); // Dismiss the sheet first.
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SignupScreen()),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: AppTheme.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Sign Up',
                      style: GoogleFonts.spaceGrotesk(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
    _loadUser();
  }

  /// Shows a red floating snackbar with the given error [msg].
  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.spaceGrotesk()),
        backgroundColor: AppTheme.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        slivers: [
          // Collapsible app bar with the DeepVision logo and an account icon.
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            backgroundColor: AppTheme.background,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              title: Row(
                children: [
                  // Mini logo icon matching the splash screen branding.
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.accent],
                      ),
                    ),
                    child: const Icon(
                      Icons.remove_red_eye_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'DeepVision',
                    style: GoogleFonts.orbitron(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
            ),
            actions: [
              if (_userName != null)
                GestureDetector(
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(
                          token: _token!,
                          userName: _userName!,
                        ),
                      ),
                    );
                    _loadUser();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 16),
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppTheme.primary, AppTheme.accent],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        (_userName != null && _userName!.isNotEmpty) ? _userName![0].toUpperCase() : '?',
                        style: GoogleFonts.orbitron(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                )
              else ...[
                IconButton(
                  icon: const Icon(Icons.person_outline,
                      color: AppTheme.textPrimary),
                  tooltip: 'Account',
                  onPressed: _showAuthSheet,
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),

          // Scrollable body content wrapped in a single box adapter.
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  if (!_backendOnline)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: AppTheme.danger.withOpacity(0.1),
                        border: Border.all(
                            color: AppTheme.danger.withOpacity(0.4)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.wifi_off_rounded,
                              color: AppTheme.danger, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Backend offline. Start app.py to enable analysis.',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 12,
                                color: AppTheme.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  _buildHeroCard(),
                  const SizedBox(height: 28),
                  Text(
                    'Upload Image',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select a photo to analyze for deepfake artifacts',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildImageUploader(),
                  const SizedBox(height: 24),
                  _buildAnalyzeButton(),
                  if (!_isAnalyzing) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        _selectedImageBytes != null
                            ? 'Ready to analyze'
                            : 'Select an image to begin',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          color: _selectedImageBytes != null
                              ? AppTheme.primary
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  _buildInfoRow(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the animated hero card at the top of the content area.
  ///
  /// The card's gradient and border opacity pulse continuously via
  /// [_pulseController] to draw attention without being distracting.
  Widget _buildHeroCard() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              // Opacity oscillates between 0.10 and 0.14 over the pulse period.
              AppTheme.primary
                  .withOpacity(0.1 + _pulseController.value * 0.04),
              AppTheme.accent.withOpacity(0.08 + _pulseController.value * 0.03),
            ],
          ),
          border: Border.all(
            // Border brightens at the peak of the pulse cycle.
            color: AppTheme.primary
                .withOpacity(0.25 + _pulseController.value * 0.1),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detect Deepfakes',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Upload any image and our AI model will analyze it for manipulation artifacts using Grad-CAM visualization.',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // Shield icon reinforcing the security/protection theme.
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary.withOpacity(0.15),
                border:
                    Border.all(color: AppTheme.primary.withOpacity(0.4)),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: AppTheme.primary,
                size: 28,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the tappable image upload area.
  ///
  /// Shows a placeholder prompt when no image is selected. Once an image is
  /// picked, renders a full-cover preview with an edit button in the corner.
  /// Overlays [_buildScanOverlay] while analysis is running.
  Widget _buildImageUploader() {
    return GestureDetector(
      onTap: _isAnalyzing ? null : _pickImage, // Disable tap while analyzing.
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        constraints: const BoxConstraints(minHeight: 200, maxHeight: 400),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: AppTheme.surfaceElevated,
          border: Border.all(
            // Highlight border in cyan when an image is selected.
            color: _selectedImageBytes != null
                ? AppTheme.primary.withOpacity(0.5)
                : AppTheme.border,
            width: _selectedImageBytes != null ? 2 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: _selectedImageBytes != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    // Full-cover preview of the selected image.
                    Image.memory(_selectedImageBytes!, fit: BoxFit.contain),
                    // Scan animation overlaid during analysis.
                    if (_isAnalyzing) _buildScanOverlay(),
                    // Edit button shown when idle so the user can swap the image.
                    if (!_isAnalyzing)
                      Positioned(
                        right: 12,
                        top: 12,
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.edit,
                                color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                  ],
                )
              // Empty-state placeholder with an upload icon and instructions.
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.border.withOpacity(0.5),
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AppTheme.primary,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Click to select image',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'JPG, PNG supported',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Returns a semi-transparent overlay shown on top of the image preview
  /// while the AI model is running.
  ///
  /// Rebuilds on every [_scanController] tick so the gradient shimmer effect
  /// animates smoothly.
  Widget _buildScanOverlay() {
    return AnimatedBuilder(
      animation: _scanController,
      builder: (_, __) => Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.55),
          // Three-stop gradient creates a subtle scanning band effect.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.4),
              AppTheme.primary.withOpacity(0.15),
              Colors.black.withOpacity(0.4),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor:
                  AlwaysStoppedAnimation<Color>(AppTheme.primary),
              strokeWidth: 3,
            ),
            const SizedBox(height: 16),
            // Shows the current step string (e.g. 'Running AI model...').
            Text(
              _statusText,
              style: GoogleFonts.spaceGrotesk(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the "Analyze Image" call-to-action button.
  ///
  /// Renders as a gradient button when an image is ready to analyze, and as
  /// a flat muted surface when disabled (no image selected or currently
  /// analyzing). Uses [AnimatedContainer] for a smooth color transition.
  Widget _buildAnalyzeButton() {
    // Button is only interactive when an image is selected and no analysis is running.
    final canAnalyze = _selectedImageBytes != null && !_isAnalyzing && _backendOnline;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          // Show gradient when active, flat surface color when disabled.
          gradient: canAnalyze
              ? const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.accent])
              : null,
          color: canAnalyze ? null : AppTheme.surfaceElevated,
          boxShadow: canAnalyze
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withOpacity(0.35),
                    blurRadius: 20,
                    spreadRadius: 2,
                  )
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: canAnalyze ? _analyzeImage : null,
            child: Center(
              child: _isAnalyzing
                  // During analysis: show spinner + current step text.
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          // Fall back to 'Analyzing...' while steps haven't populated yet.
                          _statusText.isNotEmpty
                              ? _statusText
                              : 'Analyzing...',
                          style: GoogleFonts.spaceGrotesk(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    )
                  // Idle: show search icon + label, dimmed when disabled.
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search,
                          color: canAnalyze
                              ? Colors.white
                              : AppTheme.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Analyze Image',
                          style: GoogleFonts.spaceGrotesk(
                            color: canAnalyze
                                ? Colors.white
                                : AppTheme.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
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

  /// Builds a row of three [_InfoCard] widgets summarizing the model's
  /// training dataset, explainability method, and average inference speed.
  Widget _buildInfoRow() {
    return Row(
      children: [
        Expanded(
          child: _InfoCard(
            icon: Icons.model_training,
            label: 'FaceForensics++',
            sub: 'Training Dataset',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _InfoCard(
            icon: Icons.thermostat,
            label: 'Grad-CAM',
            sub: 'XAI Heatmap',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _InfoCard(
            icon: Icons.speed_rounded,
            label: '< 5 sec',
            sub: 'Avg Speed',
          ),
        ),
      ],
    );
  }
}

/// Small informational card displaying an icon, a primary label, and a
/// secondary subtitle. Used in the [HomeScreen] info row.
class _InfoCard extends StatelessWidget {
  final IconData icon;

  /// Primary label text (e.g. 'Grad-CAM').
  final String label;

  /// Secondary subtitle text (e.g. 'XAI Heatmap').
  final String sub;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.primary, size: 22),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 10,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
