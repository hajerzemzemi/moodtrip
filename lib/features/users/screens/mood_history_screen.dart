import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/mood_scaffold.dart';
import '../models/mood.dart';
import '../models/user_models.dart';
import '../widgets/async_action.dart';
import '../widgets/mood_picker.dart';
import 'mood_screen.dart';

/// Mood le plus fréquent ; à égalité, le plus récent l'emporte.
({Mood mood, int count})? favoriteMood(List<MoodHistory> entries) {
  final counts = <Mood, int>{};
  for (final entry in entries) {
    for (final mood in entry.moods) {
      counts[mood] = (counts[mood] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  return (mood: best.key, count: best.value);
}

class MoodHistoryScreen extends StatefulWidget {
  const MoodHistoryScreen({super.key});

  @override
  State<MoodHistoryScreen> createState() => _MoodHistoryScreenState();
}

class _MoodHistoryScreenState extends State<MoodHistoryScreen> {
  int _days = 7;

  String _when(DateTime date) {
    final now = DateTime.now();
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
    final day = switch (days) {
      0 => "Aujourd'hui",
      1 => 'Hier',
      _ => DateFormat('d MMMM', 'fr_FR').format(date),
    };
    return '$day · ${DateFormat('HH:mm').format(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final moods = context.watch<SessionController>().moods;
    final since = DateTime.now().subtract(Duration(days: _days));
    final visible = moods.where((m) => m.createdAt.isAfter(since)).toList();
    final favorite = favoriteMood(visible);

    return MoodScaffold(
      eyebrow: 'Historique',
      title: "Votre fil d'envies",
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (label, days) in const [
              ('7 derniers jours', 7),
              ('30 derniers jours', 30),
            ])
              ChoicePill(
                label: label,
                selected: _days == days,
                onTap: () => setState(() => _days = days),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          const Notice('Aucun mood enregistré sur cette période.')
        else ...[
          if (favorite != null)
            Notice(
              '${favorite.mood.label}, votre fil rouge · choisi ${favorite.count} fois',
              icon: favorite.mood.icon,
            ),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final entry in visible)
                  ListTile(
                    leading: Icon(entry.moods.firstOrNull?.icon ?? Icons.mood),
                    title: Text(
                      entry.id == moods.first.id
                          ? '${moodsLabel(entry.moods)} (actuel)'
                          : moodsLabel(entry.moods),
                    ),
                    subtitle: Text(
                      [
                        '${_when(entry.createdAt)} · ${entry.source.label}',
                        if (entry.note.isNotEmpty) entry.note,
                      ].join('\n'),
                    ),
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => _MoodEditor(entry: entry),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(builder: (_) => const MoodScreen()),
          ),
          child: const Text('Choisir un nouveau mood'),
        ),
      ],
    );
  }
}

class _MoodEditor extends StatefulWidget {
  const _MoodEditor({required this.entry});
  final MoodHistory entry;

  @override
  State<_MoodEditor> createState() => _MoodEditorState();
}

class _MoodEditorState extends State<_MoodEditor> with AsyncAction {
  late Set<Mood> _moods = widget.entry.moods;
  late final _note = TextEditingController(text: widget.entry.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _apply(Future<void> Function(SessionController) action) async {
    final session = context.read<SessionController>();
    if (await run(() => action(session)) && mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce mood ?'),
        content: const Text("Il disparaîtra définitivement de l'historique."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _apply((session) => session.deleteMood(widget.entry.id));
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Modifier ce mood', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        MoodPicker(
          compact: true,
          selected: _moods,
          onChanged: (moods) => setState(() => _moods = moods),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 140,
          decoration: const InputDecoration(labelText: 'Note (facultatif)'),
        ),
        if (error != null) ...[
          Notice(error!, isError: true),
          const SizedBox(height: 12),
        ],
        BusyButton(
          label: 'Enregistrer',
          busy: busy,
          onPressed: () => _apply(
            (session) => session.updateMood(
              widget.entry.copyWith(moods: _moods, note: _note.text.trim()),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: busy ? null : _delete,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          icon: const Icon(Icons.delete_outline),
          label: const Text("Supprimer de l'historique"),
        ),
      ],
    ),
  );
}
