import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../logic/day_analyzer.dart';
import '../models/mood.dart';
import '../models/user_models.dart';
import '../widgets/async_action.dart';
import '../widgets/mood_picker.dart';

/// L'utilisateur raconte sa journée ; l'assistant choisit ses moods, qu'il
/// peut corriger avant de valider.
class DayScreen extends StatefulWidget {
  const DayScreen({super.key});

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> with AsyncAction {
  final _text = TextEditingController();
  DayAnalysis? _analysis;
  Set<Mood> _selected = const {};

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    FocusScope.of(context).unfocus();
    final analyzer = context.read<DayAnalyzer>();
    await run(() async {
      final analysis = await analyzer.analyze(_text.text.trim());
      _analysis = analysis;
      _selected = analysis.moods;
    });
  }

  Future<void> _confirm() async {
    final session = context.read<SessionController>();
    if (await run(() => session.addMoods(_selected, MoodSource.ai)) &&
        mounted) {
      showMessage(context, 'Enregistré : ${moodsLabel(_selected)}.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final preview = _selected.isEmpty
        ? session.themeMoods
        : session.preference.theme.resolve(_selected);
    final analysis = _analysis;
    return AnimatedTheme(
      data: AppTheme.of(AppPalette.blend(preview)),
      child: MoodScaffold(
        eyebrow: 'Assistant MoodTrip',
        title: 'Décrivez votre journée',
        children: analysis == null ? _form() : _result(analysis),
      ),
    );
  }

  List<Widget> _form() => [
    const Text(
      "Racontez ce qui s'est passé, ou ce dont vous avez envie. L'assistant "
      'choisit vos moods, et vous gardez le dernier mot.',
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _text,
      minLines: 5,
      maxLines: 8,
      maxLength: maxDayLength,
      enabled: !busy,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(
        hintText: "Journée stressante au travail, j'ai envie de calme et d'air frais…",
      ),
    ),
    const SizedBox(height: 8),
    const Notice(
      "Votre texte est envoyé à l'IA de Google (Gemini), qui peut s'en servir "
      "pour s'améliorer\u00A0: évitez les noms et détails privés. MoodTrip "
      "n'enregistre que vos moods.",
      icon: Icons.lock_outline,
    ),
    const SizedBox(height: 16),
    if (error != null) ...[
      Notice(error!, isError: true),
      const SizedBox(height: 12),
    ],
    BusyButton(
      label: 'Trouver mes moods',
      busy: busy,
      onPressed: _text.text.trim().isEmpty ? null : _analyze,
    ),
  ];

  List<Widget> _result(DayAnalysis analysis) => [
    AppCard(
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              analysis.needsSupport
                  ? Icons.favorite_border
                  : Icons.auto_awesome_outlined,
              color: context.colors.accent,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(analysis.message)),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12),
    if (analysis.needsSupport)
      const Notice(
        "Vous n'avez pas à rester seul avec ça. Parlez-en à un proche ou à un "
        "médecin. En cas de danger immédiat, appelez les secours (190 en "
        'Tunisie, 112 en Europe).',
        icon: Icons.phone_outlined,
      )
    else ...[
      if (!analysis.fromAi) ...[
        const Notice("L'IA est indisponible : analyse simple par mots-clés."),
        const SizedBox(height: 12),
      ],
      SectionTitle(_selected.isEmpty ? 'Quelques idées' : 'Vos moods'),
      MoodPicker(
        selected: _selected,
        onChanged: (moods) => setState(() => _selected = moods),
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
    ],
    const SizedBox(height: 12),
    OutlinedButton(
      onPressed: busy
          ? null
          : () => setState(() {
              _analysis = null;
              _selected = const {};
            }),
      child: const Text('Modifier mon texte'),
    ),
  ];
}
