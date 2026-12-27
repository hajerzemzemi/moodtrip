import '../models/mood.dart';

/// Moods proches de chacun, du plus évident au plus lointain.
const relatedMoods = <Mood, List<Mood>>{
  Mood.detente: [Mood.zen, Mood.bienEtre, Mood.plage, Mood.nature],
  Mood.aventure: [Mood.randonnee, Mood.fete, Mood.roadtrip, Mood.sport],
  Mood.culture: [Mood.histoire, Mood.art, Mood.photo, Mood.insolite],
  Mood.fete: [Mood.aventure, Mood.musique, Mood.nocturne, Mood.amis],
  Mood.romantique: [Mood.nature, Mood.plage, Mood.gourmand, Mood.nocturne],
  Mood.nature: [Mood.romantique, Mood.randonnee, Mood.ecolo, Mood.photo],
  Mood.gourmand: [Mood.romantique, Mood.amis, Mood.culture, Mood.famille],
  Mood.famille: [Mood.plage, Mood.nature, Mood.gourmand, Mood.detente],
  Mood.zen: [Mood.bienEtre, Mood.solo, Mood.nature, Mood.detente],
  Mood.bienEtre: [Mood.zen, Mood.detente, Mood.plage, Mood.romantique],
  Mood.plage: [Mood.detente, Mood.famille, Mood.amis, Mood.sport],
  Mood.sport: [Mood.aventure, Mood.randonnee, Mood.amis, Mood.plage],
  Mood.randonnee: [Mood.nature, Mood.aventure, Mood.photo, Mood.ecolo],
  Mood.roadtrip: [Mood.aventure, Mood.amis, Mood.photo, Mood.solo],
  Mood.insolite: [Mood.art, Mood.nocturne, Mood.photo, Mood.roadtrip],
  Mood.histoire: [Mood.culture, Mood.art, Mood.photo, Mood.famille],
  Mood.art: [Mood.culture, Mood.insolite, Mood.musique, Mood.photo],
  Mood.musique: [Mood.fete, Mood.nocturne, Mood.amis, Mood.art],
  Mood.shopping: [Mood.amis, Mood.gourmand, Mood.art, Mood.insolite],
  Mood.nocturne: [Mood.fete, Mood.musique, Mood.romantique, Mood.insolite],
  Mood.amis: [Mood.fete, Mood.gourmand, Mood.musique, Mood.roadtrip],
  Mood.photo: [Mood.nature, Mood.roadtrip, Mood.art, Mood.culture],
  Mood.solo: [Mood.zen, Mood.roadtrip, Mood.photo, Mood.randonnee],
  Mood.ecolo: [Mood.nature, Mood.randonnee, Mood.zen, Mood.solo],
};

const suggestionCount = 4;

/// Quatre moods à proposer. Les proches du dernier mood choisi viennent
/// d'abord ; chaque [page] suivante montre quatre autres idées.
List<Mood> suggestMoods(Set<Mood> selected, {int page = 0}) {
  final ranked = {
    for (final mood in selected.toList().reversed) ...relatedMoods[mood]!,
    ...Mood.values,
  }.difference(selected).toList();
  final count = suggestionCount.clamp(0, ranked.length);
  return [
    for (var i = 0; i < count; i++)
      ranked[(page * suggestionCount + i) % ranked.length],
  ];
}
