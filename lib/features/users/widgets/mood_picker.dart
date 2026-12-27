import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../logic/mood_suggestions.dart';
import '../models/mood.dart';
import 'mood_grid.dart';
import 'tilt_picker.dart';

/// Choix de zéro, un ou plusieurs moods.
///
/// Quatre moods sont proposés ; après chaque choix, ils sont remplacés par
/// des moods proches.
class MoodPicker extends StatefulWidget {
  const MoodPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    this.tilting = false,
    this.onTiltPick,
    this.onUseTouch,
  });
  final Set<Mood> selected;
  final ValueChanged<Set<Mood>> onChanged;

  /// Pastilles au lieu de cartes.
  final bool compact;

  /// Choix au gyroscope au lieu des cartes.
  final bool tilting;
  final VoidCallback? onTiltPick;
  final VoidCallback? onUseTouch;

  @override
  State<MoodPicker> createState() => _MoodPickerState();
}

class _MoodPickerState extends State<MoodPicker> {
  int _page = 0;

  void _add(Mood mood) {
    setState(() => _page = 0);
    widget.onChanged({...widget.selected, mood});
  }

  void _remove(Mood mood) {
    setState(() => _page = 0);
    widget.onChanged(widget.selected.difference({mood}));
  }

  @override
  Widget build(BuildContext context) {
    final options = suggestMoods(widget.selected, page: _page);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.selected.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final mood in widget.selected)
                InputChip(
                  avatar: Icon(mood.icon, color: context.colors.card, size: 18),
                  label: Text(mood.label),
                  labelStyle: TextStyle(color: context.colors.card),
                  backgroundColor: context.colors.ink,
                  shape: const StadiumBorder(),
                  side: BorderSide.none,
                  deleteIconColor: context.colors.card,
                  deleteButtonTooltipMessage: 'Retirer ${mood.label}',
                  onPressed: () => _remove(mood),
                  onDeleted: () => _remove(mood),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Ça pourrait aussi vous plaire'),
          const SizedBox(height: 8),
        ],
        if (widget.tilting)
          TiltPicker(
            options: options,
            onPick: (mood) {
              widget.onTiltPick?.call();
              _add(mood);
            },
            onUseTouch: widget.onUseTouch ?? () {},
          )
        else if (widget.compact)
          Wrap(
            spacing: 8,
            children: [
              for (final mood in options)
                ChoicePill(
                  label: mood.label,
                  selected: false,
                  onTap: () => _add(mood),
                ),
            ],
          )
        else
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: MoodGrid(
              key: ValueKey(options.map((m) => m.name).join()),
              moods: options,
              onTap: _add,
            ),
          ),
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _page++),
            icon: const Icon(Icons.refresh),
            label: const Text('Autres idées'),
          ),
        ),
      ],
    );
  }
}
