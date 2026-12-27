import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../models/mood.dart';
import '../widgets/async_action.dart';

/// Choix des couleurs : automatiques selon le mood, ou fixes.
class ThemeScreen extends StatefulWidget {
  const ThemeScreen({super.key});

  @override
  State<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends State<ThemeScreen> with AsyncAction {
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final selected = session.preference.theme;
    final moods = session.currentMoods;

    Widget option(ThemeChoice choice, {String? subtitle}) => ListTile(
      selected: choice == selected,
      leading: _Swatch(AppPalette.blend(choice.resolve(moods))),
      title: Text(choice.label),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: choice == selected ? const Icon(Icons.check) : null,
      onTap: () => run(() => session.setTheme(choice)),
    );

    return MoodScaffold(
      eyebrow: 'Couleurs',
      title: "Thème de l'application",
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: option(
            ThemeChoice.auto,
            subtitle: moods.isEmpty
                ? 'Les couleurs suivront vos prochains moods'
                : 'Vos moods actuels : ${moodsLabel(moods)}',
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Notice(error!, isError: true),
        ],
        const SectionTitle('Toujours les mêmes couleurs'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              option(ThemeChoice.gold),
              for (final mood in Mood.values) option(ThemeChoice.fixed(mood)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.palette);
  final AppPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(colors: [palette.light, palette.edge]),
      border: Border.all(color: palette.ink, width: 3),
    ),
  );
}
