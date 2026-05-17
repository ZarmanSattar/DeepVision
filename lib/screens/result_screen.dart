import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../models/detection_result.dart';

class ResultScreen extends StatelessWidget {
  final DetectionResult result;
  final Uint8List imageBytes;
  final String imageName;

  const ResultScreen({
    super.key,
    required this.result,
    required this.imageBytes,
    required this.imageName,
  });

  @override
  Widget build(BuildContext context) {
    final isFake = result.isFake;
    final color = isFake ? AppTheme.danger : AppTheme.success;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Analysis Result',
          style: GoogleFonts.spaceGrotesk(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ── Original Image ──
            Container(
              constraints: const BoxConstraints(maxHeight: 400),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.memory(
                  imageBytes,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),

            // ── Divider ──
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Divider(color: AppTheme.border.withOpacity(0.5)),
            ),

            // ── Verdict Card ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: color.withOpacity(0.07),
                border: Border.all(color: color.withOpacity(0.35), width: 1.5),
              ),
              child: Column(
                children: [
                  Icon(
                    isFake
                        ? Icons.warning_amber_rounded
                        : Icons.verified_rounded,
                    color: color,
                    size: 52,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isFake ? 'DEEPFAKE DETECTED' : 'IMAGE IS AUTHENTIC',
                    style: GoogleFonts.orbitron(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: color,
                      letterSpacing: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    result.verdict,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Divider(color: color.withOpacity(0.2)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildConfidenceBadge(result.confidence),
                      const SizedBox(width: 14),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: isFake ? result.fakeScore : result.realScore,
                            backgroundColor: AppTheme.border,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Heatmap Section ──
            if (result.heatmapBase64 != null) ...[
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'AI Heatmap (Grad-CAM)',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: AppTheme.primary.withOpacity(0.1),
                              border: Border.all(
                                  color: AppTheme.primary.withOpacity(0.3)),
                            ),
                            child: Text(
                              'Explainable AI',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 11,
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 400),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                        child: Image.memory(
                          base64Decode(result.heatmapBase64!),
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // ── Analysis Details ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: AppTheme.surfaceElevated,
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.analytics_outlined,
                          color: AppTheme.primary, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Analysis Details',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _detailRow('File', result.imagePath ?? imageName),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Verdict', result.verdict),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Confidence', result.confidence),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Fake Score',
                      '${(result.fakeScore * 100).toStringAsFixed(1)}%'),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Real Score',
                      '${(result.realScore * 100).toStringAsFixed(1)}%'),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Model', 'DeepVision CNN'),
                  Divider(color: AppTheme.border, height: 20),
                  _detailRow('Method', 'Grad-CAM Visualization'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Artifacts ──
            if (result.artifacts.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AppTheme.surfaceElevated,
                  border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: AppTheme.danger, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Detected Artifacts',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...result.artifacts.map((artifact) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: AppTheme.danger.withOpacity(0.08),
                              border: Border.all(
                                  color: AppTheme.danger.withOpacity(0.2)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    color: Colors.amber, size: 16),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    artifact,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 13,
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // ── Analyze Another Button ──
            Container(
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.accent],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1.5),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    color: AppTheme.background,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () => Navigator.pop(context),
                      child: Center(
                        child: Text(
                          'Analyze Another Image',
                          style: GoogleFonts.spaceGrotesk(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildConfidenceBadge(String confidence) {
    Color badgeColor;
    switch (confidence) {
      case 'High':
        badgeColor = AppTheme.success;
        break;
      case 'Medium':
        badgeColor = Colors.amber;
        break;
      default:
        badgeColor = AppTheme.danger;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: badgeColor.withOpacity(0.12),
        border: Border.all(color: badgeColor.withOpacity(0.4)),
      ),
      child: Text(
        'Confidence: $confidence',
        style: GoogleFonts.spaceGrotesk(
          fontSize: 12,
          color: badgeColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _detailRow(String key, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            key,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13,
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
