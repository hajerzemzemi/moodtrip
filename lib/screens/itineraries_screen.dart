import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import 'navigation_screen.dart';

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

  Future<void> _create() async {
    final n = await _askName('Nouvel itinéraire');
    if (n == null) return;
    await Db.i.insert('itineraries',
        {'user_id': Session.userId, 'name': n, 'created': DateTime.now().toIso8601String()});
    _load();
  }

  Future<void> _menu(String v, Map<String, Object?> it) async {
    if (v == 'ren') {
      final n = await _askName('Renommer', it['name'] as String);
      if (n == null) return;
      await Db.i.update('itineraries', it['id'] as int, {'name': n});
    } else {
      if (!await confirm(context, 'Supprimer cet itinéraire et ses étapes ?')) return;
      await Db.i.delete('itineraries', it['id'] as int);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _onlyFav ? _list.where((e) => e['fav'] == 1).toList() : _list;
    return Scaffold(
      appBar: const AppHeader(overline: 'Votre carnet d\'escapades', title: 'Vos chemins de traverse'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Pills<bool>(
            options: const {false: 'Mes itinéraires', true: 'Favoris'},
            value: _onlyFav,
            onChanged: (v) => setState(() => _onlyFav = v)),
        SectionTitle('À votre rythme · ${list.length}'),
        if (list.isEmpty) const InfoBox('Aucun itinéraire pour le moment.'),
        for (final it in list)
          PhotoCard(
            asset: [Photos.elJem, Photos.carthage, Photos.sidiBouSaid][(it['id'] as int) % 3],
            badge: it['fav'] == 1 ? 'Favori' : null,
            favorite: it['fav'] == 1,
            onFavorite: () => _toggleFav(it),
            title: it['name'] as String,
            subtitle: '${it['stops']} étapes · ${it['done']} visitées',
            trailing: PopupMenuButton<String>(
              onSelected: (v) => _menu(v, it),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'ren', child: Text('Renommer')),
                PopupMenuItem(value: 'del', child: Text('Supprimer')),
              ],
            ),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ItineraryDetail(itinerary: it)));
              _load();
            },
          ),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Créer un itinéraire')),
      ]),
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

  Widget _map() {
    final points = [for (final s in _stops) LatLng(s['lat'] as double, s['lon'] as double)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 200,
        child: FlutterMap(
          key: ValueKey(points.map((p) => '${p.latitude},${p.longitude}').join(';')),
          options: MapOptions(
            initialCenter: points.first,
            initialZoom: 14,
            initialCameraFit: points.length > 1
                ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(36), maxZoom: 15)
                : null,
          ),
          children: [
            TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.moodtrip.moodtrip'),
            PolylineLayer(polylines: [Polyline(points: points, color: AppColors.error, strokeWidth: 4)]),
            MarkerLayer(markers: [
              for (var i = 0; i < points.length; i++)
                Marker(
                  point: points[i],
                  width: 30,
                  height: 30,
                  child: CircleAvatar(
                      backgroundColor: context.colors.ink,
                      child: Text('${i + 1}', style: TextStyle(color: context.colors.card, fontSize: 12))),
                ),
            ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(overline: '${_stops.length} étapes', title: widget.itinerary['name'] as String),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        if (_stops.isNotEmpty) _map(),
        if (_stops.isEmpty) HeroPhoto(Photos.chebika),
        const SizedBox(height: 8),
        if (_stops.isEmpty) const InfoBox('Ajoutez une première étape à votre balade.'),
        for (var i = 0; i < _stops.length; i++) _stopCard(i),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _addStop, icon: const Icon(Icons.add), label: const Text('Ajouter une étape')),
      ]),
    );
  }

  Widget _stopCard(int i) {
    final s = _stops[i];
    final visited = s['visited'] == 1;
    Widget btn(IconData icon, String tip, VoidCallback? f) =>
        IconButton(icon: Icon(icon, size: 20), tooltip: tip, onPressed: f, visualDensity: VisualDensity.compact);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
        child: Column(children: [
          Row(children: [
            Checkbox(
              value: visited,
              onChanged: (v) async {
                await Db.i.update('itinerary_stops', s['id'] as int, {'visited': v == true ? 1 : 0});
                _load();
              },
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}. ${s['name']}', style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.ink)),
                Text('${s['dest']} · ${visited ? 'visité' : s['type'] ?? ''}',
                    style: TextStyle(color: context.colors.inkMuted, fontSize: 12.5)),
              ]),
            ),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton.icon(
              icon: const Icon(Icons.explore_outlined, size: 18),
              label: const Text('Boussole'),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => CompassScreen(
                          name: s['name'] as String, target: LatLng(s['lat'] as double, s['lon'] as double)))),
            ),
            TextButton.icon(
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Y aller'),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => NavigationScreen(
                          name: s['name'] as String, target: LatLng(s['lat'] as double, s['lon'] as double)))),
            ),
            const Spacer(),
            btn(Icons.arrow_upward, 'Monter', i == 0 ? null : () => _move(i, -1)),
            btn(Icons.arrow_downward, 'Descendre', i == _stops.length - 1 ? null : () => _move(i, 1)),
            btn(Icons.close, 'Retirer', () async {
              await Db.i.delete('itinerary_stops', s['id'] as int);
              _load();
            }),
          ]),
        ]),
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
      appBar: AppHeader(overline: 'Se repérer · magnétomètre', title: widget.name),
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
