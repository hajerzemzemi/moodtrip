import 'package:flutter/material.dart';

import '../core/ui.dart';

/// Écran de bienvenue.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(22), children: [
          const Text('LE TOURISME SELON VOTRE MOOD',
              style: TextStyle(color: Palette.coral, fontSize: 11, fontWeight: FontWeight.w700)),
          const Text('MoodTrip',
              style: TextStyle(color: Palette.title, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          HeroPhoto(Photos.sidiBouSaid, height: 320),
          const SizedBox(height: 22),
          const Text('Une envie. Un mood.\nUne belle escapade.',
              style: TextStyle(color: Palette.title, fontSize: 29, height: 1.15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          const Text('Trouvez les lieux qui vous ressemblent, à votre rythme et à votre budget.',
              style: TextStyle(color: Palette.muted, fontSize: 14)),
          const SizedBox(height: 24),
          FilledButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/register'),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('C\'est parti')),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: () => Navigator.pushNamed(context, '/login'),
              child: const Text('J\'ai déjà un compte')),
        ]),
      ),
    );
  }
}
