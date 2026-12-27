import 'package:flutter/material.dart';

import '../../../core/widgets/mood_scaffold.dart';
import 'login_screen.dart';
import 'onboarding_preferences_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => MoodScaffold(
    eyebrow: 'Le tourisme selon votre mood',
    title: 'MoodTrip',
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          'assets/images/welcome.jpg',
          height: 300,
          width: double.infinity,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'Une envie. Un mood.\nUne belle escapade.',
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 12),
      const Text(
        'Trouvez les lieux qui vous ressemblent, à votre rythme et à votre budget.',
      ),
      const SizedBox(height: 28),
      FilledButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const OnboardingPreferencesScreen(),
          ),
        ),
        child: const Text("C'est parti"),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        ),
        child: const Text("J'ai déjà un compte"),
      ),
    ],
  );
}
