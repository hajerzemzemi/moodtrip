import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/db.dart';
import '../core/services.dart';

/// Module 5 — destination surprise (secousse), excursions, réservations.
class SurpriseScreen extends StatefulWidget {
  const SurpriseScreen({super.key});
  @override
  State<SurpriseScreen> createState() => _SurpriseScreenState();
}

class _SurpriseScreenState extends State<SurpriseScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 4, vsync: this);
  StreamSubscription<UserAccelerometerEvent>? _acc;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  bool _accOk = true;

  Map<String, Object?>? _current;
  double _budget = 200;
  LatLng? _me;
  List<Map<String, Object?>> _history = [];
  List<Map<String, Object?>> _excursions = [];
  List<Map<String, Object?>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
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
    }, onError: (_) => setState(() => _accOk = false));
  }

  @override
  void dispose() {
    _acc?.cancel();
    _tab.dispose();
    super.dispose();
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

  /// Tire une destination selon le mood, le budget et (si dispo) la proximité.
  Future<void> _surprise() async {
    final all = await Db.i.all('destinations', where: 'budget <= ?', args: [_budget.round()]);
    if (all.isEmpty) {
      if (mounted) toast(context, 'Aucune destination dans ce budget');
      return;
    }
    final byMood = all.where((d) => d['mood'] == Session.mood).toList();
    final pool = byMood.isNotEmpty ? byMood : all;
    // Pondération : plus la destination est proche, plus elle a de chances.
    final rnd = math.Random();
    final weights = pool.map((d) {
      if (_me == null) return 1.0;
      final km = Geo.km(_me!, LatLng(d['lat'] as double, d['lon'] as double));
      return 1 / (1 + km / 200);
    }).toList();
    var r = rnd.nextDouble() * weights.reduce((a, b) => a + b);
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
    await _load();
    if (!mounted) return;
    setState(() => _current = {...pick, 'suggestion_id': id});
    _tab.animateTo(0);
  }

  Future<void> _book([Map<String, Object?>? ex, Map<String, Object?>? booking]) async {
    var excursionId = ex?['id'] as int? ?? booking?['excursion_id'] as int?;
    var date = DateTime.tryParse('${booking?['date']}') ?? DateTime.now().add(const Duration(days: 7));
    var persons = booking?['persons'] as int? ?? 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(booking == null ? 'Réserver' : 'Modifier la réservation'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(ex ?? _excursions.firstWhere((e) => e['id'] == excursionId))['title']}'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(date.toIso8601String().substring(0, 10)),
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime(2035));
                if (d != null) setS(() => date = d);
              },
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(icon: const Icon(Icons.remove), onPressed: persons > 1 ? () => setS(() => persons--) : null),
              Text('$persons personne(s)'),
              IconButton(icon: const Icon(Icons.add), onPressed: persons < 20 ? () => setS(() => persons++) : null),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Valider')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final v = {
      'excursion_id': excursionId,
      'user_id': Session.userId,
      'date': date.toIso8601String().substring(0, 10),
      'persons': persons,
    };
    if (booking == null) {
      await Db.i.insert('bookings', v);
    } else {
      await Db.i.update('bookings', booking['id'] as int, v);
    }
    if (mounted) toast(context, 'Réservation enregistrée');
    _load();
  }

  Future<void> _excursionForm([Map<String, Object?>? ex]) async {
    final dests = await Db.i.all('destinations', orderBy: 'name');
    if (!mounted) return;
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => ExcursionForm(excursion: ex, dests: dests)));
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Surprise & excursions'),
        bottom: TabBar(controller: _tab, isScrollable: true, tabs: const [
          Tab(text: 'Surprise'),
          Tab(text: 'Excursions'),
          Tab(text: 'Réservations'),
          Tab(text: 'Historique'),
        ]),
      ),
      body: TabBarView(controller: _tab, children: [_surpriseTab(), _excursionsTab(), _bookingsTab(), _historyTab()]),
    );
  }

  Widget _surpriseTab() {
    final m = moods[Session.mood]!;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Icon(Icons.vibration, size: 72, color: m.color),
      Center(
        child: Text(_accOk ? 'Secouez votre téléphone !' : 'Accéléromètre indisponible : utilisez le bouton',
            style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      ),
      Center(child: Text('Mood actuel : ${m.label}')),
      const SizedBox(height: 12),
      Text('Budget max : ${_budget.round()} TND/jour'),
      Slider(value: _budget, min: 20, max: 300, divisions: 28, onChanged: (v) => setState(() => _budget = v)),
      Text(_me == null ? 'Position inconnue : tirage sans critère de proximité.' : 'Position détectée : les destinations proches sont favorisées.',
          style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 8),
      FilledButton.icon(onPressed: _surprise, icon: const Icon(Icons.casino), label: const Text('Surprenez-moi')),
      const SizedBox(height: 16),
      if (_current != null) _resultCard(_current!),
    ]);
  }

  Widget _resultCard(Map<String, Object?> d) {
    final dm = moods[d['mood']]!;
    final sid = d['suggestion_id'] as int;
    final saved = _history.any((h) => h['id'] == sid && h['saved'] == 1);
    return Card(
      color: dm.color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('✨ ${d['name']}', style: Theme.of(context).textTheme.headlineSmall),
          Text('${d['city']} · ${dm.label} · ${d['budget']} TND/j'),
          const SizedBox(height: 8),
          Text('${d['description']}'),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(
              onPressed: saved
                  ? null
                  : () async {
                      await Db.i.update('surprise_suggestions', sid, {'saved': 1});
                      await _load();
                    },
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
              label: Text(saved ? 'Sauvegardée' : 'Sauvegarder'),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: _surprise, child: const Text('Une autre')),
          ]),
        ]),
      ),
    );
  }

  Widget _excursionsTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
          heroTag: 'exc', onPressed: () => _excursionForm(), child: const Icon(Icons.add)),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: _excursions.length,
        itemBuilder: (_, i) {
          final e = _excursions[i];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.hiking),
              title: Text(e['title'] as String),
              subtitle: Text('${e['dest'] ?? '—'} · ${e['difficulty']} · ${e['price']} TND\n${e['description'] ?? ''}'),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'book') _book(e);
                  if (v == 'edit') _excursionForm(e);
                  if (v == 'del' && await confirm(context, 'Supprimer cette excursion ?')) {
                    await Db.i.delete('excursions', e['id'] as int);
                    _load();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'book', child: Text('Réserver')),
                  PopupMenuItem(value: 'edit', child: Text('Modifier')),
                  PopupMenuItem(value: 'del', child: Text('Supprimer')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bookingsTab() {
    if (_bookings.isEmpty) return const Center(child: Text('Aucune réservation.'));
    return ListView(children: [
      for (final b in _bookings)
        ListTile(
          leading: const Icon(Icons.event_available),
          title: Text(b['title'] as String),
          subtitle: Text('${b['date']} · ${b['persons']} pers. · ${(b['price'] as double) * (b['persons'] as int)} TND'),
          onTap: () => _book(null, b),
          trailing: IconButton(
            icon: const Icon(Icons.cancel),
            onPressed: () async {
              await Db.i.delete('bookings', b['id'] as int);
              _load();
            },
          ),
        ),
    ]);
  }

  Widget _historyTab() {
    if (_history.isEmpty) return const Center(child: Text('Aucune surprise pour l\'instant.'));
    return ListView(children: [
      for (final h in _history)
        Dismissible(
          key: ValueKey('s${h['id']}'),
          background: Container(color: Colors.red),
          onDismissed: (_) async {
            await Db.i.delete('surprise_suggestions', h['id'] as int);
            _load();
          },
          child: ListTile(
            leading: Icon(h['saved'] == 1 ? Icons.bookmark : Icons.history),
            title: Text(h['dest'] as String),
            subtitle: Text('${h['city']} · ${moods[h['mood']]?.label ?? ''} · ${(h['created'] as String).substring(0, 16).replaceFirst('T', ' ')}'),
            trailing: IconButton(
              icon: Icon(h['saved'] == 1 ? Icons.bookmark_remove : Icons.bookmark_add),
              onPressed: () async {
                await Db.i.update('surprise_suggestions', h['id'] as int, {'saved': h['saved'] == 1 ? 0 : 1});
                _load();
              },
            ),
          ),
        ),
    ]);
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
      appBar: AppBar(title: Text(widget.excursion == null ? 'Nouvelle excursion' : 'Modifier l\'excursion')),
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
