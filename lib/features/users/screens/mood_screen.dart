import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../models/mood.dart';
import '../models/user_models.dart';
import '../widgets/async_action.dart';
import '../widgets/mood_picker.dart';
import 'mood_history_screen.dart';

/// Choix des moods, au toucher ou en inclinant le téléphone.
class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> with AsyncAction {
  bool _tilting = false;
  bool _usedTilt = false;
  Set<Mood> _selected = const {};

  Future<void> _confirm() async {
    final session = context.read<SessionController>();
    final source = _usedTilt ? MoodSource.tilt : MoodSource.touch;
    if (await run(() => session.addMoods(_selected, source)) && mounted) {
      showMessage(context, 'Enregistré : ${moodsLabel(_selected)}.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    // Aperçu : les couleurs se mélangent pendant le choix.
    final preview = _selected.isEmpty
        ? session.themeMoods
        : session.preference.theme.resolve(_selected);
    return AnimatedTheme(
      data: AppTheme.of(AppPalette.blend(preview)),
      child: MoodScaffold(
        eyebrow: _tilting ? 'Gyroscope' : "À l'écoute de vos envies",
        title: _tilting ? 'Inclinez vers vos envies' : 'Votre mood du jour',
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoicePill(
                label: 'Au toucher',
                selected: !_tilting,
                onTap: () => setState(() => _tilting = false),
              ),
              ChoicePill(
                label: 'En inclinant',
                selected: _tilting,
                onTap: () => setState(() => _tilting = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Choisissez un ou plusieurs moods, ou aucun\u00A0: les propositions '
            "s'adaptent à vos envies.",
          ),
          const SizedBox(height: 16),
          MoodPicker(
            selected: _selected,
            onChanged: (moods) => setState(() {
              _selected = moods;
              if (moods.isEmpty) _usedTilt = false;
            }),
            tilting: _tilting,
            onTiltPick: () => _usedTilt = true,
            onUseTouch: () => setState(() => _tilting = false),
          ),
          const SizedBox(height: 8),
          if (error != null) ...[
            Notice(error!, isError: true),
            const SizedBox(height: 12),
          ],
          BusyButton(
            label: switch (_selected.length) {
              0 => 'Continuer sans mood',
              1 => 'Valider mon mood',
              final count => 'Valider mes $count moods',
            },
            busy: busy,
            onPressed: _confirm,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const MoodHistoryScreen(),
              ),
            ),
            child: const Text('Voir mon historique de moods'),
          ),
        ],
      ),
    );
  }
}
