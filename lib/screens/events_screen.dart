import 'dart:async';
import 'package:flutter/material.dart';

import '../core/db.dart';
import '../core/services.dart';

/// Module 3 — événements, inscriptions, recommandation selon la luminosité.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);
  List<Map<String, Object?>> _events = [];
  List<Map<String, Object?>> _mine = [];
  List<Map<String, Object?>> _cats = [];
  int? _cat;
  double? _lux;
  String _luxSource = 'mesure en cours…';
  StreamSubscription<double>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _startLight();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tab.dispose();
    super.dispose();
  }

  /// Luminosité : capteur matériel, sinon estimation via la météo (HTTP).
  void _startLight() {
    _sub = LightSensor.stream().listen(
      (v) {
        if (mounted) {
          setState(() {
          _lux = v;
          _luxSource = 'capteur de luminosité';
        });
        }
      },
      onError: (_) async {
        final w = await Weather.fetch(36.8065, 10.1815);
        if (!mounted) return;
        setState(() {
          _lux = w?.estimatedLux;
          _luxSource = w == null ? 'indisponible' : 'estimation météo (pas de capteur)';
        });
      },
    );
  }

  Future<void> _load() async {
    final e = await Db.i.raw('''
      SELECT e.*, c.name AS cat, s.name AS site,
        (SELECT COUNT(*) FROM event_registrations r WHERE r.event_id = e.id) AS taken
      FROM events e
      LEFT JOIN categories c ON c.id = e.category_id
      LEFT JOIN tourist_sites s ON s.id = e.site_id
      ORDER BY e.date, e.time''');
    final m = await Db.i.raw('''
      SELECT r.id AS reg_id, e.* FROM event_registrations r
      JOIN events e ON e.id = r.event_id WHERE r.user_id = ? ORDER BY e.date''', [Session.userId]);
    final c = await Db.i.all('categories', orderBy: 'name');
    if (!mounted) return;
    setState(() {
      _events = e;
      _mine = m;
      _cats = c;
    });
  }

  /// true = plein air conseillé, false = intérieur conseillé, null = indifférent.
  bool? get _preferOutdoor {
    final l = _lux;
    if (l == null) return null;
    if (l >= 2000) return true;
    if (l <= 300) return false;
    return null;
  }

  String get _advice {
    final p = _preferOutdoor;
    if (_lux == null) return 'Luminosité inconnue';
    final l = '${_lux!.round()} lux';
    if (p == true) return '$l · Beau temps : privilégiez les activités en plein air';
    if (p == false) return '$l · Faible luminosité : privilégiez les activités en intérieur';
    return '$l · Luminosité moyenne : tout est possible';
  }

  Future<void> _register(Map<String, Object?> e) async {
    final left = (e['seats'] as int) - (e['taken'] as int);
    if (left <= 0) {
      toast(context, 'Événement complet');
      return;
    }
    try {
      await Db.i.insert('event_registrations', {
        'event_id': e['id'],
        'user_id': Session.userId,
        'created': DateTime.now().toIso8601String(),
      });
      if (mounted) toast(context, 'Inscription confirmée');
    } catch (_) {
      if (mounted) toast(context, 'Vous êtes déjà inscrit');
    }
    _load();
  }

  Future<void> _cancel(int regId) async {
    await Db.i.delete('event_registrations', regId);
    if (mounted) toast(context, 'Inscription annulée');
    _load();
  }

  Future<void> _edit([Map<String, Object?>? e]) async {
    final sites = await Db.i.all('tourist_sites', orderBy: 'name');
    if (!mounted) return;
    final ok = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => EventForm(event: e, cats: _cats, sites: sites)));
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final regIds = {for (final m in _mine) m['id'] as int: m['reg_id'] as int};
    var list = _events.where((e) => _cat == null || e['category_id'] == _cat).toList();
    // Les événements correspondant à la luminosité passent en premier.
    final p = _preferOutdoor;
    if (p != null) {
      list.sort((a, b) {
        final sa = (a['outdoor'] == 1) == p ? 0 : 1;
        final sb = (b['outdoor'] == 1) == p ? 0 : 1;
        return sa.compareTo(sb);
      });
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Événements'),
        bottom: TabBar(controller: _tab, tabs: [
          const Tab(text: 'Tous'),
          Tab(text: 'Mes inscriptions (${_mine.length})'),
        ]),
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        MaterialBanner(
          padding: const EdgeInsets.all(12),
          leading: Icon(p == false ? Icons.home : (p == true ? Icons.wb_sunny : Icons.light_mode)),
          content: Text('$_advice\nSource : $_luxSource'),
          actions: const [SizedBox.shrink()],
        ),
        Expanded(
          child: TabBarView(controller: _tab, children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonFormField<int?>(
                  initialValue: _cat,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Toutes')),
                    for (final c in _cats)
                      DropdownMenuItem(value: c['id'] as int, child: Text(c['name'] as String)),
                  ],
                  onChanged: (v) => setState(() => _cat = v),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => _eventCard(list[i], regIds[list[i]['id']], p),
                ),
              ),
            ]),
            _mine.isEmpty
                ? const Center(child: Text('Aucune inscription.'))
                : ListView(children: [
                    for (final m in _mine)
                      ListTile(
                        leading: const Icon(Icons.confirmation_number),
                        title: Text(m['title'] as String),
                        subtitle: Text('${m['date']} à ${m['time']}'),
                        trailing: TextButton(
                            onPressed: () => _cancel(m['reg_id'] as int), child: const Text('Annuler')),
                      ),
                  ]),
          ]),
        ),
      ]),
    );
  }

  Widget _eventCard(Map<String, Object?> e, int? regId, bool? preferOutdoor) {
    final left = (e['seats'] as int) - (e['taken'] as int);
    final outdoor = e['outdoor'] == 1;
    final match = preferOutdoor != null && outdoor == preferOutdoor;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: match
          ? RoundedRectangleBorder(
              side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
              borderRadius: BorderRadius.circular(12))
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(e['title'] as String, style: Theme.of(context).textTheme.titleMedium)),
            if (match) const Chip(label: Text('Recommandé')),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') _edit(e);
                if (v == 'del' && await confirm(context, 'Supprimer cet événement ?')) {
                  await Db.i.delete('events', e['id'] as int);
                  _load();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Modifier')),
                PopupMenuItem(value: 'del', child: Text('Supprimer')),
              ],
            ),
          ]),
          Text('${e['description'] ?? ''}'),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            Chip(avatar: const Icon(Icons.calendar_today, size: 16), label: Text('${e['date']} ${e['time']}')),
            Chip(avatar: Icon(outdoor ? Icons.park : Icons.home, size: 16), label: Text(outdoor ? 'Plein air' : 'Intérieur')),
            Chip(label: Text('${e['price']} TND')),
            Chip(label: Text('$left places')),
            if (e['site'] != null) Chip(avatar: const Icon(Icons.place, size: 16), label: Text(e['site'] as String)),
          ]),
          Align(
            alignment: Alignment.centerRight,
            child: regId != null
                ? OutlinedButton(onPressed: () => _cancel(regId), child: const Text('Annuler mon inscription'))
                : FilledButton(onPressed: left > 0 ? () => _register(e) : null, child: const Text('S\'inscrire')),
          ),
        ]),
      ),
    );
  }
}

class EventForm extends StatefulWidget {
  final Map<String, Object?>? event;
  final List<Map<String, Object?>> cats;
  final List<Map<String, Object?>> sites;
  const EventForm({super.key, this.event, required this.cats, required this.sites});
  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  final _f = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.event?['title'] as String?);
  late final _desc = TextEditingController(text: widget.event?['description'] as String?);
  late final _price = TextEditingController(text: '${widget.event?['price'] ?? 0}');
  late final _seats = TextEditingController(text: '${widget.event?['seats'] ?? 20}');
  late DateTime _date = DateTime.tryParse('${widget.event?['date']}') ?? DateTime.now().add(const Duration(days: 7));
  late TimeOfDay _time = () {
    final t = (widget.event?['time'] as String?)?.split(':');
    return t == null ? const TimeOfDay(hour: 18, minute: 0) : TimeOfDay(hour: int.parse(t[0]), minute: int.parse(t[1]));
  }();
  late int? _cat = widget.event?['category_id'] as int?;
  late int? _site = widget.event?['site_id'] as int?;
  late bool _outdoor = widget.event?['outdoor'] == 1;

  String get _dateStr => _date.toIso8601String().substring(0, 10);
  String get _timeStr =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (!_f.currentState!.validate()) return;
    final v = <String, Object?>{
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'category_id': _cat,
      'site_id': _site,
      'date': _dateStr,
      'time': _timeStr,
      'price': toD(_price.text),
      'seats': toD(_seats.text).round(),
      'outdoor': _outdoor ? 1 : 0,
    };
    if (widget.event == null) {
      await Db.i.insert('events', v);
    } else {
      await Db.i.update('events', widget.event!['id'] as int, v);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.event == null ? 'Nouvel événement' : 'Modifier l\'événement')),
      body: Form(
        key: _f,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Titre'), validator: notEmpty),
          const SizedBox(height: 12),
          TextFormField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _cat,
            decoration: const InputDecoration(labelText: 'Catégorie'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Aucune')),
              for (final c in widget.cats) DropdownMenuItem(value: c['id'] as int, child: Text(c['name'] as String)),
            ],
            onChanged: (v) => _cat = v,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _site,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Lieu touristique'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Aucun')),
              for (final s in widget.sites) DropdownMenuItem(value: s['id'] as int, child: Text(s['name'] as String)),
            ],
            onChanged: (v) => _site = v,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(_dateStr),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035));
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(_timeStr),
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: _time);
                  if (t != null) setState(() => _time = t);
                },
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tarif (TND)'),
                    validator: number)),
            const SizedBox(width: 8),
            Expanded(
                child: TextFormField(
                    controller: _seats,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Places'),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : 'Entier > 0')),
          ]),
          SwitchListTile(
              title: const Text('Activité en plein air'),
              value: _outdoor,
              onChanged: (v) => setState(() => _outdoor = v)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('Enregistrer')),
        ]),
      ),
    );
  }
}
