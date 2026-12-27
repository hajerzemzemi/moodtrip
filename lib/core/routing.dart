import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'services.dart';

/// Une manœuvre de l'itinéraire, à [offset] mètres du départ.
class RouteStep {
  final String text;
  final double offset;
  const RouteStep(this.text, this.offset);
}

/// Position projetée sur le tracé : distance parcourue et écart (mètres).
typedef RouteProgress = ({double along, double away});

/// Itinéraire routier calculé par OSRM (serveur public, sans clé, voiture).
class RoadRoute {
  final List<LatLng> points;
  final double meters;
  final double seconds;
  final List<RouteStep> steps;
  RoadRoute(this.points, this.meters, this.seconds, this.steps);

  static double _m(LatLng a, LatLng b) => Geo.km(a, b) * 1000;

  static Future<RoadRoute?> fetch(LatLng from, LatLng to) async {
    try {
      final uri = Uri.https(
          'router.project-osrm.org',
          '/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
          {'overview': 'full', 'geometries': 'geojson', 'steps': 'true'});
      final res = await http.get(uri, headers: {'User-Agent': 'MoodTrip'}).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      return parse(json.decode(res.body) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static RoadRoute? parse(Map<String, dynamic> body) {
    final routes = body['routes'] as List?;
    if (body['code'] != 'Ok' || routes == null || routes.isEmpty) return null;
    final r = routes.first as Map<String, dynamic>;
    final points = [
      for (final c in (r['geometry'] as Map)['coordinates'] as List)
        LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())
    ];
    if (points.length < 2) return null;
    final steps = <RouteStep>[];
    var offset = 0.0;
    for (final leg in r['legs'] as List) {
      for (final s in (leg as Map)['steps'] as List) {
        final man = (s as Map)['maneuver'] as Map;
        steps.add(RouteStep(
            instruction(man['type'] as String, man['modifier'] as String?, s['name'] as String?), offset));
        offset += (s['distance'] as num).toDouble();
      }
    }
    return RoadRoute(points, (r['distance'] as num).toDouble(), (r['duration'] as num).toDouble(), steps);
  }

  /// Phrase en français pour une manœuvre OSRM.
  static String instruction(String type, String? modifier, String? road) {
    final on = (road == null || road.isEmpty) ? '' : ' sur $road';
    final side = switch (modifier) {
      'left' => 'à gauche',
      'right' => 'à droite',
      'slight left' => 'légèrement à gauche',
      'slight right' => 'légèrement à droite',
      'sharp left' => 'franchement à gauche',
      'sharp right' => 'franchement à droite',
      _ => null,
    };
    if (type == 'depart') return 'Partez$on';
    if (type == 'arrive') return 'Vous arrivez à destination';
    if (type == 'roundabout' || type == 'rotary') return 'Prenez le rond-point$on';
    if (modifier == 'uturn') return 'Faites demi-tour$on';
    if (side == null) return 'Continuez tout droit$on';
    return 'Tournez $side$on';
  }

  /// Projette [p] sur le tracé (approximation plane, suffisante à cette échelle).
  RouteProgress progress(LatLng p) {
    final k = math.cos(p.latitude * math.pi / 180);
    var total = 0.0;
    var best = (along: 0.0, away: double.infinity);
    for (var i = 0; i + 1 < points.length; i++) {
      final a = points[i], b = points[i + 1];
      final dx = (b.longitude - a.longitude) * k, dy = b.latitude - a.latitude;
      final px = (p.longitude - a.longitude) * k, py = p.latitude - a.latitude;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : ((px * dx + py * dy) / len2).clamp(0.0, 1.0);
      final q = LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t);
      final seg = _m(a, b);
      final away = _m(p, q);
      if (away < best.away) best = (along: total + seg * t, away: away);
      total += seg;
    }
    // Ramène la longueur mesurée à la distance annoncée par OSRM.
    return (along: total == 0 ? 0 : best.along * meters / total, away: best.away);
  }

  /// Prochaine manœuvre devant la distance parcourue [along].
  RouteStep? nextStep(double along) {
    for (final s in steps) {
      if (s.offset > along + 10) return s;
    }
    return steps.isEmpty ? null : steps.last;
  }
}

String formatDistance(double m) =>
    m < 1000 ? '${(m / 10).round() * 10} m' : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0)} km';

String formatDuration(double s) {
  final min = math.max(1, (s / 60).round());
  return min < 60 ? '$min min' : '${min ~/ 60} h ${(min % 60).toString().padLeft(2, '0')}';
}
