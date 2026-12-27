import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../models/user_models.dart';
import '../widgets/mood_picker.dart';
import '../widgets/preference_fields.dart';
import 'register_screen.dart';

class OnboardingPreferencesScreen extends StatefulWidget {
  const OnboardingPreferencesScreen({super.key});

  @override
  State<OnboardingPreferencesScreen> createState() =>
      _OnboardingPreferencesScreenState();
}

class _OnboardingPreferencesScreenState
    extends State<OnboardingPreferencesScreen> {
  UserPreference _preference = const UserPreference();

  @override
  Widget build(BuildContext context) => MoodScaffold(
    eyebrow: 'Votre univers',
    title: 'À chacun son voyage',
    children: [
      const Text(
        'Choisissez ce qui vous fait vibrer. Vos envies pourront toujours évoluer.',
      ),
      const SizedBox(height: 16),
      MoodPicker(
        selected: _preference.moods,
        onChanged: (moods) =>
            setState(() => _preference = _preference.copyWith(moods: moods)),
      ),
      const SectionTitle('Votre budget par jour'),
      BudgetSelector(
        value: _preference.budget,
        onChanged: (budget) =>
            setState(() => _preference = _preference.copyWith(budget: budget)),
      ),
      const SizedBox(height: 16),
      const Notice(
        'Vos choix servent uniquement à personnaliser les recommandations.',
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RegisterScreen(preference: _preference),
          ),
        ),
        child: const Text('Créer mon compte'),
      ),
    ],
  );
}
