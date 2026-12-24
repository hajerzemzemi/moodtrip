import 'package:flutter/material.dart';

import 'core/db.dart';
import 'core/services.dart';
import 'screens/auth_screen.dart';
import 'screens/destinations_screen.dart';
import 'screens/events_screen.dart';
import 'screens/itineraries_screen.dart';
import 'screens/mood_screen.dart';
import 'screens/surprise_screen.dart';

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
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF7C3AED),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      initialRoute: Session.userId == null ? '/auth' : '/home',
      routes: {
        '/auth': (_) => const AuthScreen(),
        '/home': (_) => const HomeShell(),
      },
    );
  }
}

/// Navigation commune : un onglet par module.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  static const _pages = <Widget>[
    MoodScreen(),
    DestinationsScreen(),
    EventsScreen(),
    ItinerariesScreen(),
    SurpriseScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _i, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mood), label: 'Mood'),
          NavigationDestination(icon: Icon(Icons.place), label: 'Destinations'),
          NavigationDestination(icon: Icon(Icons.event), label: 'Événements'),
          NavigationDestination(icon: Icon(Icons.route), label: 'Itinéraires'),
          NavigationDestination(icon: Icon(Icons.casino), label: 'Surprise'),
        ],
      ),
    );
  }
}
