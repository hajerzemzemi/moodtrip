import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/session/session_controller.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../features/users/models/mood.dart';
import '../features/users/screens/day_screen.dart';
import '../features/users/screens/mood_screen.dart';
import 'destinations_screen.dart';
import 'surprise_screen.dart';

/// Accueil personnalisé selon le mood et la position.
class HomeScreen extends StatefulWidget {
  final VoidCallback onExplore;
  const HomeScreen({super.key, required this.onExplore});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, Object?>> _dest = [];
  LatLng _me = Geo.tunis;
  bool _gps = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
    Geo.locate().then((r) {
      if (mounted) {
        setState(() {
          _me = r.$1;
          _gps = r.$2;
        });
      }
    });
  }

  Future<void> _load() async {
    final d = await Db.i.raw(
        'SELECT d.*, c.name AS cat FROM destinations d LEFT JOIN categories c ON c.id = d.category_id');
    if (mounted) setState(() => _dest = d);
  }

  double _km(Map<String, Object?> d) => Geo.km(_me, LatLng(d['lat'] as double, d['lon'] as double));

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  void _detail(Map<String, Object?> d) => _open(DestinationDetail(dest: d, me: _me));

  @override
  Widget build(BuildContext context) {
    final current = context.watch<SessionController>().currentMoods;
    final q = _query.toLowerCase();
    final sorted = _dest
        .where((d) => q.isEmpty || '${d['name']} ${d['city']} ${d['cat']}'.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => _km(a).compareTo(_km(b)));
    final matching = sorted.where((d) => d['mood'] == Session.mood).toList();
    final featured = matching.isNotEmpty ? matching.first : (sorted.isNotEmpty ? sorted.first : null);
    final near = sorted.where((d) => d['id'] != featured?['id']).take(3).toList();

    return Scaffold(
      appBar: AppHeader(
        overline: _gps ? 'Position GPS · votre point de départ' : 'Tunis · votre point de départ',
        title: 'Bonjour ${Session.userName} ☀',
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          decoration: BoxDecoration(color: context.colors.cardMuted, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Icon(current.firstOrNull?.icon ?? Icons.mood, color: context.colors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Aujourd\'hui, vous avez envie de…', style: TextStyle(fontSize: 12, color: context.colors.inkMuted)),
                Text(current.isEmpty ? 'Quel est votre mood ?' : moodsLabel(current), style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.ink, fontSize: 16)),
              ]),
            ),
            TextButton(onPressed: () => _open(const MoodScreen()), child: Text(current.isEmpty ? 'Choisir' : 'Changer')),
          ]),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: Icon(Icons.auto_awesome_outlined, color: context.colors.ink),
            title: const Text('Décris ta journée', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('L\'assistant trouve les moods adaptés'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(const DayScreen()),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          decoration: const InputDecoration(hintText: 'Un lieu, une ville…', prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() => _query = v),
        ),
        SectionTitle('Votre prochaine pause', action: 'Tout voir', onAction: widget.onExplore),
        if (featured == null) const InfoBox('Aucun lieu ne correspond à votre recherche.'),
        if (featured != null)
          PhotoCard(
            asset: Photos.destination(featured),
            height: 170,
            badge: featured['mood'] == Session.mood ? 'Pour votre mood' : null,
            title: featured['name'] as String,
            subtitle: '${_km(featured).round()} km · ${featured['city'] ?? ''} · ${featured['budget']} TND/j',
            onTap: () => _detail(featured),
          ),
        if (near.isNotEmpty) SectionTitle('Tout près de vous', action: 'Carte', onAction: widget.onExplore),
        for (final d in near)
          Card(
            child: ListTile(
              title: Text(d['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${_km(d).round()} km · ${d['cat'] ?? ''}'),
              trailing: Icon(Icons.place_outlined, color: context.colors.ink),
              onTap: () => _detail(d),
            ),
          ),
        const SizedBox(height: 10),
        FilledButton.icon(
            onPressed: () => _open(const SurpriseScreen()),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Surprends-moi')),
      ]),
    );
  }
}
