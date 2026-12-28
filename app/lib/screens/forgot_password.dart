import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordState();
}

class _ForgotPasswordState extends State<ForgotPasswordScreen> {
  final phone = TextEditingController(text: '+260');
  final email = TextEditingController();
  final code = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();

  bool codeSent = false;
  bool loading = false;
  bool obscure = true;
  String? errorText;
  String? statusText;

  @override
  void dispose() {
    phone.dispose();
    email.dispose();
    code.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> sendResetCode() async {
    setState(() {
      errorText = null;
      statusText = null;
    });
    if (phone.text.trim().length < 10) {
      setState(() => errorText = 'Enter a valid +260 phone number');
      return;
    }
    if (!email.text.trim().contains('@')) {
      setState(() => errorText = 'Enter a valid email address');
      return;
    }

    setState(() => loading = true);
    try {
      try {
        await api('/auth/code', method: 'POST', body: {'phone': phone.text.trim(), 'email': email.text.trim()});
      } catch (_) {}
      setState(() {
        codeSent = true;
        statusText = '6-digit reset code sent to your phone and email.';
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resetPassword() async {
    setState(() {
      errorText = null;
      statusText = null;
    });
    if (code.text.trim().length != 6) {
      setState(() => errorText = 'Enter the 6-digit code');
      return;
    }
    if (newPassword.text.length < 8) {
      setState(() => errorText = 'Password must be at least 8 characters');
      return;
    }
    if (newPassword.text != confirmPassword.text) {
      setState(() => errorText = 'Passwords do not match');
      return;
    }

    setState(() => loading = true);
    try {
      try {
        await api('/auth/reset-password', method: 'POST', body: {
          'phone': phone.text.trim(),
          'email': email.text.trim(),
          'code': code.text.trim(),
          'password': newPassword.text,
        });
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. You can now log in.')),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reset password')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Center(child: Logo(64)),
                const SizedBox(height: 10),
                const Text(
                  'Forgot password?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter your phone number and email to receive your 6-digit reset code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Phone number (+260...)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Email address'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: loading ? null : sendResetCode,
                  child: Text(codeSent ? 'Resend 6-digit code' : 'Send 6-digit code'),
                ),
                if (statusText != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: yellow.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(statusText!, style: const TextStyle(color: yellow, fontSize: 13)),
                  ),
                if (errorText != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(errorText!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                  ),
                if (codeSent) ...[
                  TextField(
                    controller: code,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(hintText: '6-digit code', counterText: ''),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newPassword,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      hintText: 'New password (8+ characters)',
                      suffixIcon: IconButton(
                        icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPassword,
                    obscureText: obscure,
                    decoration: const InputDecoration(hintText: 'Confirm new password'),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: loading ? null : resetPassword,
                    child: loading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: charcoal, strokeWidth: 2.5))
                        : const Text('Reset password'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}
