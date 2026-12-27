import 'dart:async';
import 'package:flutter/material.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';

/// Module 3 — événements, inscriptions, recommandation selon la luminosité.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  List<Map<String, Object?>> _events = [];
  List<Map<String, Object?>> _cats = [];
  Set<int> _mine = {};
  int? _cat;
  bool _onlyMine = false;
  /// 'auto' suit la luminosité ; sinon choix manuel.
  String _place = 'auto';
  double? _lux;
  String _luxSource = 'mesure en cours';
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
          _luxSource = w == null ? 'indisponible' : 'estimation météo';
        });
      },
    );
  }

  Future<void> _load() async {
    final e = await queryEvents();
    final m = await Db.i.all('event_registrations', where: 'user_id = ?', args: [Session.userId]);
    final c = await Db.i.all('categories', orderBy: 'name');
    if (!mounted) return;
    setState(() {
      _events = e;
      _mine = m.map((r) => r['event_id'] as int).toSet();
      _cats = c;
    });
  }

  bool? get _preferOutdoor {
    final l = _lux;
    if (l == null) return null;
    if (l >= 2000) return true;
    if (l <= 300) return false;
    return null;
  }

  String get _advice {
    final p = _preferOutdoor;
    if (_lux == null) return 'Luminosité inconnue : choisissez ci-dessous.';
    final base = '${_lux!.round()} lux ($_luxSource). ';
    if (p == true) return '${base}Belle lumière : envie d\'extérieur ?';
    if (p == false) return '${base}Lumière faible : envie d\'intérieur ?';
    return '${base}Lumière moyenne : tout est possible.';
  }

  Future<void> _edit() async {
    final sites = await Db.i.all('tourist_sites', orderBy: 'name');
    if (!mounted) return;
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => EventForm(cats: _cats, sites: sites)));
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _preferOutdoor;
    final list = _events.where((e) {
      if (_cat != null && e['category_id'] != _cat) return false;
      if (_onlyMine && !_mine.contains(e['id'])) return false;
      if (_place == 'in' && e['outdoor'] == 1) return false;
      if (_place == 'out' && e['outdoor'] != 1) return false;
      return true;
    }).toList();
    if (_place == 'auto' && p != null) {
      int rank(Map<String, Object?> e) => (e['outdoor'] == 1) == p ? 0 : 1;
      list.sort((a, b) => rank(a).compareTo(rank(b)));
    }
    final used = _events.map((e) => e['category_id']).toSet();
    return Scaffold(
      appBar: AppHeader(overline: 'Expos, festivals et visites', title: 'À vivre en Tunisie', actions: [
        IconButton(icon: const Icon(Icons.add), tooltip: 'Ajouter un événement', onPressed: _edit),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Pills<int?>(
            options: {
              null: 'Tout',
              for (final c in _cats)
                if (used.contains(c['id'])) c['id'] as int: c['name'] as String
            },
            value: _cat,
            onChanged: (v) => setState(() => _cat = v)),
        InfoBox(_advice, icon: Icons.lightbulb_outline),
        Wrap(spacing: 8, children: [
          Pill('Intérieur', selected: _place == 'in', onTap: () => setState(() => _place = _place == 'in' ? 'auto' : 'in')),
          Pill('Extérieur', selected: _place == 'out', onTap: () => setState(() => _place = _place == 'out' ? 'auto' : 'out')),
          Pill('Mes inscriptions (${_mine.length})', selected: _onlyMine, onTap: () => setState(() => _onlyMine = !_onlyMine)),
        ]),
        const SectionTitle('Pour votre curiosité'),
        if (list.isEmpty) const InfoBox('Aucune activité ne correspond.'),
        for (final e in list)
          PhotoCard(
            asset: Photos.event(e),
            badge: '${e['outdoor'] == 1 ? 'Extérieur' : 'Intérieur'}'
                '${_mine.contains(e['id']) ? ' · Inscrit' : (p != null && (e['outdoor'] == 1) == p ? ' · Recommandé' : '')}',
            title: e['title'] as String,
            subtitle: '${e['cat'] ?? ''} · ${e['date']} · ${e['time']} · ${e['price']} TND',
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetail(id: e['id'] as int)));
              _load();
            },
          ),
      ]),
    );
  }
}

Future<List<Map<String, Object?>>> queryEvents([int? id]) => Db.i.raw('''
  SELECT e.*, c.name AS cat, s.name AS site,
    (SELECT COUNT(*) FROM event_registrations r WHERE r.event_id = e.id) AS taken
  FROM events e
  LEFT JOIN categories c ON c.id = e.category_id
  LEFT JOIN tourist_sites s ON s.id = e.site_id
  ${id == null ? '' : 'WHERE e.id = $id'}
  ORDER BY e.date, e.time''');

/// Fiche d'un événement : inscription, annulation, modification.
class EventDetail extends StatefulWidget {
  final int id;
  const EventDetail({super.key, required this.id});
  @override
  State<EventDetail> createState() => _EventDetailState();
}

class _EventDetailState extends State<EventDetail> {
  Map<String, Object?>? _e;
  int? _regId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final e = await queryEvents(widget.id);
    final r = await Db.i.all('event_registrations',
        where: 'event_id = ? AND user_id = ?', args: [widget.id, Session.userId]);
    if (!mounted || e.isEmpty) return;
    setState(() {
      _e = e.first;
      _regId = r.isEmpty ? null : r.first['id'] as int;
    });
  }

  Future<void> _register() async {
    await Db.i.insert('event_registrations', {
      'event_id': widget.id,
      'user_id': Session.userId,
      'created': DateTime.now().toIso8601String(),
    });
    if (mounted) toast(context, 'Votre place est réservée');
    _load();
  }

  Future<void> _cancel() async {
    if (!await confirm(context, 'Annuler cette inscription ?')) return;
    await Db.i.delete('event_registrations', _regId!);
    if (mounted) toast(context, 'Inscription annulée');
    _load();
  }

  Future<void> _edit() async {
    final nav = Navigator.of(context);
    final cats = await Db.i.all('categories', orderBy: 'name');
    final sites = await Db.i.all('tourist_sites', orderBy: 'name');
    final ok = await nav.push<bool>(
        MaterialPageRoute(builder: (_) => EventForm(event: _e, cats: cats, sites: sites)));
    if (ok == true) _load();
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    if (!await confirm(context, 'Supprimer cet événement ?')) return;
    await Db.i.delete('events', widget.id);
    nav.pop();
  }

  Widget _row(String title, String sub, IconData icon) => ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub),
        trailing: Icon(icon, color: context.colors.ink),
      );

  @override
  Widget build(BuildContext context) {
    final e = _e;
    if (e == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final left = (e['seats'] as int) - (e['taken'] as int);
    final outdoor = e['outdoor'] == 1;
    return Scaffold(
      appBar: AppHeader(
        overline: '${e['cat'] ?? 'Activité'} · ${outdoor ? 'extérieur' : 'intérieur'}',
        title: e['title'] as String,
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _edit),
          IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.error), onPressed: _delete),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        HeroPhoto(Photos.event(e)),
        const SizedBox(height: 14),
        Text('${e['description'] ?? ''}', style: TextStyle(color: context.colors.inkMuted, height: 1.4)),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            _row('${e['date']}', 'à ${e['time']}', Icons.calendar_today_outlined),
            _row('${e['site'] ?? 'Lieu à préciser'}', 'Point de rendez-vous', Icons.place_outlined),
            _row('${e['price']} TND par personne', '$left places disponibles', Icons.confirmation_number_outlined),
          ]),
        ),
        if (_regId != null) const InfoBox('Vous êtes inscrit à cette activité.', icon: Icons.check_circle_outline),
        const SizedBox(height: 10),
        _regId == null
            ? FilledButton(
                onPressed: left > 0 ? _register : null,
                child: Text(left > 0 ? 'M\'inscrire · ${e['price']} TND' : 'Complet'))
            : OutlinedButton(onPressed: _cancel, child: const Text('Annuler mon inscription')),
      ]),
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
      appBar: AppHeader(overline: 'Ajout / modification', title: widget.event == null ? 'Nouvel événement' : 'Éditer l\'événement'),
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
