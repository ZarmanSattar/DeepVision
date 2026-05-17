// Entry point for the DeepVision Flutter application.
// Bootstraps the app widget tree with theme and initial route configuration.

import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';

/// Starts the Flutter application by running the root [DeepVisionApp] widget.
void main() {
  runApp(const DeepVisionApp());
}

/// Root widget of the DeepVision application.
///
/// Configures [MaterialApp] with the global dark theme, disables the debug
/// banner, and sets [SplashScreen] as the initial route.
class DeepVisionApp extends StatelessWidget {
  const DeepVisionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeepVision',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme, // Apply the centralized dark theme
      home: const SplashScreen(), // Show splash on first launch
    );
  }
}
