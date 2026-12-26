import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/ui.dart';

/// Module 1 — choix du mood au toucher ou en inclinant (gyroscope).
class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});
  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  String _sel = Session.mood;
  bool _tilt = false;
  bool _gyroOk = true;
  StreamSubscription<GyroscopeEvent>? _gyro;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  void _setTilt(bool on) {
    _gyro?.cancel();
    _gyro = null;
    if (on) {
      // Haut : Détente · droite : Aventure · bas : Fête · gauche : Culture.
      _gyro = gyroscopeEventStream().listen((e) {
        final now = DateTime.now();
        if (now.difference(_last).inMilliseconds < 900) return;
        String? m;
        if (e.y > 2) m = 'aventure';
        if (e.y < -2) m = 'culture';
        if (e.x < -2) m = 'detente';
        if (e.x > 2) m = 'fete';
        if (m != null && mounted) {
          _last = now;
          setState(() => _sel = m!);
        }
      }, onError: (_) {
        if (mounted) setState(() => _gyroOk = false);
      });
    }
    setState(() => _tilt = on);
  }

  @override
  void dispose() {
    _gyro?.cancel();
    super.dispose();
  }

  Future<void> _confirm() async {
    await Session.setMood(_sel);
    await Db.i.insert('mood_history',
        {'user_id': Session.userId, 'mood': _sel, 'created': DateTime.now().toIso8601String()});
    if (!mounted) return;
    toast(context, 'Mood « ${moods[_sel]!.label} » enregistré');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final m = moods[_sel]!;
    return Scaffold(
      appBar: AppHeader(
        overline: _tilt ? 'Gyroscope' : 'À l\'écoute de vos envies',
        title: _tilt ? 'Inclinez vers vos envies' : 'Votre mood du jour',
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Pills<bool>(options: const {false: 'Au toucher', true: 'En inclinant'}, value: _tilt, onChanged: _setTilt),
        const SizedBox(height: 14),
        Text(
          _tilt
              ? 'Inclinez doucement le téléphone vers le mood de votre choix, puis validez.'
              : 'Quel est votre mood aujourd\'hui ?',
          style: const TextStyle(color: Palette.muted),
        ),
        const SizedBox(height: 12),
        _tilt ? _compass() : _grid(),
        if (_tilt && !_gyroOk) const InfoBox('Gyroscope indisponible : choisissez au toucher.', warn: true),
        InfoBox('${m.label} sélectionné · ${m.hint.toLowerCase()}.', icon: Icons.check),
        const SizedBox(height: 6),
        FilledButton(onPressed: _confirm, child: const Text('Trouver mon escapade')),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MoodHistoryScreen())),
          child: const Text('Voir mon historique de moods'),
        ),
      ]),
    );
  }

  Widget _grid() => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.25,
        children: [
          for (final e in moods.entries)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _sel = e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _sel == e.key ? Palette.primary : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _sel == e.key ? Palette.primary : Palette.border),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(e.value.icon, size: 30, color: _sel == e.key ? Colors.white : Palette.title),
                  const Spacer(),
                  Text(e.value.label,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: _sel == e.key ? Colors.white : Palette.title)),
                  Text(e.value.hint,
                      style: TextStyle(fontSize: 11.5, color: _sel == e.key ? Colors.white70 : Palette.muted)),
                ]),
              ),
            ),
        ],
      );

  Widget _compass() {
    Widget label(String k, Alignment a) => Align(
          alignment: a,
          child: TextButton(
            onPressed: () => setState(() => _sel = k),
            child: Text(moods[k]!.label,
                style: TextStyle(
                    fontWeight: _sel == k ? FontWeight.w800 : FontWeight.w500,
                    color: _sel == k ? Palette.primary : Palette.muted)),
          ),
        );
    return Container(
      height: 280,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Palette.soft, borderRadius: BorderRadius.circular(24)),
      child: Stack(children: [
        const Center(child: Icon(Icons.screen_rotation, size: 90, color: Palette.primary)),
        label('detente', Alignment.topCenter),
        label('aventure', Alignment.centerRight),
        label('fete', Alignment.bottomCenter),
        label('culture', Alignment.centerLeft),
      ]),
    );
  }
}

/// Historique des moods (consultation et suppression).
class MoodHistoryScreen extends StatefulWidget {
  const MoodHistoryScreen({super.key});
  @override
  State<MoodHistoryScreen> createState() => _MoodHistoryScreenState();
}

class _MoodHistoryScreenState extends State<MoodHistoryScreen> {
  List<Map<String, Object?>> _h = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await Db.i.all('mood_history', where: 'user_id = ?', args: [Session.userId], orderBy: 'id DESC');
    if (mounted) setState(() => _h = h);
  }

  @override
  Widget build(BuildContext context) {
    final count = <String, int>{};
    for (final h in _h) {
      count.update(h['mood'] as String, (v) => v + 1, ifAbsent: () => 1);
    }
    final top = count.isEmpty ? null : count.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return Scaffold(
      appBar: AppHeader(overline: 'Historique', title: 'Votre fil d\'envies', actions: [
        if (_h.isNotEmpty)
          IconButton(
            tooltip: 'Tout effacer',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              if (!await confirm(context, 'Effacer tout l\'historique ?')) return;
              await Db.i.db.delete('mood_history', where: 'user_id = ?', whereArgs: [Session.userId]);
              _load();
            },
          ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        if (top == null) const InfoBox('Aucun mood enregistré.'),
        if (top != null)
          InfoBox('${moods[top.key]!.label}, votre fil rouge · choisi ${top.value} fois', icon: moods[top.key]!.icon),
        for (final h in _h)
          Dismissible(
            key: ValueKey('h${h['id']}'),
            background: Container(color: Palette.coral),
            onDismissed: (_) async {
              await Db.i.delete('mood_history', h['id'] as int);
              _load();
            },
            child: Card(
              child: ListTile(
                title: Text(moods[h['mood']]!.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text((h['created'] as String).substring(0, 16).replaceFirst('T', ' · ')),
                trailing: Icon(moods[h['mood']]!.icon, color: Palette.title),
              ),
            ),
          ),
      ]),
    );
  }
}
