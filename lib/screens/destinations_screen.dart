import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import 'navigation_screen.dart';

/// Module 2 — catalogue de destinations, carte, GPS, filtres.
class DestinationsScreen extends StatefulWidget {
  const DestinationsScreen({super.key});
  @override
  State<DestinationsScreen> createState() => _DestinationsScreenState();
}

class _DestinationsScreenState extends State<DestinationsScreen> {
  List<Map<String, Object?>> _dest = [];
  List<Map<String, Object?>> _cats = [];
  LatLng _me = Geo.tunis;
  bool _gps = false;
  bool _map = false;
  int? _cat;
  String? _mood;
  String _query = '';
  double _budget = 300;
  double _maxKm = 1000;

  @override
  void initState() {
    super.initState();
    _load();
    _locate();
  }

  Future<void> _locate() async {
    final (p, real) = await Geo.locate();
    if (!mounted) return;
    setState(() {
      _me = p;
      _gps = real;
    });
  }

  Future<void> _load() async {
    final d = await Db.i.raw(
        'SELECT d.*, c.name AS cat FROM destinations d LEFT JOIN categories c ON c.id = d.category_id ORDER BY d.name');
    final c = await Db.i.all('categories', orderBy: 'name');
    if (!mounted) return;
    setState(() {
      _dest = d;
      _cats = c;
    });
  }

  double _dist(Map<String, Object?> d) =>
      Geo.km(_me, LatLng(d['lat'] as double, d['lon'] as double));

  List<Map<String, Object?>> get _filtered {
    final q = _query.toLowerCase();
    final r = _dest.where((d) {
      if (q.isNotEmpty && !'${d['name']} ${d['city']}'.toLowerCase().contains(q)) return false;
      if (_cat != null && d['category_id'] != _cat) return false;
      if (_mood != null && d['mood'] != _mood) return false;
      if ((d['budget'] as int) > _budget) return false;
      if (_dist(d) > _maxKm) return false;
      return true;
    }).toList();
    r.sort((a, b) => _dist(a).compareTo(_dist(b)));
    return r;
  }

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => DestinationForm(cats: _cats, me: _me)));
    if (saved == true) _load();
  }

  Future<void> _open(Map<String, Object?> d) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => DestinationDetail(dest: d, me: _me, onChanged: _load)));
    _load();
  }

  Future<void> _manageCategories() async {
    await showDialog(context: context, builder: (_) => const _CategoriesDialog());
    _load();
  }

  Future<void> _filters() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.base,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) {
        void change(VoidCallback f) {
          setState(f);
          setS(() {});
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SectionTitle('Catégorie'),
            Pills<int?>(
                options: {null: 'Toutes', for (final c in _cats) c['id'] as int: c['name'] as String},
                value: _cat,
                onChanged: (v) => change(() => _cat = v)),
            SectionTitle('Budget : jusqu\'à ${_budget.round()} TND/jour'),
            Slider(value: _budget, min: 20, max: 300, divisions: 28, onChanged: (v) => change(() => _budget = v)),
            SectionTitle('Distance maximale : ${_maxKm.round()} km'),
            Slider(value: _maxKm, min: 10, max: 1000, divisions: 99, onChanged: (v) => change(() => _maxKm = v)),
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Afficher les ${_filtered.length} destinations')),
            const SizedBox(height: 10),
            OutlinedButton(
                onPressed: () => change(() {
                      _cat = null;
                      _mood = null;
                      _budget = 300;
                      _maxKm = 1000;
                    }),
                child: const Text('Réinitialiser les filtres')),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      appBar: AppHeader(
        overline: _gps ? 'GPS activé · autour de vous' : 'Tunisie & ses environs',
        title: _map ? 'Autour de vous' : 'L\'évasion, juste ici',
        actions: [
          IconButton(
              icon: Icon(_gps ? Icons.my_location : Icons.location_disabled),
              tooltip: _gps ? 'Position GPS active' : 'GPS indisponible (Tunis par défaut)',
              onPressed: _locate),
          IconButton(
              icon: const Icon(Icons.category_outlined), tooltip: 'Catégories', onPressed: _manageCategories),
          IconButton(icon: const Icon(Icons.add), tooltip: 'Ajouter', onPressed: _edit),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              decoration: const InputDecoration(hintText: 'Rechercher une destination', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 10),
            Pills<String?>(
                options: {null: 'Tous', for (final e in moods.entries) e.key: e.value.label},
                value: _mood,
                onChanged: (v) => setState(() => _mood = v)),
            Row(children: [
              Expanded(
                  child: Text('${list.length} lieux à découvrir',
                      style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.ink, fontSize: 16))),
              TextButton.icon(onPressed: _filters, icon: const Icon(Icons.tune, size: 18), label: const Text('Filtres')),
              TextButton.icon(
                  onPressed: () => setState(() => _map = !_map),
                  icon: Icon(_map ? Icons.view_list : Icons.map_outlined, size: 18),
                  label: Text(_map ? 'Liste' : 'Carte')),
            ]),
          ]),
        ),
        Expanded(child: _map ? _mapView(list) : _listView(list)),
      ]),
    );
  }

  Widget _listView(List<Map<String, Object?>> list) {
    if (list.isEmpty) {
      return const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
              alignment: Alignment.topCenter,
              child: InfoBox('Aucun lieu pour ces filtres. Élargissez la distance ou changez de catégorie.')));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final d = list[i];
        final m = moods[d['mood']]!;
        return PhotoCard(
          asset: Photos.destination(d),
          badge: '${m.label} · ${d['cat'] ?? ''}',
          title: d['name'] as String,
          subtitle: '${d['city'] ?? ''} · à ${_dist(d).round()} km · ${d['budget']} TND/j',
          onTap: () => _open(d),
        );
      },
    );
  }

  Widget _mapView(List<Map<String, Object?>> list) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: FlutterMap(
          options: MapOptions(initialCenter: _me, initialZoom: 6),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.moodtrip.moodtrip',
            ),
            MarkerLayer(markers: [
              Marker(
                point: _me,
                width: 36,
                height: 36,
                child: const Icon(Icons.person_pin_circle, color: AppColors.error, size: 36),
              ),
              for (final d in list)
                Marker(
                  point: LatLng(d['lat'] as double, d['lon'] as double),
                  width: 40,
                  height: 40,
                  child: GestureDetector(
                    onTap: () => _open(d),
                    child: Icon(Icons.location_on, color: moods[d['mood']]!.color, size: 40),
                  ),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Dialogue de gestion des catégories (CRUD).
class _CategoriesDialog extends StatefulWidget {
  const _CategoriesDialog();
  @override
  State<_CategoriesDialog> createState() => _CategoriesDialogState();
}

class _CategoriesDialogState extends State<_CategoriesDialog> {
  List<Map<String, Object?>> _c = [];
  final _ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Db.i.all('categories', orderBy: 'name');
    if (mounted) setState(() => _c = c);
  }

  Future<void> _add() async {
    final n = _ctl.text.trim();
    if (n.isEmpty) return;
    try {
      await Db.i.insert('categories', {'name': n});
      _ctl.clear();
    } catch (_) {
      if (mounted) toast(context, 'Catégorie déjà existante');
    }
    _load();
  }

  Future<void> _rename(Map<String, Object?> c) async {
    final t = TextEditingController(text: c['name'] as String);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Renommer'),
        content: TextField(controller: t),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('OK')),
        ],
      ),
    );
    if (ok == true && t.text.trim().isNotEmpty) {
      await Db.i.update('categories', c['id'] as int, {'name': t.text.trim()});
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catégories'),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(children: [
          Row(children: [
            Expanded(child: TextField(controller: _ctl, decoration: const InputDecoration(hintText: 'Nouvelle catégorie'))),
            IconButton(icon: const Icon(Icons.add_circle), onPressed: _add),
          ]),
          Expanded(
            child: ListView(children: [
              for (final c in _c)
                ListTile(
                  dense: true,
                  title: Text(c['name'] as String),
                  onTap: () => _rename(c),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () async {
                      await Db.i.delete('categories', c['id'] as int);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
    );
  }
}

/// Formulaire destination (création / modification).
class DestinationForm extends StatefulWidget {
  final Map<String, Object?>? dest;
  final List<Map<String, Object?>> cats;
  final LatLng me;
  const DestinationForm({super.key, this.dest, required this.cats, required this.me});
  @override
  State<DestinationForm> createState() => _DestinationFormState();
}

class _DestinationFormState extends State<DestinationForm> {
  final _f = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.dest?['name'] as String?);
  late final _city = TextEditingController(text: widget.dest?['city'] as String?);
  late final _desc = TextEditingController(text: widget.dest?['description'] as String?);
  late final _budget = TextEditingController(text: '${widget.dest?['budget'] ?? 50}');
  late final _lat = TextEditingController(text: '${widget.dest?['lat'] ?? widget.me.latitude}');
  late final _lon = TextEditingController(text: '${widget.dest?['lon'] ?? widget.me.longitude}');
  late int? _cat = widget.dest?['category_id'] as int?;
  late String _mood = (widget.dest?['mood'] as String?) ?? 'detente';

  Future<void> _save() async {
    if (!_f.currentState!.validate()) return;
    final v = <String, Object?>{
      'name': _name.text.trim(),
      'city': _city.text.trim(),
      'description': _desc.text.trim(),
      'category_id': _cat,
      'mood': _mood,
      'budget': toD(_budget.text).round(),
      'lat': toD(_lat.text),
      'lon': toD(_lon.text),
    };
    if (widget.dest == null) {
      await Db.i.insert('destinations', v);
    } else {
      await Db.i.update('destinations', widget.dest!['id'] as int, v);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(overline: 'Ajout / modification', title: widget.dest == null ? 'Nouvelle destination' : 'Éditer un lieu'),
      body: Form(
        key: _f,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nom'), validator: notEmpty),
          const SizedBox(height: 12),
          TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'Ville')),
          const SizedBox(height: 12),
          TextFormField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _cat,
            decoration: const InputDecoration(labelText: 'Catégorie'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Aucune')),
              for (final c in widget.cats)
                DropdownMenuItem(value: c['id'] as int, child: Text(c['name'] as String)),
            ],
            onChanged: (v) => _cat = v,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _mood,
            decoration: const InputDecoration(labelText: 'Mood associé'),
            items: [
              for (final e in moods.entries) DropdownMenuItem(value: e.key, child: Text(e.value.label)),
            ],
            onChanged: (v) => _mood = v!,
          ),
          const SizedBox(height: 12),
          TextFormField(
              controller: _budget,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Budget (TND / jour)'),
              validator: number),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextFormField(
                    controller: _lat,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Latitude'),
                    validator: number)),
            const SizedBox(width: 8),
            Expanded(
                child: TextFormField(
                    controller: _lon,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Longitude'),
                    validator: number)),
          ]),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Enregistrer')),
        ]),
      ),
    );
  }
}

/// Détail d'une destination : météo (HTTP), lieux touristiques (CRUD).
class DestinationDetail extends StatefulWidget {
  final Map<String, Object?> dest;
  final LatLng me;
  final VoidCallback? onChanged;
  const DestinationDetail({super.key, required this.dest, required this.me, this.onChanged});
  @override
  State<DestinationDetail> createState() => _DestinationDetailState();
}

class _DestinationDetailState extends State<DestinationDetail> {
  List<Map<String, Object?>> _sites = [];
  Weather? _w;
  bool _wDone = false;
  late Map<String, Object?> _d = widget.dest;

  int get _id => _d['id'] as int;

  @override
  void initState() {
    super.initState();
    _load();
    Weather.fetch(_d['lat'] as double, _d['lon'] as double).then((w) {
      if (mounted) {
        setState(() {
        _w = w;
        _wDone = true;
      });
      }
    });
  }

  void _goTo(String name, double lat, double lon) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => NavigationScreen(name: name, target: LatLng(lat, lon))));

  Future<void> _load() async {
    final s = await Db.i.all('tourist_sites', where: 'destination_id = ?', args: [_id]);
    if (mounted) setState(() => _sites = s);
  }

  Future<void> _siteDialog([Map<String, Object?>? s]) async {
    final name = TextEditingController(text: s?['name'] as String?);
    final type = TextEditingController(text: s?['type'] as String?);
    final lat = TextEditingController(text: '${s?['lat'] ?? _d['lat']}');
    final lon = TextEditingController(text: '${s?['lon'] ?? _d['lon']}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s == null ? 'Nouveau lieu' : 'Modifier le lieu'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
            TextField(controller: type, decoration: const InputDecoration(labelText: 'Type')),
            TextField(controller: lat, decoration: const InputDecoration(labelText: 'Latitude')),
            TextField(controller: lon, decoration: const InputDecoration(labelText: 'Longitude')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('OK')),
        ],
      ),
    );
    if (ok != true) return;
    final la = double.tryParse(lat.text.replaceAll(',', '.'));
    final lo = double.tryParse(lon.text.replaceAll(',', '.'));
    if (name.text.trim().isEmpty || la == null || lo == null) {
      if (mounted) toast(context, 'Nom et coordonnées valides requis');
      return;
    }
    final v = {'destination_id': _id, 'name': name.text.trim(), 'type': type.text.trim(), 'lat': la, 'lon': lo};
    if (s == null) {
      await Db.i.insert('tourist_sites', v);
    } else {
      await Db.i.update('tourist_sites', s['id'] as int, v);
    }
    _load();
  }

  Future<void> _edit() async {
    final nav = Navigator.of(context);
    final cats = await Db.i.all('categories', orderBy: 'name');
    final saved = await nav.push<bool>(
        MaterialPageRoute(builder: (_) => DestinationForm(dest: _d, cats: cats, me: widget.me)));
    if (saved == true) {
      final r = await Db.i.all('destinations', where: 'id = ?', args: [_id]);
      if (mounted) setState(() => _d = {..._d, ...r.first});
      widget.onChanged?.call();
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    if (!await confirm(context, 'Supprimer cette destination ?')) return;
    await Db.i.delete('destinations', _id);
    widget.onChanged?.call();
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final m = moods[_d['mood']]!;
    final km = Geo.km(widget.me, LatLng(_d['lat'] as double, _d['lon'] as double));
    return Scaffold(
      appBar: AppHeader(
        overline: '${_d['city'] ?? ''} · ${m.label}',
        title: _d['name'] as String,
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _edit),
          IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.error), onPressed: _delete),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        HeroPhoto(Photos.destination(_d), height: 230),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          Pill(m.label, selected: true),
          Pill('${km.round()} km'),
          Pill('${_d['budget']} TND/j'),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => _goTo(_d['name'] as String, _d['lat'] as double, _d['lon'] as double),
            icon: const Icon(Icons.directions_outlined),
            label: const Text('Itinéraire')),
        const SizedBox(height: 14),
        Text('${_d['description'] ?? ''}', style: TextStyle(color: context.colors.inkMuted, fontSize: 14, height: 1.4)),
        InfoBox(
            _w != null
                ? '${_w!.temp.toStringAsFixed(1)} °C · ${_w!.label} (Open-Meteo)'
                : (_wDone ? 'Météo indisponible (hors ligne)' : 'Chargement de la météo…'),
            icon: Icons.wb_sunny_outlined),
        const SectionTitle('Lieux à visiter'),
        if (_sites.isEmpty) const Text('Aucun lieu enregistré.'),
        for (final s in _sites)
          Card(
            child: ListTile(
              title: Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${s['type'] ?? ''}'),
              onTap: () => _siteDialog(s),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.directions_outlined),
                  tooltip: 'Itinéraire',
                  onPressed: () => _goTo(s['name'] as String, s['lat'] as double, s['lon'] as double),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await Db.i.delete('tourist_sites', s['id'] as int);
                    _load();
                  },
                ),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        FilledButton.icon(
            onPressed: () => _siteDialog(),
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Ajouter un lieu')),
      ]),
    );
  }
}
