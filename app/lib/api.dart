import 'dart:convert';
import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const base = String.fromEnvironment('API', defaultValue: 'http://localhost:8000');
String? token;
Map<String, dynamic>? user;

Future<dynamic> api(String path, {String method = 'GET', Object? body}) async {
  final req = http.Request(method, Uri.parse('$base$path'));
  req.headers['Content-Type'] = 'application/json';
  if (token != null) req.headers['Authorization'] = 'Bearer $token';
  if (body != null) req.body = jsonEncode(body);
  final res = await http.Response.fromStream(await req.send());
  final data = res.body.isEmpty ? null : jsonDecode(res.body);
  if (res.statusCode >= 400) {
    final d = data?['detail'];
    throw d is String ? d : 'Check what you entered and try again';
  }
  return data;
}

Future<String> deviceId() async {
  final p = await SharedPreferences.getInstance();
  var id = p.getString('device');
  if (id == null) {
    final r = Random.secure();
    id = List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join();
    await p.setString('device', id);
  }
  return id;
}

Future<void> upload(String path, Map<String, XFile> files) async {
  final r = http.MultipartRequest('POST', Uri.parse('$base$path'))..headers['Authorization'] = 'Bearer $token';
  for (final f in files.entries) {
    r.files.add(http.MultipartFile.fromBytes(f.key, await f.value.readAsBytes(), filename: f.value.name));
  }
  if ((await r.send()).statusCode >= 400) throw 'Upload failed. Use JPG or PNG under 5 MB';
}

Future<void> saveSession(Map data) async {
  token = data['token'];
  user = data['user'];
  final p = await SharedPreferences.getInstance();
  await p.setString('session', jsonEncode(data));
}

Future<void> loadSession() async {
  final p = await SharedPreferences.getInstance();
  final s = p.getString('session');
  if (s == null) return;
  final d = jsonDecode(s);
  token = d['token'];
  user = d['user'];
}

Future<void> logout() async {
  token = null;
  user = null;
  (await SharedPreferences.getInstance()).remove('session');
}
