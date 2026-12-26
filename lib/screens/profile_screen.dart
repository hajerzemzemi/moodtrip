import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/ui.dart';
import 'mood_screen.dart';
import 'surprise_screen.dart';

/// Module 1 — profil et préférences.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController(text: Session.userName);
  final _pwd = TextEditingController();
  Set<String> _prefs = {};
  String _email = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = Session.userId!;
    final u = await Db.i.all('users', where: 'id = ?', args: [uid]);
    final p = await Db.i.all('user_preferences', where: 'user_id = ?', args: [uid]);
    if (!mounted) return;
    setState(() {
      _email = u.first['email'] as String;
      _prefs = p.map((e) => e['mood'] as String).toSet();
    });
  }

  Future<void> _toggle(String m) async {
    if (_prefs.contains(m)) {
      await Db.i.db.delete('user_preferences', where: 'user_id = ? AND mood = ?', whereArgs: [Session.userId, m]);
    } else {
      await Db.i.db.insert('user_preferences', {'user_id': Session.userId, 'mood': m});
    }
    _load();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return toast(context, 'Le nom est obligatoire');
    if (_pwd.text.isNotEmpty && _pwd.text.length < 6) return toast(context, 'Mot de passe : 6 caractères minimum');
    final v = <String, Object?>{'name': name};
    if (_pwd.text.isNotEmpty) v['password_hash'] = Session.hash(_pwd.text);
    await Db.i.update('users', Session.userId!, v);
    Session.userName = name;
    _pwd.clear();
    if (mounted) toast(context, 'Profil enregistré');
  }

  Future<void> _logout() async {
    await Session.logout();
    if (mounted) Navigator.pushNamedAndRemoveUntil(context, '/welcome', (_) => false);
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Supprimer définitivement votre compte et toutes vos données ?')) return;
    await Db.i.delete('users', Session.userId!);
    await _logout();
  }

  Widget _link(String title, String subtitle, IconData icon, Widget page) => ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: Icon(icon, color: Palette.title),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(overline: Session.userName, title: 'Votre petit univers'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Prénom et nom')),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(_email, style: const TextStyle(color: Palette.muted, fontSize: 12.5)),
        ),
        TextField(
            controller: _pwd,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nouveau mot de passe (optionnel)')),
        const SectionTitle('Vos préférences'),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final e in moods.entries)
            Pill(e.value.label, selected: _prefs.contains(e.key), onTap: () => _toggle(e.key)),
        ]),
        const SizedBox(height: 14),
        Card(
          child: Column(children: [
            _link('Mood du jour', 'Au toucher ou en inclinant', Icons.mood, const MoodScreen()),
            _link('Historique des moods', 'Votre fil d\'envies', Icons.history, const MoodHistoryScreen()),
            _link('Mon carnet', 'Surprises, excursions et réservations', Icons.favorite_border,
                const CarnetScreen()),
            ListTile(
              title: const Text('Crédits photos', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Auteurs et licences'),
              trailing: const Icon(Icons.photo_outlined, color: Palette.title),
              onTap: () async {
                final text = await rootBundle.loadString('assets/images/credits.txt');
                if (!context.mounted) return;
                showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                        title: const Text('Crédits photos'),
                        content: SingleChildScrollView(child: Text(text, style: const TextStyle(fontSize: 12)))));
              },
            ),
          ]),
        ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _save, child: const Text('Enregistrer les modifications')),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: _logout, child: const Text('Se déconnecter')),
          const Text('·'),
          TextButton(
              onPressed: _delete,
              child: const Text('Supprimer mon compte', style: TextStyle(color: Palette.coral))),
        ]),
      ]),
    );
  }
}
