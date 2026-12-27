import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/routing.dart';
import '../core/services.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';

/// Carte avec itinéraire depuis la position GPS, guidage et boussole.
class NavigationScreen extends StatefulWidget {
  final String name;
  final LatLng target;
  const NavigationScreen({super.key, required this.name, required this.target});
  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  final _map = MapController();
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<MagnetometerEvent>? _magSub;

  LatLng _me = Geo.tunis;
  bool _gps = false;
  bool _mapReady = false;
  RoadRoute? _route;
  RouteProgress _progress = (along: 0, away: 0);
  bool _loading = true;
  DateTime _lastFetch = DateTime(0);

  double _heading = 0; // degrés depuis le nord
  double _speed = 0; // m/s
  bool _navigating = false;
  bool _follow = true;
  bool _headingUp = true;
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    _magSub = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
      // En roulant, le cap GPS est plus fiable que le magnétomètre.
      if (_speed > 3) return;
      // Téléphone à plat : le nord est dans la direction (x, y) du champ.
      _turnTo((math.atan2(-e.x, e.y) * 180 / math.pi + 360) % 360, 0.15);
    }, onError: (_) {});
    _init();
  }

  Future<void> _init() async {
    final (pos, real) = await Geo.locate();
    if (!mounted) return;
    setState(() {
      _me = pos;
      _gps = real;
    });
    await _loadRoute();
    if (!mounted) return;
    _fit();
    // Même sans position immédiate (GPS lent), on continue d'écouter.
    final perm = await Geolocator.checkPermission();
    if (mounted && (perm == LocationPermission.always || perm == LocationPermission.whileInUse)) {
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 3),
      ).listen(_onPosition, onError: (_) {});
    }
  }

  Future<void> _loadRoute() async {
    _lastFetch = DateTime.now();
    setState(() => _loading = true);
    final r = await RoadRoute.fetch(_me, widget.target);
    if (!mounted) return;
    setState(() {
      // Un recalcul raté garde l'ancien tracé.
      if (r != null) {
        _route = r;
        _progress = r.progress(_me);
      }
      _loading = false;
    });
  }

  void _onPosition(Position p) {
    if (!mounted) return;
    final firstFix = !_gps;
    setState(() {
      _gps = true;
      _me = LatLng(p.latitude, p.longitude);
      _speed = p.speed;
      if (_route != null) _progress = _route!.progress(_me);
      if (_navigating && Geo.km(_me, widget.target) < 0.04) {
        _arrived = true;
        _navigating = false;
      }
    });
    // À l'arrivée, le suivi s'arrête : on montre quand même la position finale.
    if (_arrived && _mapReady) _map.moveAndRotate(_me, 17, 0);
    if (p.speed > 3) _turnTo(p.heading, 1);
    // Première position réelle : le tracé partait de Tunis, on le refait.
    if (firstFix) {
      _loadRoute().then((_) {
        if (mounted) _fit();
      });
      return;
    }
    _recenter();
    // Hors du tracé : recalcul, au plus une fois toutes les 15 s.
    if (_navigating &&
        !_loading &&
        _progress.away > 80 &&
        DateTime.now().difference(_lastFetch).inSeconds > 15) {
      _loadRoute();
    }
  }

  /// Lissage circulaire du cap ; ignore les variations de moins d'un degré.
  void _turnTo(double target, double weight) {
    var diff = target - _heading;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    if ((diff * weight).abs() < 1 || !mounted) return;
    setState(() => _heading = (_heading + diff * weight + 360) % 360);
    _recenter();
  }

  void _recenter() {
    if (!_mapReady || !_navigating || !_follow) return;
    _map.moveAndRotate(_me, _map.camera.zoom, _headingUp ? -_heading : 0);
  }

  void _fit() {
    if (!_mapReady) return;
    _map.rotate(0);
    _map.fitCamera(CameraFit.coordinates(
      coordinates: _route?.points ?? [_me, widget.target],
      padding: const EdgeInsets.fromLTRB(50, 90, 50, 50),
      maxZoom: 16,
    ));
  }

  void _start() {
    setState(() {
      _navigating = true;
      _follow = true;
      _arrived = false;
    });
    _map.moveAndRotate(_me, 17, _headingUp ? -_heading : 0);
  }

  void _stop() {
    setState(() => _navigating = false);
    _fit();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _magSub?.cancel();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final route = _route;
    final next = route?.nextStep(_progress.along);
    return Scaffold(
      appBar: AppHeader(overline: _navigating ? 'Navigation en cours' : 'Itinéraire', title: widget.name),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: widget.target,
                initialZoom: 13,
                onMapReady: () {
                  _mapReady = true;
                  _fit();
                },
                // Un geste de l'utilisateur suspend le suivi automatique.
                onPositionChanged: (_, byUser) {
                  if (byUser && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.moodtrip.moodtrip'),
                PolylineLayer(polylines: [
                  if (route != null)
                    Polyline(points: route.points, color: c.ink, strokeWidth: 6)
                  else if (!_loading)
                    Polyline(
                        points: [_me, widget.target],
                        color: c.ink,
                        strokeWidth: 3,
                        pattern: const StrokePattern.dotted()),
                ]),
                MarkerLayer(markers: [
                  Marker(
                    point: widget.target,
                    width: 44,
                    height: 44,
                    rotate: true,
                    alignment: Alignment.topCenter,
                    child: const Icon(Icons.location_on, color: AppColors.error, size: 44),
                  ),
                  Marker(
                    point: _me,
                    width: 40,
                    height: 40,
                    child: Transform.rotate(
                      angle: _heading * math.pi / 180,
                      child: Container(
                        decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                        child: Icon(Icons.navigation, color: c.ink, size: 28),
                      ),
                    ),
                  ),
                ]),
                const Align(alignment: Alignment.bottomRight, child: ColoredBox(color: Color(0xCCFFFFFF), child: Text(' © OpenStreetMap · OSRM ', style: TextStyle(fontSize: 10, color: Colors.black87)))),
              ],
            ),
            if (_navigating && next != null)
              Positioned(
                left: 12,
                right: 80,
                top: 12,
                child: _panel(Text(
                  '${formatDistance(math.max(0, next.offset - _progress.along))} · ${next.text}',
                  style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 15),
                )),
              ),
            Positioned(top: 12, right: 12, child: _compass()),
            if (_navigating && !_follow)
              Positioned(
                left: 12,
                bottom: 12,
                child: FilledButton.icon(
                  onPressed: () {
                    setState(() => _follow = true);
                    _recenter();
                  },
                  icon: const Icon(Icons.my_location),
                  label: const Text('Recentrer'),
                ),
              ),
          ]),
        ),
        _bottom(),
      ]),
    );
  }

  Widget _panel(Widget child) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.colors.card,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)]),
        child: child,
      );

  /// Boussole : l'aiguille rouge indique le nord. Un toucher change l'orientation de la carte.
  Widget _compass() => Tooltip(
        message: _headingUp ? 'Carte orientée selon votre direction' : 'Carte orientée au nord',
        child: Material(
          color: context.colors.card,
          shape: const CircleBorder(),
          elevation: 4,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              setState(() {
                _headingUp = !_headingUp;
                _follow = true;
              });
              _navigating ? _recenter() : _map.rotate(0);
            },
            child: SizedBox(
              width: 58,
              height: 58,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Transform.rotate(
                  angle: -_heading * math.pi / 180,
                  child: const Icon(Icons.navigation, color: AppColors.error, size: 24),
                ),
                Text('${_heading.round() % 360}°',
                    style: TextStyle(color: context.colors.ink, fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );

  Widget _bottom() {
    final c = context.colors;
    final route = _route;
    final left = route == null
        ? Geo.km(_me, widget.target) * 1000
        : math.max(0.0, route.meters - _progress.along);
    final time = route == null || route.meters == 0 ? null : route.seconds * left / route.meters;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            _arrived
                ? 'Vous êtes arrivé !'
                : _loading && route == null
                    ? 'Calcul de l\'itinéraire…'
                    : time == null
                        ? '${formatDistance(left)} à vol d\'oiseau'
                        : '${formatDuration(time)} · ${formatDistance(left)} en voiture',
            style: TextStyle(color: c.ink, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          if (!_gps && !_loading)
            const InfoBox('Position GPS indisponible : tracé depuis Tunis. Activez la localisation pour démarrer.',
                warn: true, icon: Icons.location_off_outlined),
          if (route == null && !_loading)
            TextButton.icon(
              onPressed: () async {
                await _loadRoute();
                if (mounted) _fit();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Itinéraire indisponible (hors ligne ?) · Réessayer'),
            ),
          const SizedBox(height: 10),
          _navigating
              ? OutlinedButton.icon(onPressed: _stop, icon: const Icon(Icons.close), label: const Text('Arrêter'))
              : FilledButton.icon(
                  onPressed: _gps && route != null ? _start : null,
                  icon: const Icon(Icons.navigation_outlined),
                  label: const Text('Démarrer')),
        ]),
      ),
    );
  }
}
