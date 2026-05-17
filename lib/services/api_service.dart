// HTTP client layer for communicating with the DeepVision Flask backend.
// All methods are static — no instance state is maintained between requests.

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/detection_result.dart';

/// Provides static methods for interacting with the DeepVision REST API.
///
/// The backend is expected to be running on [baseUrl]. For Android emulators
/// replace `localhost` with `10.0.2.2` since the emulator routes that address
/// to the host machine's loopback interface.
class ApiService {
  // For web: use localhost or your machine's local IP
  // For Android emulator: http://10.0.2.2:5000
  static const String baseUrl = 'http://localhost:5000';

  /// Uploads [imageBytes] to the `/api/detect` endpoint and returns a
  /// [DetectionResult] containing the verdict, scores, artifacts, and heatmap.
  ///
  /// Uses a multipart POST request so the image is streamed as form-data,
  /// which is compatible with both web and native Flutter targets.
  /// Throws an [Exception] if the server returns a non-200 status or if
  /// the connection fails (e.g. backend not running).
  static Future<DetectionResult> analyzeImage(
    Uint8List imageBytes,
    String fileName, {
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/detect');
      final request = http.MultipartRequest('POST', uri);

      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: fileName,
        ),
      );

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 60),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return DetectionResult.fromJson(json);
      } else {
        final error = jsonDecode(response.body);
        throw Exception(
            error['error'] ?? 'Server error ${response.statusCode}');
      }
    } catch (e) {
      throw Exception(
          'Cannot connect to server. Make sure app.py is running.\n$e');
    }
  }

  /// Fetches the list of previously analyzed images from `/api/history`.
  ///
  /// Returns an empty list on any error (network failure, server unavailable)
  /// so callers can degrade gracefully without crashing the UI.
  static Future<List<DetectionResult>> getHistory() async {
    try {
      final uri = Uri.parse('$baseUrl/api/history');
      final response =
          await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        final results = <DetectionResult>[];
        for (final item in jsonList) {
          try {
            results.add(DetectionResult.fromJson(item));
          } catch (_) {
            // Skip malformed entries silently
          }
        }
        return results;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Pings `/api/health` to verify the backend is reachable.
  ///
  /// Returns `true` if the server responds with HTTP 200, `false` otherwise.
  /// Used by the home screen to warn the user when the backend is offline.
  static Future<bool> checkHealth() async {
    try {
      final uri = Uri.parse('$baseUrl/api/health');
      final response =
          await http.get(uri).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final uri = Uri.parse('$baseUrl/api/login');
    final response = await http.post(uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    ).timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return data;
    throw Exception(data['error'] ?? 'Login failed');
  }

  static Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final uri = Uri.parse('$baseUrl/api/register');
    final response = await http.post(uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    ).timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body);
    if (response.statusCode == 201) return data;
    throw Exception(data['error'] ?? 'Registration failed');
  }

  static Future<void> logout(String token) async {
    final uri = Uri.parse('$baseUrl/api/logout');
    await http.post(uri,
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
    ).timeout(const Duration(seconds: 10));
  }

  static Future<Map<String, dynamic>> getMe(String token) async {
    final uri = Uri.parse('$baseUrl/api/me');
    final response = await http.get(uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) return jsonDecode(response.body);
    throw Exception('Failed to get user info');
  }

  static Future<Map<String, dynamic>> getStats(String token) async {
    final uri = Uri.parse('$baseUrl/api/stats');
    final response = await http.get(uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) return jsonDecode(response.body);
    throw Exception('Failed to get stats');
  }

  static Future<void> clearHistory(String token) async {
    final uri = Uri.parse('$baseUrl/api/history/clear');
    final response = await http.delete(uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('Failed to clear history');
    }
  }
}
