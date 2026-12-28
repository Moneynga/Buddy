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
  const AuthScreen({this.initialWelcome = true, super.key});
  final bool initialWelcome;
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

  late bool showWelcome = widget.initialWelcome;
  bool join = true;
  bool obscure = true;
  bool submitting = false;
  bool gpsLoading = false;
  bool sendingCode = false;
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

    if (!RegExp(r'^\+260\d{9}$').hasMatch(phoneVal)) {
      setState(() => errorText = 'Enter a valid phone number (+260 followed by 9 digits).');
      return;
    }
    if (!emailVal.contains('@')) {
      setState(() => errorText = 'Enter a valid email address.');
      return;
    }

    setState(() => sendingCode = true);
    try {
      await api('/auth/code', method: 'POST', body: {'phone': phoneVal, 'email': emailVal});
      if (mounted) {
        setState(() => codeBanner = '6-digit code sent to your phone and email.');
        _startCooldown();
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
    }

    setState(() => submitting = true);
    try {
      await saveSession(await api('/auth/${join ? 'register' : 'login'}', method: 'POST', body: {
        'username': u.text.trim(),
        'password': p.text,
        if (join) ...{
          'location': area.text.trim(),
          'email': email.text.trim(),
          'phone': phone.text.trim(),
          'code': code.text.trim(),
          'device': await deviceId(),
          ...?gps,
        },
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

  Widget _welcomeView() => Scaffold(
        backgroundColor: const Color(0xFFFFFBEA),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Stack(
              children: [
                Positioned(
                  left: -50,
                  top: -70,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: const BoxDecoration(color: yellow, shape: BoxShape.circle),
                  ),
                ),
                Positioned(
                  left: 165,
                  top: 44,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(color: charcoal, shape: BoxShape.circle),
                  ),
                ),
                Positioned(
                  right: -45,
                  top: 80,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: yellow, width: 14),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        "Let's find your\nBuddy!",
                        style: TextStyle(
                          color: charcoal,
                          fontSize: 42,
                          height: 1.0,
                          letterSpacing: -1.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Search it. Meet the seller. Message them.',
                        style: TextStyle(color: charcoal, fontSize: 15, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: charcoal,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(64, 54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        onPressed: () => setState(() {
                          showWelcome = false;
                          join = true;
                        }),
                        child: const Text('Sign Up'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: charcoal,
                          side: const BorderSide(color: charcoal, width: 2),
                          minimumSize: const Size(64, 54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        onPressed: () => setState(() {
                          showWelcome = false;
                          join = false;
                        }),
                        child: const Text('Log In', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 110),
                    ],
                  ),
                ),
                const Positioned(
                  bottom: 18,
                  left: 0,
                  right: 0,
                  child: Center(child: BuddyMascot(width: 210, filled: true)),
                ),
              ],
            ),
          ),
        ),
      );

  Widget field(
    TextEditingController c,
    String hint, {
    bool secret = false,
    TextInputType? type,
    Widget? suffix,
    int? maxLength,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: secret,
          keyboardType: type,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffix,
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (showWelcome) return _welcomeView();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.chevron_left, size: 28),
                    onPressed: () => setState(() {
                      showWelcome = true;
                      errorText = null;
                    }),
                  ),
                ),
                const Center(child: Logo(60)),
                const SizedBox(height: 6),
                Text(
                  join ? 'Ready to Buddy up?' : 'Welcome back!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
                ),
                const Text(
                  'Meet the people behind the products.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                field(u, join ? 'Choose a username' : 'Username'),
                if (join) ...[
                  field(area, 'Your area, e.g. Matero, Lusaka'),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          icon: gpsLoading
                              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(color: yellow, strokeWidth: 2))
                              : Icon(gps == null ? Icons.my_location : Icons.check_circle, size: 17),
                          label: Text(gps == null ? 'Use GPS' : 'GPS added', style: const TextStyle(fontSize: 13)),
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
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
                          icon: Icon(picture == null ? Icons.add_a_photo_outlined : Icons.check, size: 16),
                          onPressed: () async {
                            final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 80);
                            if (x != null && mounted) setState(() => picture = x);
                          },
                          label: Text(
                            picture == null ? 'Photo (optional)' : 'Photo added',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                field(
                  p,
                  join ? 'Password (8+ characters)' : 'Password',
                  secret: obscure,
                  suffix: IconButton(
                    icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, color: Colors.white60, size: 20),
                    onPressed: () => setState(() => obscure = !obscure),
                  ),
                ),
                if (join) ...[
                  field(email, 'Email address', type: TextInputType.emailAddress),
                  field(phone, 'Phone number (+260...)', type: TextInputType.phone),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: code,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            hintText: '6-digit code',
                            counterText: '',
                            contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: (sendingCode || cooldown > 0) ? null : _sendCode,
                        child: Text(
                          sendingCode
                              ? 'Sending...'
                              : cooldown > 0
                                  ? '${cooldown}s'
                                  : 'Send code',
                        ),
                      ),
                    ],
                  ),
                  if (codeBanner != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: yellow.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(codeBanner!, textAlign: TextAlign.center, style: const TextStyle(color: yellow, fontSize: 12)),
                    ),
                  const SizedBox(height: 10),
                ],
                if (errorText != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(errorText!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                  onPressed: submitting ? null : submit,
                  child: submitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: charcoal, strokeWidth: 2.5))
                      : Text(join ? 'Create account' : 'Log in'),
                ),
                if (!join)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => open(context, const ForgotPasswordScreen()),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Google sign-in requires OAuth client ID configuration')),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GoogleLogo(size: 19),
                      SizedBox(width: 10),
                      Text('Continue with Google'),
                    ],
                  ),
                ),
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
}
