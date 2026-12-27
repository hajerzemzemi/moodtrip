import 'dart:math';

/// Direction d'inclinaison, dans l'ordre des quatre moods proposés.
enum TiltDirection { up, right, left, down }

/// Transforme les vitesses de rotation du gyroscope en direction.
///
/// Un gyroscope mesure une vitesse (rad/s), pas un angle : on additionne donc
/// vitesse × temps pour connaître l'inclinaison depuis la position de départ.
class TiltDetector {
  /// Inclinaison nécessaire pour choisir : 0,35 rad, environ 20°.
  static const threshold = 0.35;

  /// En dessous, le mouvement est considéré comme du bruit du capteur.
  static const noise = 0.04;

  /// Immobile aussi longtemps près du centre, on corrige la dérive.
  static const recenterAfter = 1.5;

  double _x = 0;
  double _y = 0;
  double _still = 0;
  bool _armed = true;

  /// Inclinaison vers la droite (positive) ou la gauche, en radians.
  double get right => _y;

  /// Inclinaison vers le haut (positive) ou le bas, en radians.
  double get up => -_x;

  /// Faux après un choix, tant que le téléphone n'est pas revenu au centre.
  bool get armed => _armed;

  /// [rateX] et [rateY] en rad/s, [seconds] depuis la mesure précédente.
  /// Renvoie une direction une seule fois par geste.
  TiltDirection? add(double rateX, double rateY, double seconds) {
    // Ignore les mesures incohérentes, par exemple après une mise en pause.
    if (seconds <= 0 || seconds > 0.5) return null;

    final nearCenter = _tilt < threshold / 2;
    if (rateX.abs() < noise && rateY.abs() < noise) {
      _still += seconds;
      if (_still >= recenterAfter && nearCenter) _x = _y = 0;
      return null;
    }
    _still = 0;
    _x += rateX * seconds;
    _y += rateY * seconds;

    if (_tilt < threshold / 2) _armed = true;
    if (!_armed || _tilt < threshold) return null;
    _armed = false;
    if (right.abs() > up.abs()) {
      return right > 0 ? TiltDirection.right : TiltDirection.left;
    }
    return up > 0 ? TiltDirection.up : TiltDirection.down;
  }

  double get _tilt => sqrt(_x * _x + _y * _y);

  /// Prend la position actuelle du téléphone comme nouveau centre.
  void reset() {
    _x = _y = _still = 0;
    _armed = true;
  }
}
