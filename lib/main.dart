import 'package:flutter/material.dart';

import 'core/db.dart';
import 'core/services.dart';
import 'core/ui.dart';
import 'screens/auth_screen.dart';
import 'screens/destinations_screen.dart';
import 'screens/events_screen.dart';
import 'screens/home_screen.dart';
import 'screens/itineraries_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Db.i.init();
  await Session.init();
  runApp(const MoodTripApp());
}

class MoodTripApp extends StatelessWidget {
  const MoodTripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoodTrip',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      initialRoute: Session.userId == null ? '/welcome' : '/home',
      // Une seule route initiale (sans empiler '/').
      onGenerateInitialRoutes: (name) => [
        MaterialPageRoute(
            builder: (_) => name == '/home' ? const HomeShell() : const WelcomeScreen()),
      ],
      routes: {
        '/welcome': (_) => const WelcomeScreen(),
        '/login': (_) => const AuthScreen(),
        '/register': (_) => const AuthScreen(register: true),
        '/home': (_) => const HomeShell(),
      },
    );
  }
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
