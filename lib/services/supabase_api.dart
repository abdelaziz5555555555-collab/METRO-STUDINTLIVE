import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/library_config.dart';

class SupabaseApi {
  static Map<String, String> get _headers => {
        'apikey': LibraryConfig.supabaseKey,
        'Authorization': 'Bearer ${LibraryConfig.supabaseKey}',
        'Content-Type': 'application/json',
        'Prefer': 'return=representation',
      };

  static Uri _restUri(String table, [Map<String, String>? query]) {
    final base = Uri.parse('${LibraryConfig.supabaseUrl}/rest/v1/$table');
    return query == null ? base : base.replace(queryParameters: query);
  }

  static Future<List<Map<String, dynamic>>> select(
    String table, {
    Map<String, String>? query,
  }) async {
    final res = await http.get(_restUri(table, query), headers: _headers);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('خطأ في الاتصال بالخادم (${res.statusCode})');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is List) {
      return decoded.cast<Map<String, dynamic>>();
    }
    return [];
  }

  static Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> data,
  ) async {
    final res = await http.post(
      _restUri(table),
      headers: _headers,
      body: jsonEncode(data),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('فشل الحفظ (${res.statusCode}): ${res.body}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is List && decoded.isNotEmpty) {
      return decoded.first as Map<String, dynamic>;
    }
    return {};
  }

  static Future<void> update(
    String table,
    Map<String, dynamic> data, {
    required Map<String, String> matchQuery,
  }) async {
    final res = await http.patch(
      _restUri(table, matchQuery),
      headers: _headers,
      body: jsonEncode(data),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('فشل التحديث (${res.statusCode}): ${res.body}');
    }
  }

  static Future<void> delete(
    String table, {
    required Map<String, String> matchQuery,
  }) async {
    final res = await http.delete(
      _restUri(table, matchQuery),
      headers: _headers,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('فشل الحذف (${res.statusCode}): ${res.body}');
    }
  }

  static Future<String> uploadImage({
    required String bucket,
    required File file,
    required String fileName,
  }) async {
    final bytes = await file.readAsBytes();
    final url = Uri.parse(
      '${LibraryConfig.supabaseUrl}/storage/v1/object/$bucket/$fileName',
    );
    final res = await http.post(
      url,
      headers: {
        'apikey': LibraryConfig.supabaseKey,
        'Authorization': 'Bearer ${LibraryConfig.supabaseKey}',
        'Content-Type': 'image/jpeg',
        'x-upsert': 'true',
      },
      body: bytes,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('فشل رفع الصورة (${res.statusCode})');
    }
    return '${LibraryConfig.supabaseUrl}/storage/v1/object/public/$bucket/$fileName';
  }
}
