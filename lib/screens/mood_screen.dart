import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';

/// Module 1 — profil, préférences, historique des moods, gyroscope.
class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});
  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  final _keys = moods.keys.toList();
  late int _sel = _keys.indexOf(Session.mood);
  Set<String> _prefs = {};
  List<Map<String, Object?>> _history = [];
  StreamSubscription<GyroscopeEvent>? _gyro;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _gyroOk = true;

  @override
  void initState() {
    super.initState();
    _load();
    // Gyroscope : incliner le téléphone (rotation autour de l'axe Y) change de mood.
    _gyro = gyroscopeEventStream().listen((e) {
      final now = DateTime.now();
      if (now.difference(_last).inMilliseconds < 600) return;
      if (e.y.abs() > 2.0) {
        _last = now;
        setState(() => _sel = (_sel + (e.y > 0 ? 1 : -1) + _keys.length) % _keys.length);
      }
    }, onError: (_) => setState(() => _gyroOk = false));
  }

  @override
  void dispose() {
    _gyro?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = Session.userId!;
    final p = await Db.i.all('user_preferences', where: 'user_id = ?', args: [uid]);
    final h = await Db.i.all('mood_history',
        where: 'user_id = ?', args: [uid], orderBy: 'id DESC');
    if (!mounted) return;
    setState(() {
      _prefs = p.map((e) => e['mood'] as String).toSet();
      _history = h;
    });
  }

  Future<void> _confirmMood() async {
    final m = _keys[_sel];
    await Session.setMood(m);
    await Db.i.insert('mood_history',
        {'user_id': Session.userId, 'mood': m, 'created': DateTime.now().toIso8601String()});
    await _load();
    if (mounted) toast(context, 'Mood « ${moods[m]!.label} » enregistré');
  }

  Future<void> _togglePref(String m, bool on) async {
    if (on) {
      await Db.i.db.insert('user_preferences', {'user_id': Session.userId, 'mood': m});
    } else {
      await Db.i.db.delete('user_preferences',
          where: 'user_id = ? AND mood = ?', whereArgs: [Session.userId, m]);
    }
    await _load();
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: Session.userName);
    final pwd = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Modifier le profil'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
          const SizedBox(height: 12),
          TextField(
              controller: pwd,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Nouveau mot de passe (optionnel)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final v = <String, Object?>{'name': name.text.trim()};
    if (pwd.text.length >= 6) v['password_hash'] = Session.hash(pwd.text);
    await Db.i.update('users', Session.userId!, v);
    Session.userName = name.text.trim();
    if (mounted) setState(() {});
  }

  Future<void> _deleteAccount() async {
    if (!await confirm(context, 'Supprimer définitivement votre compte et toutes vos données ?')) return;
    await Db.i.delete('users', Session.userId!);
    await Session.logout();
    if (mounted) Navigator.pushReplacementNamed(context, '/auth');
  }

  Future<void> _logout() async {
    await Session.logout();
    if (mounted) Navigator.pushReplacementNamed(context, '/auth');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Bonjour ${Session.userName}'),
        actions: [
          IconButton(icon: const Icon(Icons.edit), tooltip: 'Profil', onPressed: _editProfile),
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Déconnexion', onPressed: _logout),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Quel est votre mood ?', style: Theme.of(context).textTheme.titleLarge),
          Text(
            _gyroOk
                ? 'Inclinez le téléphone (gyroscope) ou touchez une carte.'
                : 'Gyroscope indisponible : touchez une carte.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              for (var i = 0; i < _keys.length; i++) _moodCard(i),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _confirmMood,
            icon: const Icon(Icons.check),
            label: Text('Valider « ${moods[_keys[_sel]]!.label} »'),
          ),
          const Divider(height: 32),
          Text('Mes préférences touristiques', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final k in _keys)
                FilterChip(
                  avatar: Icon(moods[k]!.icon, size: 18),
                  label: Text(moods[k]!.label),
                  selected: _prefs.contains(k),
                  onSelected: (v) => _togglePref(k, v),
                ),
            ],
          ),
          const Divider(height: 32),
          Row(children: [
            Expanded(child: Text('Historique des moods', style: Theme.of(context).textTheme.titleMedium)),
            if (_history.isNotEmpty)
              TextButton(
                onPressed: () async {
                  await Db.i.db.delete('mood_history', where: 'user_id = ?', whereArgs: [Session.userId]);
                  _load();
                },
                child: const Text('Tout effacer'),
              ),
          ]),
          if (_history.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Aucun mood enregistré.')),
          for (final h in _history)
            Dismissible(
              key: ValueKey('h${h['id']}'),
              background: Container(color: Colors.red),
              onDismissed: (_) async {
                await Db.i.delete('mood_history', h['id'] as int);
                _load();
              },
              child: ListTile(
                leading: Icon(moods[h['mood']]!.icon, color: moods[h['mood']]!.color),
                title: Text(moods[h['mood']]!.label),
                subtitle: Text((h['created'] as String).substring(0, 16).replaceFirst('T', ' ')),
              ),
            ),
          const Divider(height: 32),
          TextButton.icon(
            onPressed: _deleteAccount,
            icon: const Icon(Icons.delete_forever, color: Colors.red),
            label: const Text('Supprimer mon compte', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _moodCard(int i) {
    final m = moods[_keys[i]]!;
    final on = i == _sel;
    return InkWell(
      onTap: () => setState(() => _sel = i),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: on ? m.color : m.color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: m.color, width: on ? 3 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(m.icon, size: 36, color: on ? Colors.white : m.color),
            Text(m.label,
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: on ? Colors.white : m.color)),
          ],
        ),
      ),
    );
  }
}
