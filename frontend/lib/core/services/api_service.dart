// AthletIQ - API Service
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';

class ApiResponse {
  final bool success;
  final dynamic data;
  final String? message;
  final int statusCode;

  ApiResponse({required this.success, this.data, this.message, required this.statusCode});
}

class ApiService {
  final String baseUrl;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static final ApiService _instance = ApiService._internal();

  factory ApiService({String? baseUrl}) {
    if (baseUrl != null) _instance._baseUrlOverride = baseUrl;
    return _instance;
  }

  ApiService._internal() : baseUrl = AppConstants.baseUrl;
  String? _baseUrlOverride;
  String get _effectiveBaseUrl => _baseUrlOverride ?? baseUrl;

  Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: AppConstants.tokenKey);
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<ApiResponse> get(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$_effectiveBaseUrl$endpoint'),
        headers: headers,
      ).timeout(AppConstants.connectionTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      return ApiResponse(success: false, message: 'Request timed out', statusCode: 0);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: $e', statusCode: 0);
    }
  }

  Future<ApiResponse> post(String endpoint, Map<String, dynamic> body) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$_effectiveBaseUrl$endpoint'),
        headers: headers,
        body: jsonEncode(body),
      ).timeout(AppConstants.connectionTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      return ApiResponse(success: false, message: 'Request timed out', statusCode: 0);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: $e', statusCode: 0);
    }
  }

  Future<ApiResponse> put(String endpoint, Map<String, dynamic> body) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse('$_effectiveBaseUrl$endpoint'),
        headers: headers,
        body: jsonEncode(body),
      ).timeout(AppConstants.connectionTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      return ApiResponse(success: false, message: 'Request timed out', statusCode: 0);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: $e', statusCode: 0);
    }
  }

  Future<ApiResponse> delete(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$_effectiveBaseUrl$endpoint'),
        headers: headers,
      ).timeout(AppConstants.connectionTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      return ApiResponse(success: false, message: 'Request timed out', statusCode: 0);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: $e', statusCode: 0);
    }
  }

  ApiResponse _handleResponse(http.Response response) {
    final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
    if (response.statusCode == 401) {
      _storage.delete(key: AppConstants.tokenKey);
    }
    return ApiResponse(
      success: response.statusCode >= 200 && response.statusCode < 300,
      data: body is Map ? body['data'] : body,
      message: body is Map ? body['message'] : null,
      statusCode: response.statusCode,
    );
  }

  Future<void> saveToken(String token) async {
    await _storage.write(key: AppConstants.tokenKey, value: token);
  }

  Future<void> clearToken() async {
    await _storage.delete(key: AppConstants.tokenKey);
  }

  Future<bool> hasToken() async {
    final token = await _storage.read(key: AppConstants.tokenKey);
    return token != null && token.isNotEmpty;
  }
}
