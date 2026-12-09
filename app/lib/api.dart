import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Alamat server Laravel.
/// - HP dengan kabel USB (adb reverse): 'http://127.0.0.1:8000/api'
/// - HP lewat Wi-Fi/hotspot: alamat IP laptop, contoh 'http://192.168.1.10:8000/api'
/// - Kosongkan ('') untuk alamat otomatis (Chrome / emulator Android).
const String kServer = '';

String get baseUrl => kServer.isNotEmpty
    ? kServer
    : 'http://127.0.0.1:8000/api';

class ApiException implements Exception {
  final String message;
  final bool offline;
  ApiException(this.message, {this.offline = false});
  @override
  String toString() => message;
}

/// File yang akan diunggah (foto produk, bukti bayar, foto kategori, banner).
class Upload {
  final String field, name;
  final Uint8List bytes;
  Upload(this.field, this.name, this.bytes);
}

class Api {
  static String? token;

  // Menampilkan alamat yang dipakai dan penyebab aslinya supaya mudah dicari masalahnya.
  static ApiException _offline(Object e) =>
      ApiException('Tidak bisa terhubung ke server.\nAlamat: $baseUrl\nDetail: $e', offline: true);

  static dynamic _parse(http.Response res) {
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 400) {
      var msg = 'Terjadi kesalahan (${res.statusCode})';
      if (data is Map) {
        if (data['errors'] is Map && (data['errors'] as Map).isNotEmpty) {
          msg = ((data['errors'] as Map).values.first as List).first.toString();
        } else if (data['message'] != null) {
          msg = data['message'].toString();
        }
      }
      throw ApiException(msg);
    }
    return data;
  }

  static Future<dynamic> call(String method, String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final enc = body == null ? null : jsonEncode(body);

    http.Response res;
    try {
      final request = switch (method) {
        'POST' => http.post(uri, headers: headers, body: enc),
        'PATCH' => http.patch(uri, headers: headers, body: enc),
        'DELETE' => http.delete(uri, headers: headers, body: enc),
        _ => http.get(uri, headers: headers),
      };
      res = await request.timeout(const Duration(seconds: 15)); // jangan menunggu tanpa batas
    } catch (e) {
      throw _offline(e);
    }
    return _parse(res);
  }

  /// Kirim form dengan file (multipart).
  static Future<dynamic> upload(String path, Map<String, String> fields, List<Upload> files) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..headers.addAll({'Accept': 'application/json', if (token != null) 'Authorization': 'Bearer $token'})
      ..fields.addAll(fields);
    for (final f in files) {
      req.files.add(http.MultipartFile.fromBytes(f.field, f.bytes, filename: f.name));
    }
    http.Response res;
    try {
      final streamed = await req.send().timeout(const Duration(seconds: 60));
      res = await http.Response.fromStream(streamed);
    } catch (e) {
      throw _offline(e);
    }
    return _parse(res);
  }

  static Future<dynamic> get(String path) => call('GET', path);
  static Future<dynamic> post(String path, Map<String, dynamic> body) => call('POST', path, body: body);
  static Future<dynamic> patch(String path) => call('PATCH', path, body: {});
  static Future<dynamic> delete(String path) => call('DELETE', path);
}