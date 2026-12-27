import 'package:flutter/material.dart';

/// Les 24 catégories partagées par tous les modules.
/// `name` sert d'identifiant en base : ne pas renommer les valeurs.
/// `hue` est la teinte du mood, de 0 à 360.
enum Mood {
  detente('Détente', 'Ralentir, respirer', Icons.spa_outlined, 175),
  aventure('Aventure', 'Sortir des sentiers', Icons.terrain_outlined, 28),
  culture(
    'Culture',
    'Nourrir sa curiosité',
    Icons.account_balance_outlined,
    240,
  ),
  fete('Fête', "Partager l'énergie", Icons.celebration_outlined, 285),
  romantique('Romantique', 'Savourer à deux', Icons.favorite_border, 338),
  nature('Nature', "Prendre un bol d'air", Icons.forest_outlined, 110),
  gourmand('Gourmand', 'Goûter les saveurs', Icons.restaurant_outlined, 8),
  famille(
    'Famille',
    'Créer des souvenirs',
    Icons.family_restroom_outlined,
    205,
  ),
  zen('Zen', 'Faire le vide', Icons.self_improvement, 160),
  bienEtre('Bien-être', 'Prendre soin de soi', Icons.hot_tub_outlined, 188),
  plage('Plage', 'Sentir le sable chaud', Icons.beach_access_outlined, 48),
  sport('Sport', 'Se dépasser', Icons.directions_run, 18),
  randonnee('Randonnée', 'Suivre les sommets', Icons.hiking, 90),
  roadtrip('Road trip', 'Prendre la route', Icons.directions_car_outlined, 35),
  insolite(
    'Insolite',
    "Sortir de l'ordinaire",
    Icons.auto_awesome_outlined,
    262,
  ),
  histoire('Histoire', 'Remonter le temps', Icons.castle_outlined, 42),
  art('Art', "S'émerveiller", Icons.palette_outlined, 310),
  musique('Musique', 'Vibrer en rythme', Icons.headphones_outlined, 272),
  shopping(
    'Shopping',
    'Dénicher des trésors',
    Icons.shopping_bag_outlined,
    325,
  ),
  nocturne('Nocturne', 'Vivre la nuit', Icons.nightlight_outlined, 225),
  amis('Entre amis', 'Rire ensemble', Icons.groups_outlined, 55),
  photo('Photo', "Saisir l'instant", Icons.photo_camera_outlined, 215),
  solo('Solo', 'Voyager à son rythme', Icons.person_outline, 150),
  ecolo('Écolo', 'Voyager léger', Icons.eco_outlined, 130);

  const Mood(this.label, this.tagline, this.icon, this.hue);
  final String label;
  final String tagline;
  final IconData icon;
  final double hue;

  static Mood? fromName(Object? name) => values.asNameMap()[name];

  /// Mood principal correspondant : les modules 2 à 5 n'en connaissent que 4.
  Mood get main => switch (this) {
    detente ||
    zen ||
    bienEtre ||
    plage ||
    nature ||
    romantique ||
    famille ||
    solo ||
    ecolo => detente,
    aventure || sport || randonnee || roadtrip || insolite => aventure,
    culture || histoire || art || photo || gourmand => culture,
    fete || musique || nocturne || amis || shopping => fete,
  };
}

/// « Fête + Aventure », ou « Aucun mood ».
String moodsLabel(Iterable<Mood> moods) =>
    moods.isEmpty ? 'Aucun mood' : moods.map((m) => m.label).join(' + ');

/// Couleurs de l'application choisies par l'utilisateur.
/// `id` est la valeur enregistrée en base.
@immutable
class ThemeChoice {
  const ThemeChoice._(this.id);
  ThemeChoice.fixed(Mood mood) : this._(mood.name);

  static const auto = ThemeChoice._('auto');
  static const gold = ThemeChoice._('gold');

  static ThemeChoice fromId(Object? id) => switch (id) {
    'gold' => gold,
    _ => switch (Mood.fromName(id)) {
      final mood? => ThemeChoice.fixed(mood),
      null => auto,
    },
  };

  final String id;

  String get label => switch (this) {
    auto => 'Selon mes moods',
    gold => 'Beige doré',
    _ => Mood.fromName(id)!.label,
  };

  /// Moods dont on mélange les couleurs ; vide pour le beige doré.
  Set<Mood> resolve(Set<Mood> currentMoods) =>
      this == auto ? currentMoods : {?Mood.fromName(id)};

  @override
  bool operator ==(Object other) => other is ThemeChoice && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

enum Budget {
  upTo50('≤ 50 TND', 50),
  upTo100('≤ 100 TND', 100),
  upTo160('≤ 160 TND', 160);

  const Budget(this.label, this.maxTnd);
  final String label;

  /// Par jour, comme le budget des destinations.
  final int maxTnd;

  static Budget fromName(Object? name) => values.asNameMap()[name] ?? upTo100;
}
