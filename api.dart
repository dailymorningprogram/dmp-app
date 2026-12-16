import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}

class Api {
  static const base = 'https://dmp.krsnasakti.in';

  static Future<Map<String, dynamic>> _call(String method, String path, {Map<String, dynamic>? body}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ApiError('Please sign in.');
    final token = await user.getIdToken();
    final uri = Uri.parse('$base$path');
    final headers = {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
    http.Response r;
    try {
      switch (method) {
        case 'POST':
          r = await http.post(uri, headers: headers, body: jsonEncode(body ?? {}));
          break;
        case 'PUT':
          r = await http.put(uri, headers: headers, body: jsonEncode(body ?? {}));
          break;
        case 'DELETE':
          r = await http.delete(uri, headers: headers);
          break;
        default:
          r = await http.get(uri, headers: headers);
      }
    } catch (e) {
      throw ApiError('Cannot reach the server. Please check your internet.');
    }
    Map<String, dynamic> data = {};
    if (r.body.isNotEmpty) {
      try {
        data = jsonDecode(r.body) as Map<String, dynamic>;
      } catch (e) {
        throw ApiError('Unexpected reply from the server (${r.statusCode}).');
      }
    }
    if (r.statusCode >= 400) throw ApiError(data['error']?.toString() ?? 'Error ${r.statusCode}');
    return data;
  }

  static Future<Map<String, dynamic>> session() => _call('POST', '/api/session');
  static Future<Map<String, dynamic>> saveProfile(Map<String, dynamic> body) => _call('PUT', '/api/me', body: body);
  static Future<Map<String, dynamic>> programs() => _call('GET', '/api/programs');
  static Future<Map<String, dynamic>> join(int id) => _call('POST', '/api/programs/$id/join');
  static Future<Map<String, dynamic>> schedule(int id, String from, String to) =>
      _call('GET', '/api/programs/$id/schedule?from=$from&to=$to');
  static Future<Map<String, dynamic>> requests(int id) => _call('GET', '/api/programs/$id/requests');
  static Future<Map<String, dynamic>> decide(int id, int userId, String decision) =>
      _call('POST', '/api/programs/$id/requests/$userId', body: {'decision': decision});
  static Future<Map<String, dynamic>> saveSchedule(int id, String date, List<Map<String, dynamic>> items) =>
      _call('PUT', '/api/programs/$id/schedule/$date', body: {'items': items});
  static Future<Map<String, dynamic>> invite(String phone) => _call('POST', '/api/invites', body: {'phone': phone});
  static Future<Map<String, dynamic>> invites() => _call('GET', '/api/invites');
  static Future<Map<String, dynamic>> deleteAccount() => _call('DELETE', '/api/me');
}

String two(int n) => n.toString().padLeft(2, '0');
String ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
