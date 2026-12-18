import 'dart:convert';
import 'dart:typed_data';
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

  // Profile pictures, kept in memory once fetched.
  static final Map<int, Future<Uint8List?>> _photos = {};
  static void forgetPhoto(int id) => _photos.remove(id);
  static Future<Uint8List?> photoBytes(int id) => _photos.putIfAbsent(id, () async {
        try {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) return null;
          final token = await user.getIdToken();
          final r = await http.get(Uri.parse('$base/api/photo/$id'), headers: {'Authorization': 'Bearer $token'});
          return r.statusCode == 200 ? r.bodyBytes : null;
        } catch (e) {
          return null;
        }
      });

  static Future<Map<String, dynamic>> template(int id) => _call('GET', '/api/programs/$id/template');
  static Future<Map<String, dynamic>> saveTemplate(int id, List<Map<String, dynamic>> items) =>
      _call('PUT', '/api/programs/$id/template', body: {'items': items});
  static Future<Map<String, dynamic>> copySchedule(int id, String start, String end, List<Map<String, dynamic>> items) =>
      _call('POST', '/api/programs/$id/schedule-copy', body: {'start': start, 'end': end, 'items': items});
  static Future<Map<String, dynamic>> leaderboard(int pid, String period) => _call('GET', '/api/leaderboard?program_id=$pid&period=$period');
  static Future<Map<String, dynamic>> sadhana(int? pid) => _call('GET', pid == null ? '/api/sadhana' : '/api/sadhana?program_id=$pid');
  static Future<Map<String, dynamic>> addSampleData() => _call('POST', '/api/admin/sample-data');
  static Future<Map<String, dynamic>> removeSampleData() => _call('DELETE', '/api/admin/sample-data');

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
  static Future<Map<String, dynamic>> invite(String phone, int? programId) =>
      _call('POST', '/api/invites', body: {'phone': phone, 'program_id': programId});
  static Future<Map<String, dynamic>> invites() => _call('GET', '/api/invites');
  static Future<Map<String, dynamic>> courses(int pid) => _call('GET', '/api/programs/$pid/courses');
  static Future<Map<String, dynamic>> addCourse(int pid, String title) => _call('POST', '/api/programs/$pid/courses', body: {'title': title});
  static Future<Map<String, dynamic>> deleteCourse(int id) => _call('DELETE', '/api/courses/$id');
  static Future<Map<String, dynamic>> recordings(int cid) => _call('GET', '/api/courses/$cid/recordings');
  static Future<Map<String, dynamic>> addRecording(int cid, Map<String, dynamic> b) => _call('POST', '/api/courses/$cid/recordings', body: b);
  static Future<Map<String, dynamic>> deleteRecording(int id) => _call('DELETE', '/api/recordings/$id');
  static Future<Map<String, dynamic>> materials(int cid) => _call('GET', '/api/courses/$cid/materials');
  static Future<Map<String, dynamic>> addMaterial(int cid, Map<String, dynamic> b) => _call('POST', '/api/courses/$cid/materials', body: b);
  static Future<Map<String, dynamic>> deleteMaterial(int id) => _call('DELETE', '/api/materials/$id');
  static Future<Map<String, dynamic>> participants(int pid) => _call('GET', '/api/programs/$pid/participants');
  static Future<Map<String, dynamic>> setRole(int pid, int userId, String role) =>
      _call('POST', '/api/programs/$pid/roles', body: {'user_id': userId, 'role': role});
  static Future<Map<String, dynamic>> notifications() => _call('GET', '/api/notifications');
  static Future<Map<String, dynamic>> markRead(int id) => _call('POST', '/api/notifications/$id/read');
  static Future<Map<String, dynamic>> sentNotifications() => _call('GET', '/api/notifications/sent');
  static Future<Map<String, dynamic>> sendNotification(Map<String, dynamic> b) => _call('POST', '/api/notifications', body: b);
  static Future<Map<String, dynamic>> registerToken(String token) => _call('PUT', '/api/me/token', body: {'token': token});
  static Future<Map<String, dynamic>> celebrations() => _call('GET', '/api/today-celebrations');
  static Future<Map<String, dynamic>> mySessions() => _call('GET', '/api/my-sessions');
  static Future<Map<String, dynamic>> preachers() => _call('GET', '/api/preachers');
  static Future<Map<String, dynamic>> addPreacher(String email, String name) => _call('POST', '/api/preachers', body: {'email': email, 'name': name});
  static Future<Map<String, dynamic>> removePreacher(String email) => _call('DELETE', '/api/preachers/${Uri.encodeComponent(email)}');
  static Future<Map<String, dynamic>> sendFeedback(Map<String, dynamic> b) => _call('POST', '/api/feedback', body: b);
  static Future<Map<String, dynamic>> myFeedback() => _call('GET', '/api/feedback/mine');
  static Future<Map<String, dynamic>> feedbackInbox() => _call('GET', '/api/feedback/inbox');
  static Future<Map<String, dynamic>> feedbackThread(int id) => _call('GET', '/api/feedback/$id');
  static Future<Map<String, dynamic>> replyFeedback(int id, String body) => _call('POST', '/api/feedback/$id/reply', body: {'body': body});
  static Future<Map<String, dynamic>> deleteAccount() => _call('DELETE', '/api/me');
}

String two(int n) => n.toString().padLeft(2, '0');
String ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
