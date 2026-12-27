import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import 'home.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final u = TextEditingController(), p = TextEditingController(), l = TextEditingController(),
      phone = TextEditingController(text: '+260'), code = TextEditingController();
  bool join = false;

  Future<void> submit() => attempt(context, () async {
        await saveSession(await api('/auth/${join ? 'register' : 'login'}',
            method: 'POST', body: {'username': u.text.trim(), 'password': p.text, 'location': l.text.trim(),
              'phone': phone.text.trim(), 'code': code.text.trim(), 'device': await deviceId()}));
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
            const Align(alignment: Alignment.centerLeft, child: CircleAvatar(radius: 40, backgroundColor: yellow,
                child: Icon(Icons.shopping_bag_rounded, size: 40, color: charcoal))),
            const SizedBox(height: 16),
            Text('Buddy', style: Theme.of(context).textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -2)),
            const Text('Meet the people behind the products.'),
            const SizedBox(height: 28),
            TextField(controller: u, decoration: const InputDecoration(labelText: 'Username')),
            const SizedBox(height: 12),
            TextField(controller: p, onSubmitted: (_) => submit(), obscureText: true, decoration: const InputDecoration(labelText: 'Password (8+ characters)')),
            const SizedBox(height: 12),
            if (join) TextField(controller: l, decoration: const InputDecoration(labelText: 'Your area')),
            if (join) ...[
              const SizedBox(height: 12),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
              TextButton(
                  onPressed: () => attempt(context, () => api('/auth/code', method: 'POST', body: {'phone': phone.text.trim()})),
                  child: const Text('Send code')),
              TextField(controller: code, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit code')),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: submit, child: Text(join ? 'Create account' : 'Log in')),
            TextButton(onPressed: () => setState(() => join = !join), child: Text(join ? 'I have an account' : 'Create an account')),
          ])),
        ),
      );
}
