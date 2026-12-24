import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';

/// Module 4 — itinéraires, étapes, favoris, boussole (magnétomètre).
class ItinerariesScreen extends StatefulWidget {
  const ItinerariesScreen({super.key});
  @override
  State<ItinerariesScreen> createState() => _ItinerariesScreenState();
}

class _ItinerariesScreenState extends State<ItinerariesScreen> {
  List<Map<String, Object?>> _list = [];
  bool _onlyFav = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Db.i.raw('''
      SELECT i.*,
        (SELECT COUNT(*) FROM itinerary_stops s WHERE s.itinerary_id = i.id) AS stops,
        (SELECT COUNT(*) FROM itinerary_stops s WHERE s.itinerary_id = i.id AND s.visited = 1) AS done,
        (SELECT COUNT(*) FROM favorites f WHERE f.itinerary_id = i.id AND f.user_id = i.user_id) AS fav
      FROM itineraries i WHERE i.user_id = ? ORDER BY i.id DESC''', [Session.userId]);
    if (mounted) setState(() => _list = r);
  }

  Future<String?> _askName(String title, [String? initial]) async {
    final t = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(controller: t, autofocus: true, decoration: const InputDecoration(labelText: 'Nom de l\'itinéraire')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('OK')),
        ],
      ),
    );
    final n = t.text.trim();
    return (ok == true && n.isNotEmpty) ? n : null;
  }

  Future<void> _toggleFav(Map<String, Object?> it) async {
    final id = it['id'] as int;
    if (it['fav'] == 1) {
      await Db.i.db.delete('favorites',
          where: 'user_id = ? AND itinerary_id = ?', whereArgs: [Session.userId, id]);
    } else {
      await Db.i.db.insert('favorites', {'user_id': Session.userId, 'itinerary_id': id});
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _onlyFav ? _list.where((e) => e['fav'] == 1).toList() : _list;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Itinéraires'),
        actions: [
          IconButton(
            tooltip: 'Favoris uniquement',
            icon: Icon(_onlyFav ? Icons.favorite : Icons.favorite_border),
            onPressed: () => setState(() => _onlyFav = !_onlyFav),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final n = await _askName('Nouvel itinéraire');
          if (n == null) return;
          await Db.i.insert('itineraries', {
            'user_id': Session.userId,
            'name': n,
            'created': DateTime.now().toIso8601String(),
          });
          _load();
        },
        child: const Icon(Icons.add),
      ),
      body: list.isEmpty
          ? const Center(child: Text('Aucun itinéraire. Créez-en un avec +'))
          : ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final it = list[i];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: const Icon(Icons.route),
                    title: Text(it['name'] as String),
                    subtitle: Text('${it['done']}/${it['stops']} étapes visitées'),
                    onTap: () async {
                      await Navigator.push(context,
                          MaterialPageRoute(builder: (_) => ItineraryDetail(itinerary: it)));
                      _load();
                    },
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: Icon(it['fav'] == 1 ? Icons.favorite : Icons.favorite_border,
                            color: it['fav'] == 1 ? Colors.red : null),
                        onPressed: () => _toggleFav(it),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'ren') {
                            final n = await _askName('Renommer', it['name'] as String);
                            if (n != null) {
                              await Db.i.update('itineraries', it['id'] as int, {'name': n});
                              _load();
                            }
                          } else if (await confirm(context, 'Supprimer cet itinéraire ?')) {
                            await Db.i.delete('itineraries', it['id'] as int);
                            _load();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'ren', child: Text('Renommer')),
                          PopupMenuItem(value: 'del', child: Text('Supprimer')),
                        ],
                      ),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}

class ItineraryDetail extends StatefulWidget {
  final Map<String, Object?> itinerary;
  const ItineraryDetail({super.key, required this.itinerary});
  @override
  State<ItineraryDetail> createState() => _ItineraryDetailState();
}

class _ItineraryDetailState extends State<ItineraryDetail> {
  List<Map<String, Object?>> _stops = [];
  int get _id => widget.itinerary['id'] as int;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Db.i.raw('''
      SELECT s.*, t.name, t.type, t.lat, t.lon, d.name AS dest
      FROM itinerary_stops s
      JOIN tourist_sites t ON t.id = s.site_id
      JOIN destinations d ON d.id = t.destination_id
      WHERE s.itinerary_id = ? ORDER BY s.position''', [_id]);
    if (mounted) setState(() => _stops = r);
  }

  Future<void> _addStop() async {
    final sites = await Db.i.raw(
        'SELECT t.*, d.name AS dest FROM tourist_sites t JOIN destinations d ON d.id = t.destination_id ORDER BY d.name, t.name');
    if (!mounted) return;
    final pick = await showModalBottomSheet<Map<String, Object?>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, sc) => ListView(controller: sc, children: [
          const ListTile(title: Text('Ajouter une étape', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final s in sites)
            ListTile(
              leading: const Icon(Icons.place),
              title: Text(s['name'] as String),
              subtitle: Text('${s['dest']} · ${s['type'] ?? ''}'),
              onTap: () => Navigator.pop(context, s),
            ),
        ]),
      ),
    );
    if (pick == null) return;
    await Db.i.insert('itinerary_stops', {
      'itinerary_id': _id,
      'site_id': pick['id'],
      'position': _stops.length,
    });
    _load();
  }

  Future<void> _move(int i, int delta) async {
    final j = i + delta;
    if (j < 0 || j >= _stops.length) return;
    final a = _stops[i], b = _stops[j];
    await Db.i.update('itinerary_stops', a['id'] as int, {'position': b['position']});
    await Db.i.update('itinerary_stops', b['id'] as int, {'position': a['position']});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.itinerary['name'] as String)),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _addStop, icon: const Icon(Icons.add_location_alt), label: const Text('Étape')),
      body: _stops.isEmpty
          ? const Center(child: Text('Aucune étape.'))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _stops.length,
              itemBuilder: (_, i) {
                final s = _stops[i];
                final visited = s['visited'] == 1;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(s['name'] as String,
                        style: TextStyle(decoration: visited ? TextDecoration.lineThrough : null)),
                    subtitle: Text('${s['dest']} · ${s['type'] ?? ''}'),
                    trailing: Wrap(children: [
                      IconButton(
                        icon: const Icon(Icons.explore),
                        tooltip: 'Boussole',
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => CompassScreen(
                                    name: s['name'] as String,
                                    target: LatLng(s['lat'] as double, s['lon'] as double)))),
                      ),
                      Checkbox(
                        value: visited,
                        onChanged: (v) async {
                          await Db.i.update('itinerary_stops', s['id'] as int, {'visited': v == true ? 1 : 0});
                          _load();
                        },
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'up') _move(i, -1);
                          if (v == 'down') _move(i, 1);
                          if (v == 'del') {
                            await Db.i.delete('itinerary_stops', s['id'] as int);
                            _load();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'up', child: Text('Monter')),
                          PopupMenuItem(value: 'down', child: Text('Descendre')),
                          PopupMenuItem(value: 'del', child: Text('Supprimer')),
                        ],
                      ),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}

/// Boussole : magnétomètre (cap du téléphone) + GPS (azimut vers la cible).
class CompassScreen extends StatefulWidget {
  final String name;
  final LatLng target;
  const CompassScreen({super.key, required this.name, required this.target});
  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends State<CompassScreen> {
  StreamSubscription<MagnetometerEvent>? _sub;
  double _heading = 0; // cap du téléphone, degrés depuis le nord magnétique
  bool _hasSensor = true;
  bool _gotData = false;
  LatLng _me = Geo.tunis;
  bool _gps = false;

  @override
  void initState() {
    super.initState();
    Geo.locate().then((r) {
      if (mounted) {
        setState(() {
        _me = r.$1;
        _gps = r.$2;
      });
      }
    });
    _sub = magnetometerEventStream().listen((e) {
      // Téléphone à plat : le nord est dans la direction (x, y) du champ.
      final raw = (math.atan2(-e.x, e.y) * 180 / math.pi + 360) % 360;
      // Lissage circulaire pour éviter les sauts.
      var diff = raw - _heading;
      if (diff > 180) diff -= 360;
      if (diff < -180) diff += 360;
      if (mounted) {
        setState(() {
        _heading = (_heading + diff * 0.15 + 360) % 360;
        _gotData = true;
      });
      }
    }, onError: (_) => setState(() => _hasSensor = false));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bearing = Geo.bearing(_me, widget.target);
    final km = Geo.km(_me, widget.target);
    final arrow = (bearing - _heading) * math.pi / 180;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${km.toStringAsFixed(1)} km', style: Theme.of(context).textTheme.displaySmall),
          Text('Azimut vers la destination : ${bearing.round()}°'),
          const SizedBox(height: 24),
          SizedBox(
            width: 260,
            height: 260,
            child: Stack(alignment: Alignment.center, children: [
              // Cadran : tourne pour que « N » reste vers le nord réel.
              Transform.rotate(
                angle: -_heading * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: cs.outline, width: 3)),
                  child: const Stack(children: [
                    Align(alignment: Alignment.topCenter, child: Padding(padding: EdgeInsets.all(6), child: Text('N', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 20)))),
                    Align(alignment: Alignment.bottomCenter, child: Padding(padding: EdgeInsets.all(6), child: Text('S'))),
                    Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.all(6), child: Text('E'))),
                    Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(6), child: Text('O'))),
                  ]),
                ),
              ),
              // Flèche vers la destination.
              Transform.rotate(
                angle: arrow,
                child: Icon(Icons.navigation, size: 120, color: cs.primary),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          Text(!_hasSensor
              ? 'Magnétomètre indisponible sur cet appareil.'
              : (_gotData ? 'Cap : ${_heading.round()}°' : 'Calibration… bougez le téléphone en 8.')),
          Text(_gps ? 'Position GPS réelle' : 'Position par défaut : Tunis (GPS indisponible)',
              style: Theme.of(context).textTheme.bodySmall),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Tenez le téléphone à plat. La flèche pointe vers la destination.',
                textAlign: TextAlign.center),
          ),
        ]),
      ),
    );
  }
}
