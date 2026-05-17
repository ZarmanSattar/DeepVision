// Data model representing the outcome of a single deepfake detection request.
// Serializes to/from the JSON response returned by the Flask /api/detect endpoint.

/// Holds the result of an AI-powered deepfake detection analysis.
///
/// Instances are typically created via [DetectionResult.fromJson] when
/// deserializing the `/api/detect` response, or constructed manually in tests.
class DetectionResult {
  final String id;
  final bool isFake;
  final double fakeScore;
  final double realScore;

  /// Confidence tier returned by the backend: "High", "Medium", or "Low".
  final String confidence;

  /// Human-readable verdict, e.g. "Likely Deepfake" or "Authentic Image".
  final String verdict;

  /// List of detected artifact descriptions (empty when the image is authentic).
  final List<String> artifacts;

  /// Base64-encoded JPEG of the Grad-CAM heatmap overlay, if generated.
  final String? heatmapBase64;

  /// Original filename saved by the backend (e.g. "photo.jpg").
  final String? imagePath;

  final DateTime? timestamp;

  const DetectionResult({
    required this.id,
    required this.isFake,
    required this.fakeScore,
    required this.realScore,
    required this.confidence,
    required this.verdict,
    required this.artifacts,
    this.heatmapBase64,
    this.imagePath,
    this.timestamp,
  });

  /// Deserializes a [DetectionResult] from the JSON map returned by `/api/detect`.
  ///
  /// All fields default gracefully when absent so a partial response never
  /// throws — unknown keys are simply ignored.
  factory DetectionResult.fromJson(Map<String, dynamic> json) {
    // Safely cast the artifacts array; skip any non-string elements.
    final rawArtifacts = json['artifacts'];
    final artifacts = rawArtifacts is List
        ? rawArtifacts.whereType<String>().toList()
        : <String>[];

    return DetectionResult(
      id: json['id'] as String? ?? '',
      isFake: json['is_fake'] as bool? ?? false,
      fakeScore: (json['fake_score'] as num?)?.toDouble() ?? 0.0,
      realScore: (json['real_score'] as num?)?.toDouble() ?? 0.0,
      confidence: json['confidence'] as String? ?? 'Low',
      verdict: json['verdict'] as String? ?? 'Unknown',
      artifacts: artifacts,
      heatmapBase64: json['heatmap_base64'] as String?,
      imagePath: json['image_path'] as String?,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String)
          : null,
    );
  }

  /// Serializes this result back to a JSON-compatible map.
  ///
  /// Key names mirror the backend's response format so the map can be
  /// round-tripped through the API or stored locally without transformation.
  Map<String, dynamic> toJson() => {
        'id': id,
        'is_fake': isFake,
        'fake_score': fakeScore,
        'real_score': realScore,
        'confidence': confidence,
        'verdict': verdict,
        'artifacts': artifacts,
        'heatmap_base64': heatmapBase64,
        'image_path': imagePath,
        'timestamp': timestamp?.toIso8601String(),
      };
}
