import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';

/// Module 5 — destination surprise (secousse).
class SurpriseScreen extends StatefulWidget {
  const SurpriseScreen({super.key});
  @override
  State<SurpriseScreen> createState() => _SurpriseScreenState();
}

class _SurpriseScreenState extends State<SurpriseScreen> {
  StreamSubscription<UserAccelerometerEvent>? _acc;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  bool _accOk = true;
  bool _busy = false;
  double _budget = 200;
  LatLng? _me;

  @override
  void initState() {
    super.initState();
    Geo.locate().then((r) {
      if (mounted && r.$2) setState(() => _me = r.$1);
    });
    // Accéléromètre (hors gravité) : une secousse = norme > 15 m/s².
    _acc = userAccelerometerEventStream().listen((e) {
      final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (g > 15 && now.difference(_lastShake).inMilliseconds > 1500) {
        _lastShake = now;
        _surprise();
      }
    }, onError: (_) {
      if (mounted) setState(() => _accOk = false);
    });
  }

  @override
  void dispose() {
    _acc?.cancel();
    super.dispose();
  }

  /// Tire une destination selon le mood, le budget et (si dispo) la proximité.
  Future<void> _surprise() async {
    if (_busy || !mounted) return;
    _busy = true;
    final all = await Db.i.raw(
        'SELECT d.*, c.name AS cat FROM destinations d LEFT JOIN categories c ON c.id = d.category_id WHERE d.budget <= ?',
        [_budget.round()]);
    if (all.isEmpty) {
      if (mounted) toast(context, 'Aucune destination dans ce budget');
      _busy = false;
      return;
    }
    final byMood = all.where((d) => d['mood'] == Session.mood).toList();
    final pool = byMood.isNotEmpty ? byMood : all;
    final weights = pool.map((d) {
      if (_me == null) return 1.0;
      final km = Geo.km(_me!, LatLng(d['lat'] as double, d['lon'] as double));
      return 1 / (1 + km / 200);
    }).toList();
    var r = math.Random().nextDouble() * weights.reduce((a, b) => a + b);
    var idx = 0;
    for (; idx < pool.length - 1; idx++) {
      r -= weights[idx];
      if (r <= 0) break;
    }
    final pick = pool[idx];
    final id = await Db.i.insert('surprise_suggestions', {
      'user_id': Session.userId,
      'destination_id': pick['id'],
      'mood': Session.mood,
      'saved': 0,
      'created': DateTime.now().toIso8601String(),
    });
    if (!mounted) return;
    final again = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => SurpriseResult(dest: pick, suggestionId: id, me: _me)));
    _busy = false;
    if (again == true) _surprise();
  }

  @override
  Widget build(BuildContext context) {
    final m = moods[Session.mood]!;
    return Scaffold(
      appBar: const AppHeader(overline: 'Une envie d\'évasion ?', title: 'Place à l\'inattendu'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        HeroPhoto(Photos.tabarka, height: 190),
        const SizedBox(height: 18),
        Icon(Icons.vibration, size: 40, color: context.colors.ink),
        Text('Secouez. Découvrez. Partez.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: context.colors.ink)),
        Text('Un petit mouvement du téléphone suffit, ou touchez le bouton.',
            textAlign: TextAlign.center, style: TextStyle(color: context.colors.inkMuted)),
        const SectionTitle('Votre surprise sur mesure'),
        Wrap(spacing: 8, children: [
          Pill(m.label, selected: true),
          Pill('≤ ${_budget.round()} TND'),
          Pill(_me == null ? 'Partout' : 'Près de vous'),
        ]),
        Slider(value: _budget, min: 20, max: 300, divisions: 28, onChanged: (v) => setState(() => _budget = v)),
        if (!_accOk) const InfoBox('Accéléromètre indisponible : utilisez le bouton.', warn: true),
        FilledButton.icon(
            onPressed: _surprise, icon: const Icon(Icons.auto_awesome), label: const Text('Surprends-moi')),
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarnetScreen())),
            child: const Text('Historique de mes surprises')),
      ]),
    );
  }
}

/// Destination proposée.
class SurpriseResult extends StatefulWidget {
  final Map<String, Object?> dest;
  final int suggestionId;
  final LatLng? me;
  const SurpriseResult({super.key, required this.dest, required this.suggestionId, this.me});
  @override
  State<SurpriseResult> createState() => _SurpriseResultState();
}

class _SurpriseResultState extends State<SurpriseResult> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.dest;
    final m = moods[d['mood']]!;
    return Scaffold(
      appBar: AppHeader(overline: 'Votre mood a trouvé son écho', title: 'Et si on allait à ${d['name']} ?'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        HeroPhoto(Photos.destination(d), height: 260),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          Pill(m.label, selected: true),
          if (widget.me != null)
            Pill('À ${Geo.km(widget.me!, LatLng(d['lat'] as double, d['lon'] as double)).round()} km'),
          Pill('${d['budget']} TND/j'),
        ]),
        SectionTitle('${d['city']}'),
        Text('${d['description']}', style: TextStyle(color: context.colors.inkMuted, height: 1.4)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _saved
              ? null
              : () async {
                  await Db.i.update('surprise_suggestions', widget.suggestionId, {'saved': 1});
                  if (mounted) setState(() => _saved = true);
                },
          icon: Icon(_saved ? Icons.favorite : Icons.favorite_border),
          label: Text(_saved ? 'Sauvegardée' : 'Sauvegarder'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Autre idée')),
      ]),
    );
  }
}

/// Mon carnet : surprises, excursions, réservations.
class CarnetScreen extends StatefulWidget {
  const CarnetScreen({super.key});
  @override
  State<CarnetScreen> createState() => _CarnetScreenState();
}

class _CarnetScreenState extends State<CarnetScreen> {
  int _tab = 0;
  List<Map<String, Object?>> _history = [];
  List<Map<String, Object?>> _excursions = [];
  List<Map<String, Object?>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await Db.i.raw('''
      SELECT s.*, d.name AS dest, d.city FROM surprise_suggestions s
      JOIN destinations d ON d.id = s.destination_id
      WHERE s.user_id = ? ORDER BY s.id DESC''', [Session.userId]);
    final e = await Db.i.raw('''
      SELECT e.*, d.name AS dest FROM excursions e
      LEFT JOIN destinations d ON d.id = e.destination_id ORDER BY e.title''');
    final b = await Db.i.raw('''
      SELECT b.*, e.title, e.price FROM bookings b JOIN excursions e ON e.id = b.excursion_id
      WHERE b.user_id = ? ORDER BY b.date''', [Session.userId]);
    if (!mounted) return;
    setState(() {
      _history = h;
      _excursions = e;
      _bookings = b;
    });
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  Future<void> _excursionForm([Map<String, Object?>? ex]) async {
    final dests = await Db.i.all('destinations', orderBy: 'name');
    if (!mounted) return;
    await _push(ExcursionForm(excursion: ex, dests: dests));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(overline: 'Mon carnet', title: 'Les belles trouvailles', actions: [
        if (_tab == 1)
          IconButton(icon: const Icon(Icons.add), tooltip: 'Nouvelle excursion', onPressed: () => _excursionForm()),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Pills<int>(
            options: const {0: 'Surprises', 1: 'Excursions', 2: 'Réservations'},
            value: _tab,
            onChanged: (v) => setState(() => _tab = v)),
        const SizedBox(height: 10),
        ...switch (_tab) { 0 => _surprises(), 1 => _excursionList(), _ => _bookingList() },
      ]),
    );
  }

  List<Widget> _surprises() => [
        if (_history.isEmpty) const InfoBox('Aucune surprise pour l\'instant.'),
        for (final h in _history)
          Dismissible(
            key: ValueKey('s${h['id']}'),
            background: Container(color: AppColors.error),
            onDismissed: (_) async {
              setState(() => _history = _history.where((x) => x['id'] != h['id']).toList());
              await Db.i.delete('surprise_suggestions', h['id'] as int);
            },
            child: Card(
              child: ListTile(
                title: Text(h['dest'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${(h['created'] as String).substring(0, 10)} · ${moods[h['mood']]?.label ?? ''} · ${h['saved'] == 1 ? 'sauvegardée' : 'non sauvegardée'}'),
                trailing: IconButton(
                  icon: Icon(h['saved'] == 1 ? Icons.favorite : Icons.favorite_border, color: AppColors.error),
                  onPressed: () async {
                    await Db.i.update('surprise_suggestions', h['id'] as int, {'saved': h['saved'] == 1 ? 0 : 1});
                    _load();
                  },
                ),
              ),
            ),
          ),
      ];

  List<Widget> _excursionList() => [
        for (final e in _excursions)
          PhotoCard(
            asset: Photos.excursion(e),
            badge: '${e['difficulty']}',
            title: e['title'] as String,
            subtitle: '${e['dest'] ?? '—'} · ${e['price']} TND / pers.',
            onTap: () => _push(BookingScreen(excursion: e)),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') _excursionForm(e);
                if (v == 'del' && await confirm(context, 'Supprimer cette excursion ?')) {
                  await Db.i.delete('excursions', e['id'] as int);
                  _load();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Modifier')),
                PopupMenuItem(value: 'del', child: Text('Supprimer')),
              ],
            ),
          ),
      ];

  List<Widget> _bookingList() => [
        if (_bookings.isEmpty) const InfoBox('Aucune réservation. Choisissez une excursion.'),
        for (final b in _bookings)
          Card(
            child: ListTile(
              title: Text(b['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${b['date']} · ${b['persons']} pers. · ${(b['price'] as double) * (b['persons'] as int)} TND'),
              onTap: () {
                final e = _excursions.firstWhere((x) => x['id'] == b['excursion_id']);
                _push(BookingScreen(excursion: e, booking: b));
              },
              trailing: IconButton(
                icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
                onPressed: () async {
                  if (!await confirm(context, 'Annuler cette réservation ?')) return;
                  await Db.i.delete('bookings', b['id'] as int);
                  _load();
                },
              ),
            ),
          ),
      ];
}

/// Réservation (ou modification) d'une excursion.
class BookingScreen extends StatefulWidget {
  final Map<String, Object?> excursion;
  final Map<String, Object?>? booking;
  const BookingScreen({super.key, required this.excursion, this.booking});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTime _date = () {
    final today = DateUtils.dateOnly(DateTime.now());
    final d = DateTime.tryParse('${widget.booking?['date']}');
    return (d == null || d.isBefore(today)) ? today.add(const Duration(days: 7)) : d;
  }();
  late int _persons = widget.booking?['persons'] as int? ?? 1;

  Future<void> _save() async {
    final v = <String, Object?>{
      'excursion_id': widget.excursion['id'],
      'user_id': Session.userId,
      'date': _date.toIso8601String().substring(0, 10),
      'persons': _persons,
    };
    if (widget.booking == null) {
      await Db.i.insert('bookings', v);
    } else {
      await Db.i.update('bookings', widget.booking!['id'] as int, v);
    }
    if (!mounted) return;
    toast(context, 'Une belle journée en vue ! Réservation enregistrée.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.excursion;
    final total = (e['price'] as double) * _persons;
    return Scaffold(
      appBar: AppHeader(overline: widget.booking == null ? 'Réserver' : 'Modifier la réservation', title: e['title'] as String),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        HeroPhoto(Photos.excursion(e), height: 180),
        const SizedBox(height: 12),
        Text('${e['description'] ?? ''}', style: TextStyle(color: context.colors.inkMuted)),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: Text(_date.toIso8601String().substring(0, 10), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Touchez pour changer la date'),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () async {
              final d = await showDatePicker(
                  context: context, initialDate: _date, firstDate: DateTime.now(), lastDate: DateTime(2035));
              if (d != null) setState(() => _date = d);
            },
          ),
        ),
        Row(children: [
          const Expanded(child: Text('Participants', style: TextStyle(fontWeight: FontWeight.w700))),
          IconButton(icon: const Icon(Icons.remove), onPressed: _persons > 1 ? () => setState(() => _persons--) : null),
          Text('$_persons'),
          IconButton(icon: const Icon(Icons.add), onPressed: _persons < 20 ? () => setState(() => _persons++) : null),
        ]),
        InfoBox('$_persons × ${e['price']} TND = $total TND · aucun paiement réel', icon: Icons.confirmation_number_outlined),
        const SizedBox(height: 10),
        FilledButton(onPressed: _save, child: Text('Confirmer la réservation · $total TND')),
      ]),
    );
  }
}

class ExcursionForm extends StatefulWidget {
  final Map<String, Object?>? excursion;
  final List<Map<String, Object?>> dests;
  const ExcursionForm({super.key, this.excursion, required this.dests});
  @override
  State<ExcursionForm> createState() => _ExcursionFormState();
}

class _ExcursionFormState extends State<ExcursionForm> {
  final _f = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.excursion?['title'] as String?);
  late final _desc = TextEditingController(text: widget.excursion?['description'] as String?);
  late final _price = TextEditingController(text: '${widget.excursion?['price'] ?? 50}');
  late int? _dest = widget.excursion?['destination_id'] as int?;
  late String _diff = (widget.excursion?['difficulty'] as String?) ?? 'Facile';

  Future<void> _save() async {
    if (!_f.currentState!.validate()) return;
    final v = <String, Object?>{
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'destination_id': _dest,
      'price': toD(_price.text),
      'difficulty': _diff,
    };
    if (widget.excursion == null) {
      await Db.i.insert('excursions', v);
    } else {
      await Db.i.update('excursions', widget.excursion!['id'] as int, v);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(overline: 'Ajout / modification', title: widget.excursion == null ? 'Nouvelle excursion' : 'Éditer l\'excursion'),
      body: Form(
        key: _f,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Titre'), validator: notEmpty),
          const SizedBox(height: 12),
          TextFormField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _dest,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Destination'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Aucune')),
              for (final d in widget.dests) DropdownMenuItem(value: d['id'] as int, child: Text(d['name'] as String)),
            ],
            onChanged: (v) => _dest = v,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _diff,
            decoration: const InputDecoration(labelText: 'Difficulté'),
            items: const [
              DropdownMenuItem(value: 'Facile', child: Text('Facile')),
              DropdownMenuItem(value: 'Moyen', child: Text('Moyen')),
              DropdownMenuItem(value: 'Difficile', child: Text('Difficile')),
            ],
            onChanged: (v) => _diff = v!,
          ),
          const SizedBox(height: 12),
          TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Prix par personne (TND)'),
              validator: number),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Enregistrer')),
        ]),
      ),
    );
  }
}
