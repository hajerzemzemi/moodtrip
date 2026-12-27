import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:moodtrip/core/routing.dart';

void main() {
  final route = RoadRoute.parse({
    'code': 'Ok',
    'routes': [
      {
        'distance': 2000,
        'duration': 240,
        'geometry': {
          'coordinates': [
            [10.0, 36.0],
            [10.0, 36.009],
            [10.011, 36.009],
          ]
        },
        'legs': [
          {
            'steps': [
              {'distance': 1000, 'name': '', 'maneuver': {'type': 'depart'}},
              {'distance': 1000, 'name': 'Rue A', 'maneuver': {'type': 'turn', 'modifier': 'right'}},
              {'distance': 0, 'name': '', 'maneuver': {'type': 'arrive'}},
            ]
          }
        ]
      }
    ]
  })!;

  test('annonce la prochaine manœuvre selon la position', () {
    final p = route.progress(const LatLng(36.0045, 10.0));
    expect(p.along, closeTo(500, 20));
    expect(p.away, lessThan(5));
    expect(route.nextStep(p.along)!.text, 'Tournez à droite sur Rue A');
    expect(route.nextStep(1500)!.text, 'Vous arrivez à destination');
  });

  test('détecte la sortie du tracé', () {
    expect(route.progress(const LatLng(36.0045, 10.003)).away, greaterThan(80));
  });

  test('formate distance et durée', () {
    expect(formatDistance(347), '350 m');
    expect(formatDistance(2400), '2.4 km');
    expect(formatDuration(3900), '1 h 05');
  });
}
