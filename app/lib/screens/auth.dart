import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../widgets.dart';
import 'home.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final u = TextEditingController(), p = TextEditingController(), area = TextEditingController(),
      phone = TextEditingController(text: '+260'), code = TextEditingController();
  bool join = true;
  XFile? picture;
  Map<String, double>? gps;

  Future<void> submit() => attempt(context, () async {
        await saveSession(await api('/auth/${join ? 'register' : 'login'}', method: 'POST', body: {
          'username': u.text.trim(), 'password': p.text, 'location': area.text.trim(),
          'phone': phone.text.trim(), 'code': code.text.trim(), 'device': await deviceId(), ...?gps,
        }));
        if (join && picture != null) {
          await attempt(context, () async {
            await upload('/me/photo', {'file': picture!});
            await saveSession({'token': token, 'user': await api('/me')});
          });
        }
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      });

  Widget field(TextEditingController c, String hint, {bool secret = false, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, obscureText: secret, keyboardType: type, decoration: InputDecoration(hintText: hint)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 430), child: ListView(padding: const EdgeInsets.all(20), children: [
          const Center(child: Logo(100)),
          const Text('Buddy', textAlign: TextAlign.center, style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
          const Text('Meet the people behind the products.', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          field(u, join ? 'Choose a username' : 'Username'),
          if (join) ...[
            field(area, 'Your area, e.g. Matero, Lusaka'),
            TextButton.icon(
              icon: Icon(gps == null ? Icons.my_location : Icons.check),
              label: Text(gps == null ? 'Use my GPS location' : 'GPS location added'),
              onPressed: () => attempt(context, () async {
                final at = await locate();
                setState(() => gps = at);
              }),
            ),
            OutlinedButton(
              onPressed: () async {
                final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 80);
                setState(() => picture = x);
              },
              child: Text(picture?.name ?? 'Profile picture (optional)'),
            ),
            const SizedBox(height: 12),
          ],
          field(p, 'Password (8+ characters)', secret: true),
          if (join) ...[
            field(phone, 'Phone number', type: TextInputType.phone),
            TextButton(onPressed: () => attempt(context, () => api('/auth/code', method: 'POST', body: {'phone': phone.text.trim()})), child: const Text('Send code')),
            field(code, '6-digit code', type: TextInputType.number),
          ],
          FilledButton(onPressed: submit, child: Text(join ? 'Create account' : 'Log in')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const FaIcon(FontAwesomeIcons.google, size: 18),
            label: const Text('Continue with Google'),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Google sign-in isn’t set up yet'))),
          ),
          TextButton(onPressed: () => setState(() => join = !join), child: Text(join ? 'I have an account' : 'Create an account')),
        ]))),
      );
}
