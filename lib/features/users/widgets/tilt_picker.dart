import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../logic/tilt_detector.dart';
import '../models/mood.dart';

/// Sélection d'un mood avec le gyroscope.
/// Le capteur n'est écouté que tant que ce widget est affiché.
class TiltPicker extends StatefulWidget {
  const TiltPicker({
    super.key,
    required this.options,
    required this.onPick,
    required this.onUseTouch,
    this.events,
  });

  /// Jusqu'à quatre moods : haut, droite, gauche, bas.
  final List<Mood> options;
  final ValueChanged<Mood> onPick;
  final VoidCallback onUseTouch;

  /// Remplace le capteur réel dans les tests.
  final Stream<GyroscopeEvent> Function()? events;

  @override
  State<TiltPicker> createState() => _TiltPickerState();
}

class _TiltPickerState extends State<TiltPicker> {
  final _detector = TiltDetector();
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<GyroscopeEvent>? _subscription;
  Timer? _noSignal;
  DateTime? _last;
  bool _available = true;

  @override
  void initState() {
    super.initState();
    // Les axes du gyroscope sont définis pour un téléphone tenu en portrait.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _lifecycle = AppLifecycleListener(onHide: _stop, onShow: _start);
    _start();
  }

  void _start() {
    _stop();
    _detector.reset();
    // Sans capteur, certains appareils n'envoient ni mesure ni erreur.
    _noSignal = Timer(const Duration(seconds: 2), _unavailable);
    final stream =
        widget.events?.call() ??
        gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval);
    _subscription = stream.listen(
      _onEvent,
      onError: (Object _) => _unavailable(),
      cancelOnError: true,
    );
  }

  void _stop() {
    _noSignal?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _last = null;
  }

  void _unavailable() {
    _stop();
    if (mounted) setState(() => _available = false);
  }

  void _retry() {
    setState(() => _available = true);
    _start();
  }

  void _onEvent(GyroscopeEvent event) {
    _noSignal?.cancel();
    final last = _last;
    _last = event.timestamp;
    if (last == null) return;

    final direction = _detector.add(
      event.x,
      event.y,
      event.timestamp.difference(last).inMicroseconds / 1e6,
    );
    setState(() {});
    if (direction != null && direction.index < widget.options.length) {
      HapticFeedback.mediumImpact();
      widget.onPick(widget.options[direction.index]);
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([]);
    _lifecycle.dispose();
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) {
      return Column(
        children: [
          const Notice(
            'Gyroscope indisponible. Vous pouvez choisir votre mood au toucher.',
            isError: true,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.onUseTouch,
            child: const Text('Choisir au toucher'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _retry,
            child: const Text('Réessayer le gyroscope'),
          ),
        ],
      );
    }
    return Column(
      children: [
        Text(
          _detector.armed
              ? 'Tenez le téléphone à plat, puis inclinez-le vers un mood.'
              : 'Mood ajouté\u00A0! Revenez au centre pour en choisir un autre.',
        ),
        const SizedBox(height: 16),
        AppCard(
          child: SizedBox(
            height: 280,
            width: double.infinity,
            child: Stack(
              children: [
                for (final (i, mood) in widget.options.indexed)
                  _target(mood, _places[i]),
                Align(
                  alignment: Alignment(
                    _position(_detector.right),
                    -_position(_detector.up),
                  ),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.colors.ink,
                    ),
                    child: Icon(
                      Icons.open_with,
                      color: context.colors.card,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(_detector.reset),
          icon: const Icon(Icons.center_focus_strong_outlined),
          label: const Text('Recentrer'),
        ),
        Text(
          "Aucun mouvement n'est enregistré.",
          style: TextStyle(fontSize: 12, color: context.colors.inkMuted),
        ),
      ],
    );
  }

  double _position(double angle) =>
      (angle / TiltDetector.threshold * 0.5).clamp(-0.6, 0.6);

  static const _places = [
    Alignment.topCenter,
    Alignment.centerRight,
    Alignment.centerLeft,
    Alignment.bottomCenter,
  ];

  Widget _target(Mood mood, Alignment alignment) {
    return Align(
      alignment: alignment,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: context.colors.cardMuted,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(mood.icon), Text(mood.label)],
        ),
      ),
    );
  }
}
