import 'package:flutter/foundation.dart';

import '../models/mood.dart';

/// Ce que l'on retient d'une journée racontée par l'utilisateur.
class DayAnalysis {
  const DayAnalysis({
    required this.moods,
    required this.message,
    this.needsSupport = false,
    this.fromAi = true,
  });

  /// De 0 à 3 moods, du plus évident au moins évident.
  final Set<Mood> moods;
  final String message;

  /// Le texte évoque une détresse : on oriente vers de l'aide.
  final bool needsSupport;

  /// Faux si l'IA était indisponible et que les mots-clés ont servi.
  final bool fromAi;
}

const maxDayLength = 600;
const maxAnalyzedMoods = 3;

abstract interface class DayAnalyzer {
  Future<DayAnalysis> analyze(String text);
}

/// Essaie l'IA, puis les mots-clés si elle est absente, lente ou en erreur.
class FallbackDayAnalyzer implements DayAnalyzer {
  const FallbackDayAnalyzer(
    this.primary, {
    this.fallback = const KeywordDayAnalyzer(),
    this.timeout = const Duration(seconds: 15),
  });
  final DayAnalyzer primary;
  final DayAnalyzer fallback;
  final Duration timeout;

  @override
  Future<DayAnalysis> analyze(String text) async {
    try {
      return await primary.analyze(text).timeout(timeout);
    } catch (e) {
      debugPrint('IA indisponible, analyse par mots-clés : $e');
      return fallback.analyze(text);
    }
  }
}

/// Analyse hors ligne : compte les mots associés à chaque mood.
class KeywordDayAnalyzer implements DayAnalyzer {
  const KeywordDayAnalyzer();

  /// Débuts de mots, sans accents.
  static const _stems = <Mood, List<String>>{
    Mood.detente: ['stress', 'fatig', 'epuis', 'repos', 'calme', 'detend'],
    Mood.aventure: ['aventur', 'explor', 'adrenaline', 'ennui', 'ennuy'],
    Mood.culture: ['cultur', 'musee', 'expo', 'exposition', 'theatre', 'livre'],
    Mood.fete: ['fete', 'danse', 'celebr', 'anniversaire', 'reussi'],
    Mood.romantique: ['romanti', 'amour', 'couple'],
    Mood.nature: ['nature', 'foret', 'arbre', 'campagne', 'verdure'],
    Mood.gourmand: ['faim', 'mange', 'resto', 'restaurant', 'gourmand'],
    Mood.famille: ['famille', 'enfant', 'parents', 'maman', 'papa'],
    Mood.zen: ['zen', 'medit', 'calme', 'stress', 'silence', 'anxi'],
    Mood.bienEtre: ['spa', 'massage', 'hammam', 'malade', 'epuis'],
    Mood.plage: ['plage', 'mer', 'soleil', 'baign', 'sable'],
    Mood.sport: [
      'sport',
      'match',
      'courir',
      'foot',
      'football',
      'bouger',
      'muscu',
    ],
    Mood.randonnee: ['randonn', 'montagne', 'marcher', 'sentier'],
    Mood.roadtrip: ['route', 'voiture', 'roadtrip', 'conduire'],
    Mood.insolite: ['insolite', 'surpren', 'original', 'bizarre'],
    Mood.histoire: ['histor', 'ruine', 'monument', 'medina', 'antique'],
    Mood.art: ['art', 'peint', 'dessin', 'galerie', 'creati'],
    Mood.musique: ['musique', 'concert', 'chant', 'chanson'],
    Mood.shopping: ['shopping', 'achet', 'boutique', 'souk'],
    Mood.nocturne: ['nuit', 'soiree', 'nocturne', 'etoile'],
    Mood.amis: ['ami', 'amie', 'pote', 'copain', 'copine'],
    Mood.photo: ['photo', 'paysage', 'panorama'],
    Mood.solo: ['seul', 'solo', 'solitude', 'tranquille'],
    Mood.ecolo: ['ecolo', 'planete', 'velo', 'durable'],
  };

  /// Trop courts pour servir de début de mot (« mer », « seul »...).
  static bool _matches(String word, String stem) => stem.length <= 4
      ? word == stem || word == '${stem}s'
      : word.startsWith(stem);

  static const _negations = {'pas', 'plus', 'sans', 'jamais', 'aucun', 'marre'};
  static const _support = [
    'suicid',
    'me tuer',
    'envie de mourir',
    'veux mourir',
    "d'en finir",
    'finir avec la vie',
    'me faire du mal',
  ];

  @override
  Future<DayAnalysis> analyze(String text) async {
    final plain = _withoutAccents(text.toLowerCase());
    if (_support.any(plain.contains)) {
      return const DayAnalysis(
        moods: {},
        message: 'Merci de vous être confié. Ce que vous vivez compte.',
        needsSupport: true,
        fromAi: false,
      );
    }
    final scores = <Mood, int>{};
    for (final clause in plain.split(RegExp(r'[.,;:!?\n]|\bmais\b'))) {
      final words = clause.split(RegExp('[^a-z]+'));
      for (final (i, word) in words.indexed) {
        // « pas envie de faire la fête » ne doit pas donner Fête.
        final before = words.sublist((i - 5).clamp(0, i), i);
        if (before.any(_negations.contains)) continue;
        for (final MapEntry(key: mood, value: stems) in _stems.entries) {
          if (stems.any((stem) => _matches(word, stem))) {
            scores.update(mood, (n) => n + 1, ifAbsent: () => 1);
          }
        }
      }
    }
    // À score égal, garde l'ordre des moods.
    final ranked = scores.keys.toList()
      ..sort((a, b) {
        final byScore = scores[b]!.compareTo(scores[a]!);
        return byScore != 0 ? byScore : a.index.compareTo(b.index);
      });
    return DayAnalysis(
      moods: ranked.take(maxAnalyzedMoods).toSet(),
      message: ranked.isEmpty
          ? "Je n'ai pas reconnu de mood précis. Choisissez parmi ces idées."
          : "Voici ce que j'ai retenu de votre journée.",
      fromAi: false,
    );
  }

  static String _withoutAccents(String text) {
    const from = 'àâäéèêëîïôöùûüç';
    const to = 'aaaeeeeiioouuuc';
    return text.replaceAllMapped(
      RegExp('[$from]'),
      (m) => to[from.indexOf(m[0]!)],
    );
  }
}
