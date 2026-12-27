import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/app_check.dart';
import 'core/db.dart';
import 'core/session/session_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/users/data/gemini_day_analyzer.dart';
import 'features/users/data/sqlite.dart';
import 'features/users/logic/day_analyzer.dart';
import 'features/users/models/mood.dart';
import 'features/users/screens/profile_screen.dart';
import 'features/users/screens/welcome_screen.dart';
import 'firebase_options.dart';
import 'screens/destinations_screen.dart';
import 'screens/events_screen.dart';
import 'screens/home_screen.dart';
import 'screens/itineraries_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  await Db.i.init();
  final session = SessionController(
    auth: SqliteAuthService(),
    repository: SqliteUserRepository(),
  );
  await session.start();
  runApp(MoodTripApp(session: session, dayAnalyzer: await _createDayAnalyzer()));
}

/// Firebase sert uniquement à l'IA ; sans lui, l'analyse se fait par mots-clés.
Future<DayAnalyzer> _createDayAnalyzer() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await activateAppCheck();
    return FallbackDayAnalyzer(GeminiDayAnalyzer());
  } catch (e) {
    debugPrint('IA non configurée : $e');
    return const KeywordDayAnalyzer();
  }
}

class MoodTripApp extends StatelessWidget {
  const MoodTripApp({
    super.key,
    required this.session,
    this.dayAnalyzer = const KeywordDayAnalyzer(),
  });
  final SessionController session;
  final DayAnalyzer dayAnalyzer;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      Provider.value(value: dayAnalyzer),
    ],
    child: Selector<SessionController, Set<Mood>>(
      selector: (_, session) => session.themeMoods,
      shouldRebuild: (a, b) => !listEquals([...a], [...b]),
      builder: (_, moods, _) => MaterialApp(
        title: 'MoodTrip',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(AppPalette.blend(moods)),
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const _SessionGate(),
      ),
    ),
  );
}

/// Accueil public ou application, selon la connexion.
class _SessionGate extends StatelessWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context) =>
      switch (context.select((SessionController s) => s.status)) {
        SessionStatus.loading => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        SessionStatus.signedOut => const WelcomeScreen(),
        SessionStatus.signedIn => const HomeShell(),
      };
}

/// Navigation commune : Accueil, Explorer, Activités, Itinéraires, Profil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    // Chaque onglet est reconstruit à l'ouverture : les données restent à jour.
    final page = switch (_i) {
      0 => HomeScreen(onExplore: () => setState(() => _i = 1)),
      1 => const DestinationsScreen(),
      2 => const EventsScreen(),
      3 => const ItinerariesScreen(),
      _ => const ProfileScreen(),
    };
    return Scaffold(
      body: page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Explorer'),
          NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: 'Activités'),
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Itinéraires'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
