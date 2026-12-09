import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiClient {
  static VoidCallback? onSessionExpired;

  Map<String, dynamic> _handleResponse(
    http.Response response, {
    required String url,
  }) {
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      debugPrint(
        'Invalid server response (${response.statusCode}) from $url: ${response.body}',
      );
      throw Exception(
        'Server mengembalikan respons yang tidak valid. Silakan coba lagi.',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'data': data};
    }

    if (response.statusCode == 401 && !url.contains('/auth/login.php')) {
      onSessionExpired?.call();
    }

    if (data is Map && data['message'] != null) {
      throw Exception(data['message']);
    }

    throw Exception(
      'Terjadi kesalahan pada server (${response.statusCode}).',
    );
  }

  Future<Map<String, dynamic>> post(
    String url, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          ...?headers,
        },
        body: jsonEncode(body),
      );

      return _handleResponse(response, url: url);
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      return _handleResponse(response, url: url);
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> upload(
    String url, {
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
    required String fieldName,
    Map<String, String>? fields,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(url),
    );

    if (fileBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          fileBytes,
          filename: fileName ?? 'upload.jpg',
        ),
      );
    } else if (filePath != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          fieldName,
          filePath,
        ),
      );
    }

    if (fields != null) {
      request.fields.addAll(fields);
    }

    final streamedResponse = await request.send();

    final response = await http.Response.fromStream(
      streamedResponse,
    );

    return _handleResponse(response, url: url);
  }
}