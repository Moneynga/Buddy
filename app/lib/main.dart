import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'api.dart';
import 'screens/auth.dart';
import 'screens/home.dart';

const yellow = Color(0xFFFFD60A);
const charcoal = Color(0xFF141416);
const softDark = Color(0xFF232327);
const softLight = Color(0xFFF4F4F2);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadSession();
  runApp(const Buddy());
}

IconThemeData _navIcon(Set<WidgetState> s) =>
    IconThemeData(color: s.contains(WidgetState.selected) ? charcoal : Colors.white70);

ThemeData theme(Brightness b) {
  final t = ThemeData(
    brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: yellow, brightness: b).copyWith(
      primary: yellow,
      onPrimary: charcoal,
      surface: b == Brightness.dark ? charcoal : Colors.white,
    ),
  );
  final dark = b == Brightness.dark;
  final surface = dark ? charcoal : Colors.white;
  final soft = dark ? softDark : softLight;
  const pill = StadiumBorder();
  const bold = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  final round = OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none);
  final focusedRound = OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: const BorderSide(color: yellow, width: 1.5),
  );
  return t.copyWith(
    scaffoldBackgroundColor: surface,
    textTheme: GoogleFonts.outfitTextTheme(t.textTheme),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? yellow : charcoal,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: pill,
        side: BorderSide(color: dark ? Colors.white38 : Colors.black26),
        foregroundColor: dark ? Colors.white : charcoal,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    appBarTheme: AppBarTheme(backgroundColor: surface, scrolledUnderElevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: soft,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: round,
      enabledBorder: round,
      focusedBorder: focusedRound,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        backgroundColor: yellow,
        foregroundColor: charcoal,
        shape: pill,
        textStyle: bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: yellow,
      foregroundColor: charcoal,
      shape: pill,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: charcoal,
      indicatorColor: yellow,
      labelTextStyle: const WidgetStatePropertyAll(TextStyle(color: Colors.white, fontSize: 12)),
      iconTheme: WidgetStateProperty.resolveWith(_navIcon),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    cardTheme: CardThemeData(
      color: dark ? softDark : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 0,
    ),
  );
}

class Buddy extends StatelessWidget {
  const Buddy({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Buddy',
        debugShowCheckedModeBanner: false,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: token == null ? const AuthScreen() : const HomeScreen(),
      );
}

void open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

Future<void> attempt(BuildContext c, Future<void> Function() f) async {
  try {
    await f();
  } catch (e) {
    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));
  }
}
