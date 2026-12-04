import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'services/local_db.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDB.instance.init();
  final user = await LocalDB.instance.getCurrentUser();
  runApp(StudySparkApp(initialUser: user));
}

class StudySparkApp extends StatefulWidget {
  final Map<String, dynamic>? initialUser;
  const StudySparkApp({super.key, this.initialUser});

  static _StudySparkAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_StudySparkAppState>();

  @override
  State<StudySparkApp> createState() => _StudySparkAppState();
}

class _StudySparkAppState extends State<StudySparkApp> {
  Locale _locale = const Locale('ar');
  bool _darkMode = false;

  void setLocale(Locale loc) => setState(() => _locale = loc);
  void toggleTheme() => setState(() => _darkMode = !_darkMode);

  @override
  Widget build(BuildContext context) {
    final baseLight = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C2BD9),
        primary: const Color(0xFF6C2BD9),
        secondary: const Color(0xFFFF6B35),
        tertiary: const Color(0xFF00B4D8),
        surface: const Color(0xFFF8F7FF),
      ),
      textTheme: GoogleFonts.cairoTextTheme(),
    );

    final baseDark = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8B5CF6),
        brightness: Brightness.dark,
        primary: const Color(0xFF8B5CF6),
        secondary: const Color(0xFFFF8C42),
        tertiary: const Color(0xFF38BDF8),
      ),
      textTheme: GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'StudySpark',
      locale: _locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: baseLight,
      darkTheme: baseDark,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      home: widget.initialUser == null ? const AuthScreen() : const HomeShell(),
    );
  }
}
