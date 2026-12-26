import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db.dart';

/// Les 4 moods de l'application.
const moods = <String, ({String label, IconData icon, Color color, String hint})>{
  'detente': (label: 'Détente', icon: Icons.eco_outlined, color: Color(0xFF4B2A85), hint: 'Ralentir, respirer'),
  'aventure': (label: 'Aventure', icon: Icons.landscape_outlined, color: Color(0xFF7C3AED), hint: 'Sortir des sentiers'),
  'culture': (label: 'Culture', icon: Icons.account_balance_outlined, color: Color(0xFF9D6BD9), hint: 'Nourrir sa curiosité'),
  'fete': (label: 'Fête', icon: Icons.music_note_outlined, color: Color(0xFFC0569A), hint: 'Partager l\'énergie'),
};

/// Session utilisateur (SharedPreferences) + mood courant.
class Session {
  static int? userId;
  static String userName = '';
  static String mood = 'detente';
  static late SharedPreferences _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    mood = _prefs.getString('mood') ?? 'detente';
    final id = _prefs.getInt('userId');
    if (id != null) {
      final r = await Db.i.all('users', where: 'id = ?', args: [id]);
      if (r.isNotEmpty) {
        userId = id;
        userName = r.first['name'] as String;
      }
    }
  }

  static String hash(String pwd) => sha256.convert(utf8.encode(pwd)).toString();

  static Future<String?> register(String name, String email, String pwd) async {
    final ex = await Db.i.all('users', where: 'email = ?', args: [email.toLowerCase()]);
    if (ex.isNotEmpty) return 'Cet e-mail est déjà utilisé';
    final id = await Db.i.insert('users', {
      'name': name,
      'email': email.toLowerCase(),
      'password_hash': hash(pwd),
      'created': DateTime.now().toIso8601String(),
    });
    await _login(id, name);
    return null;
  }

  static Future<String?> login(String email, String pwd) async {
    final r = await Db.i.all('users',
        where: 'email = ? AND password_hash = ?', args: [email.toLowerCase(), hash(pwd)]);
    if (r.isEmpty) return 'E-mail ou mot de passe incorrect';
    await _login(r.first['id'] as int, r.first['name'] as String);
    return null;
  }

  static Future<void> _login(int id, String name) async {
    userId = id;
    userName = name;
    await _prefs.setInt('userId', id);
  }

  static Future<void> logout() async {
    userId = null;
    await _prefs.remove('userId');
  }

  static Future<void> setMood(String m) async {
    mood = m;
    await _prefs.setString('mood', m);
  }
}

/// Position GPS avec repli sur Tunis si indisponible.
class Geo {
  static const tunis = LatLng(36.8065, 10.1815);
  static Position? last;

  /// Retourne (position, estRéelle).
  static Future<(LatLng, bool)> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return (tunis, false);
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return (tunis, false);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 8)),
      );
      last = pos;
      return (LatLng(pos.latitude, pos.longitude), true);
    } catch (_) {
      return (tunis, false);
    }
  }

  static double km(LatLng a, LatLng b) =>
      Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude) / 1000;

  static double bearing(LatLng a, LatLng b) {
    final d = Geolocator.bearingBetween(a.latitude, a.longitude, b.latitude, b.longitude);
    return (d + 360) % 360;
  }
}

/// Appel HTTP : météo Open-Meteo (API REST gratuite sans clé).
class Weather {
  final double temp;
  final int cloud; // % de couverture nuageuse
  final bool isDay;
  final int code;
  Weather(this.temp, this.cloud, this.isDay, this.code);

  String get label {
    if (code == 0) return 'Ciel dégagé';
    if (code <= 3) return 'Peu nuageux';
    if (code <= 48) return 'Brouillard';
    if (code <= 67) return 'Pluie';
    if (code <= 77) return 'Neige';
    if (code <= 82) return 'Averses';
    return 'Orage';
  }

  /// Estimation de la luminosité (lux) quand le capteur est absent.
  double get estimatedLux => isDay ? 20000.0 * (1 - cloud / 130) : 50;

  static Future<Weather?> fetch(double lat, double lon) async {
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '$lat',
        'longitude': '$lon',
        'current': 'temperature_2m,cloud_cover,is_day,weather_code',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final c = (json.decode(res.body) as Map<String, dynamic>)['current'] as Map<String, dynamic>;
      return Weather((c['temperature_2m'] as num).toDouble(), (c['cloud_cover'] as num).toInt(),
          c['is_day'] == 1, (c['weather_code'] as num).toInt());
    } catch (_) {
      return null;
    }
  }
}

/// Capteur de luminosité (EventChannel natif Android).
class LightSensor {
  static const _ch = EventChannel('moodtrip/light');
  static Stream<double> stream() => _ch.receiveBroadcastStream().map((e) => (e as num).toDouble());
}

// ---- Utilitaires UI ----
void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<bool> confirm(BuildContext c, String msg) async =>
    await showDialog<bool>(
      context: c,
      builder: (_) => AlertDialog(
        title: const Text('Confirmation'),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmer')),
        ],
      ),
    ) ??
    false;

String? notEmpty(String? v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire' : null;
String? number(String? v) =>
    (v == null || double.tryParse(v.replaceAll(',', '.')) == null) ? 'Nombre invalide' : null;
double toD(String v) => double.parse(v.replaceAll(',', '.'));
