import 'mood.dart';

/// Entité User. Le mot de passe n'est jamais stocké ici.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.createdAt,
  });
  final String id;
  final String name;
  final String email;
  final DateTime createdAt;

  AppUser copyWith({String? name, String? email}) => AppUser(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    createdAt: createdAt,
  );
}

/// Entité UserPreference.
class UserPreference {
  const UserPreference({
    this.moods = const {},
    this.budget = Budget.upTo100,
    this.theme = ThemeChoice.auto,
  });
  final Set<Mood> moods;
  final Budget budget;
  final ThemeChoice theme;

  UserPreference copyWith({
    Set<Mood>? moods,
    Budget? budget,
    ThemeChoice? theme,
  }) => UserPreference(
    moods: moods ?? this.moods,
    budget: budget ?? this.budget,
    theme: theme ?? this.theme,
  );
}

enum MoodSource {
  touch('au toucher'),
  tilt('par inclinaison'),
  ai('avec l’assistant');

  const MoodSource(this.label);
  final String label;
}

/// Entité MoodHistory : les moods choisis à un instant donné.
/// [moods] est vide si l'utilisateur n'a choisi aucun mood.
class MoodHistory {
  const MoodHistory({
    required this.id,
    required this.moods,
    required this.source,
    required this.createdAt,
    this.note = '',
  });
  final String id;
  final Set<Mood> moods;
  final MoodSource source;
  final DateTime createdAt;
  final String note;

  MoodHistory copyWith({Set<Mood>? moods, String? note}) => MoodHistory(
    id: id,
    moods: moods ?? this.moods,
    source: source,
    createdAt: createdAt,
    note: note ?? this.note,
  );
}
