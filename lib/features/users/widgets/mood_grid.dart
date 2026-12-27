import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/mood.dart';

/// Cartes de moods, deux par ligne.
class MoodGrid extends StatelessWidget {
  const MoodGrid({super.key, required this.moods, required this.onTap});
  final List<Mood> moods;
  final ValueChanged<Mood> onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, pair) in moods.slices(2).indexed) ...[
        if (i > 0) const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _tile(context, pair.first)),
              const SizedBox(width: 12),
              Expanded(
                child: pair.length > 1
                    ? _tile(context, pair.last)
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _tile(BuildContext context, Mood mood) => Semantics(
    button: true,
    child: Material(
      color: context.colors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: context.colors.border),
      ),
      child: InkWell(
        onTap: () => onTap(mood),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(mood.icon, color: context.colors.ink),
              const SizedBox(height: 18),
              Text(
                mood.label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(mood.tagline, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    ),
  );
}
