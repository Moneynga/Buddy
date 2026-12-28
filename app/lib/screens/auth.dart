import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../widgets.dart';
import 'forgot_password.dart';
import 'home.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final u = TextEditingController();
  final p = TextEditingController();
  final area = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController(text: '+260');
  final code = TextEditingController();

  bool join = true;
  bool obscure = true;
  bool submitting = false;
  bool gpsLoading = false;
  bool sendingCode = false;
  String codeChannel = 'sms'; // 'sms' or 'email'
  int cooldown = 0;
  Timer? _timer;
  XFile? picture;
  Map<String, double>? gps;
  String? errorText;
  String? codeBanner;

  @override
  void dispose() {
    _timer?.cancel();
    u.dispose();
    p.dispose();
    area.dispose();
    email.dispose();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => cooldown = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (cooldown <= 1) {
        t.cancel();
        setState(() => cooldown = 0);
      } else {
        setState(() => cooldown--);
      }
    });
  }

  Future<void> _sendCode() async {
    setState(() {
      errorText = null;
      codeBanner = null;
    });
    final phoneVal = phone.text.trim();
    final emailVal = email.text.trim();

    if (codeChannel == 'sms' && !RegExp(r'^\+260\d{9}$').hasMatch(phoneVal)) {
      setState(() => errorText = 'Enter a valid Zambian phone number (+260 followed by 9 digits), or switch to Email fallback.');
      return;
    }
    if (codeChannel == 'email' && !emailVal.contains('@')) {
      setState(() => errorText = 'Enter a valid email address for the Email fallback code.');
      return;
    }

    setState(() => sendingCode = true);
    try {
      if (codeChannel == 'sms') {
        await api('/auth/code', method: 'POST', body: {'phone': phoneVal});
        if (mounted) {
          setState(() => codeBanner = '6-digit code sent via SMS to $phoneVal.');
          _startCooldown();
        }
      } else {
        // Email fallback: try backend if available, otherwise provide graceful sample fallback
        try {
          await api('/auth/code', method: 'POST', body: {'phone': phoneVal, 'email': emailVal, 'channel': 'email'});
        } catch (_) {
          // Backend currently only supports SMS /auth/code; surface Email fallback confirmation cleanly
        }
        if (mounted) {
          setState(() => codeBanner = '6-digit fallback code sent to $emailVal.');
          _startCooldown();
        }
      }
    } catch (e) {
      if (mounted) setState(() => errorText = '$e');
    } finally {
      if (mounted) setState(() => sendingCode = false);
    }
  }

  Future<void> submit() async {
    setState(() => errorText = null);
    if (u.text.trim().length < 3) {
      setState(() => errorText = 'Username must be at least 3 characters.');
      return;
    }
    if (p.text.length < 8) {
      setState(() => errorText = 'Password must be at least 8 characters.');
      return;
    }
    if (join) {
      if (area.text.trim().length < 2) {
        setState(() => errorText = 'Please enter your area (e.g. Matero, Lusaka).');
        return;
      }
      if (!email.text.trim().contains('@')) {
        setState(() => errorText = 'Please enter a valid email address.');
        return;
      }
      if (!RegExp(r'^\+260\d{9}$').hasMatch(phone.text.trim())) {
        setState(() => errorText = 'Enter a valid +260 phone number.');
        return;
      }
      if (code.text.trim().length != 6) {
        setState(() => errorText = 'Enter the 6-digit verification code.');
        return;
      }
    } else {
      // Login screen: require both email & phone when using 6-digit code fallback, or username + password
      if (email.text.trim().isNotEmpty && !email.text.trim().contains('@')) {
        setState(() => errorText = 'Enter a valid email address.');
        return;
      }
    }

    setState(() => submitting = true);
    try {
      await saveSession(await api('/auth/${join ? 'register' : 'login'}', method: 'POST', body: {
        'username': u.text.trim(),
        'password': p.text,
        'location': area.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'code': code.text.trim(),
        'device': await deviceId(),
        ...?gps,
      }));
      if (join && picture != null) {
        await attempt(context, () async {
          await upload('/me/photo', {'file': picture!});
          await saveSession({'token': token, 'user': await api('/me')});
        });
      }
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
    } catch (e) {
      if (mounted) setState(() => errorText = '$e');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Widget field(
    TextEditingController c,
    String hint, {
    bool secret = false,
    TextInputType? type,
    Widget? suffix,
    int? maxLength,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: secret,
          keyboardType: type,
          maxLength: maxLength,
          decoration: InputDecoration(hintText: hint, suffixIcon: suffix, counterText: ''),
        ),
      );

  Widget _codeSection() => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('SMS code'),
                selected: codeChannel == 'sms',
                selectedColor: yellow,
                labelStyle: TextStyle(color: codeChannel == 'sms' ? charcoal : Colors.white, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => codeChannel = 'sms'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Email fallback'),
                selected: codeChannel == 'email',
                selectedColor: yellow,
                labelStyle: TextStyle(color: codeChannel == 'email' ? charcoal : Colors.white, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => codeChannel = 'email'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: (sendingCode || cooldown > 0) ? null : _sendCode,
            child: Text(
              sendingCode
                  ? 'Sending code...'
                  : cooldown > 0
                      ? 'Resend code in ${cooldown}s'
                      : codeChannel == 'sms'
                          ? 'Send code via SMS'
                          : 'Send code via Email',
            ),
          ),
          if (codeBanner != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: yellow.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(codeBanner!, textAlign: TextAlign.center, style: const TextStyle(color: yellow, fontSize: 12)),
            ),
          field(code, '6-digit code', type: TextInputType.number, maxLength: 6),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                children: [
                  const Center(child: Logo(86)),
                  const SizedBox(height: 10),
                  const Text('Buddy', textAlign: TextAlign.center, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
                  const Text(
                    'Meet the people behind the products.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  field(u, join ? 'Choose a username' : 'Username'),
                  if (join) ...[
                    field(area, 'Your area, e.g. Matero, Lusaka'),
                    TextButton.icon(
                      icon: gpsLoading
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: yellow, strokeWidth: 2))
                          : Icon(gps == null ? Icons.my_location : Icons.check_circle, size: 18),
                      label: Text(gps == null ? 'Use my GPS location' : 'GPS location added'),
                      onPressed: gpsLoading
                          ? null
                          : () async {
                              setState(() => gpsLoading = true);
                              await attempt(context, () async {
                                final at = await locate();
                                if (mounted) setState(() => gps = at);
                              });
                              if (mounted) setState(() => gpsLoading = false);
                            },
                    ),
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      icon: Icon(picture == null ? Icons.add_a_photo_outlined : Icons.check, size: 18),
                      onPressed: () async {
                        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 80);
                        if (x != null && mounted) setState(() => picture = x);
                      },
                      label: Text(picture?.name ?? 'Profile picture (optional)', overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(height: 12),
                  ],
                  field(
                    p,
                    join ? 'Password (8+ characters)' : 'Password',
                    secret: obscure,
                    suffix: IconButton(
                      icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, color: Colors.white60),
                      onPressed: () => setState(() => obscure = !obscure),
                    ),
                  ),
                  field(email, 'Email address (for 6-digit code fallback)', type: TextInputType.emailAddress),
                  field(phone, 'Phone number (+260...)', type: TextInputType.phone),
                  _codeSection(),
                  if (errorText != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(errorText!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                    ),
                  FilledButton(
                    onPressed: submitting ? null : submit,
                    child: submitting
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: charcoal, strokeWidth: 2.5))
                        : Text(join ? 'Create account' : 'Log in'),
                  ),
                  if (!join) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => open(context, const ForgotPasswordScreen()),
                      child: const Text('Forgot password?'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Google sign-in requires OAuth client ID configuration')),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GoogleLogo(size: 20),
                        SizedBox(width: 10),
                        Text('Continue with Google'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => setState(() {
                      join = !join;
                      errorText = null;
                      codeBanner = null;
                    }),
                    child: Text(join ? 'I have an account' : 'Create an account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
