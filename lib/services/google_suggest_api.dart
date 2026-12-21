// lib/services/google_suggest_api.dart

import 'dart:convert';
import 'package:dio/dio.dart';

class GoogleSuggestApi {
  GoogleSuggestApi({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 3),
                receiveTimeout: const Duration(seconds: 3),
              ),
            );

  static const String _baseUrl =
      'https://suggestqueries.google.com/complete/search';

  final Dio _dio;

  /// Fetches a list of search suggestions using the Google Autocomplete endpoint.
  Future<List<String>> fetchSuggestions(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return const [];

    try {
      final response = await _dio.get<dynamic>(
        _baseUrl,
        queryParameters: {
          'client': 'firefox',
          'q': cleanQuery,
        },
      );

      if (response.statusCode != 200) return const [];
      final raw = response.data;
      final data = raw is List
          ? raw
          : (raw is String ? jsonDecode(raw) : null);

      if (data is List && data.length > 1 && data[1] is List) {
        final List rawSuggestions = data[1];
        return rawSuggestions
            .map<String>((item) => item.toString())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }
}