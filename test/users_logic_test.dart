import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodtrip/core/services.dart' show Session, moods;
import 'package:moodtrip/core/session/session_controller.dart';
import 'package:moodtrip/core/theme/app_theme.dart';
import 'package:moodtrip/features/users/data/contracts.dart';
import 'package:moodtrip/features/users/data/in_memory.dart';
import 'package:moodtrip/features/users/logic/mood_suggestions.dart';
import 'package:moodtrip/features/users/logic/tilt_detector.dart';
import 'package:moodtrip/features/users/logic/validators.dart';
import 'package:moodtrip/features/users/models/mood.dart';
import 'package:moodtrip/features/users/models/user_models.dart';

/// Tourne à [x], [y] rad/s pendant [ms] millisecondes, par pas de 20 ms.
/// Renvoie les directions détectées.
List<TiltDirection> rotate(TiltDetector d, double x, double y, int ms) => [
  for (var t = 0; t < ms; t += 20) ?d.add(x, y, 0.02),
];

void main() {
  group('TiltDetector', () {
    test('reconnaît les quatre directions, une fois par geste', () {
      for (final (x, y, direction) in [
        (-1.0, 0.0, TiltDirection.up),
        (0.0, 1.0, TiltDirection.right),
        (0.0, -1.0, TiltDirection.left),
        (1.0, 0.0, TiltDirection.down),
      ]) {
        expect(rotate(TiltDetector(), x, y, 900), [direction]);
      }
    });

    test('ignore un petit mouvement et le bruit', () {
      final d = TiltDetector();
      expect(rotate(d, 0, 1, 160), isEmpty);
      expect(rotate(d, 0.03, 0.03, 60000), isEmpty);
      expect(d.right, 0);
    });

    test('demande de revenir au centre entre deux choix', () {
      final d = TiltDetector();
      expect(rotate(d, 0, 1, 600), [TiltDirection.right]);
      expect(d.armed, isFalse);
      expect(rotate(d, 0, -1, 600), isEmpty);
      expect(d.armed, isTrue);
      expect(rotate(d, -1, 0, 600), [TiltDirection.up]);
    });

    test('ignore une longue coupure entre deux mesures', () {
      expect(TiltDetector().add(0, 1, 30), isNull);
    });
  });

  group('suggestMoods', () {
    test('propose quatre moods, puis des moods proches', () {
      expect(suggestMoods({}), [
        Mood.detente,
        Mood.aventure,
        Mood.culture,
        Mood.fete,
      ]);
      expect(suggestMoods({Mood.fete}), contains(Mood.aventure));
      expect(suggestMoods({Mood.romantique}), contains(Mood.nature));
      expect(suggestMoods({Mood.fete, Mood.romantique}), contains(Mood.nature));
    });

    test('relie les 24 moods à quatre autres', () {
      expect(Mood.values, hasLength(24));
      for (final mood in Mood.values) {
        expect(relatedMoods[mood]!.toSet(), hasLength(4));
        expect(relatedMoods[mood], isNot(contains(mood)));
      }
    });

    test('donne accès à tous les moods, sans reproposer un choix', () {
      final seen = {
        for (var page = 0; page < 6; page++)
          ...suggestMoods({Mood.zen}, page: page),
      };
      expect(seen, Mood.values.toSet().difference({Mood.zen}));
      expect(suggestMoods(Mood.values.toSet()), isEmpty);
      expect(suggestMoods(Mood.values.skip(1).toSet()), [Mood.detente]);
    });
  });

  test('chaque mélange de deux moods reste lisible', () {
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    final mixes = [
      <Mood>{},
      for (final a in Mood.values)
        for (final b in Mood.values) {a, b},
      Mood.values.toSet(),
    ];
    for (final mix in mixes) {
      final p = AppPalette.blend(mix);
      for (final text in [p.ink, p.inkMuted, p.accent]) {
        for (final surface in [
          p.light,
          p.base,
          p.deep,
          p.edge,
          p.card,
          p.cardMuted,
        ]) {
          expect(contrast(text, surface), greaterThan(4.5), reason: '$mix');
        }
      }
    }
  });

  test('un mélange garde la couleur de chaque mood', () {
    final mix = AppPalette.blend([Mood.romantique, Mood.nature]);
    expect(mix.light, AppPalette.blend([Mood.romantique]).light);
    expect(mix.edge, AppPalette.blend([Mood.nature]).edge);
  });

  test('chaque mood correspond à un des 4 moods des autres modules', () {
    expect({for (final m in Mood.values) m.main.name}, moods.keys.toSet());
    for (final name in moods.keys) {
      expect(Mood.fromName(name)!.main.name, name);
    }
  });

  test('Validators', () {
    expect(Validators.email('a@b.fr'), isNull);
    expect(Validators.email('a@b'), isNotNull);
    expect(Validators.newPassword('Voyageur2026'), isNull);
    expect(Validators.newPassword('voyageur2026'), isNotNull);
    expect(Validators.newPassword('Court1'), isNotNull);
    expect(Validators.name('  '), isNotNull);
  });

  group('SessionController', () {
    late SessionController session;
    var clock = DateTime(2026, 1, 1);
    const password = 'Voyageur2026';

    setUp(() async {
      session = SessionController(
        auth: InMemoryAuthService(),
        repository: InMemoryUserRepository(),
        now: () => clock = clock.add(const Duration(minutes: 1)),
      );
      await session.start();
    });

    Future<void> register() => session.register(
      name: 'Camille',
      email: 'camille@example.fr',
      password: password,
      preference: const UserPreference(
        moods: {Mood.culture},
        budget: Budget.upTo50,
      ),
    );

    test('conserve profil, préférences et moods après reconnexion', () async {
      await register();
      await session.addMoods({Mood.fete}, MoodSource.touch);
      await session.addMoods({Mood.detente}, MoodSource.tilt);
      await session.updateProfile(
        name: 'Camille M.',
        preference: session.preference.copyWith(
          moods: {Mood.culture, Mood.aventure},
        ),
      );
      await session.signOut();
      expect(session.status, SessionStatus.signedOut);
      expect(session.moods, isEmpty);

      await session.signIn('camille@example.fr', password);
      expect(session.user!.name, 'Camille M.');
      expect(session.preference.moods, {Mood.culture, Mood.aventure});
      expect(session.preference.budget, Budget.upTo50);
      expect(session.currentMoods, {Mood.detente});
      expect(session.moods.first.source, MoodSource.tilt);
    });

    test('le thème suit le mood ou le choix, et il est conservé', () async {
      await register();
      expect(session.themeMoods, isEmpty);
      await session.addMoods({Mood.nature}, MoodSource.touch);
      expect(session.themeMoods, {Mood.nature});
      await session.setTheme(ThemeChoice.fixed(Mood.fete));
      expect(session.themeMoods, {Mood.fete});
      await session.signOut();
      expect(session.themeMoods, isEmpty);
      await session.signIn('camille@example.fr', password);
      expect(session.themeMoods, {Mood.fete});
      await session.setTheme(ThemeChoice.gold);
      expect(session.themeMoods, isEmpty);
    });

    test('accepte plusieurs moods, puis aucun', () async {
      await register();
      await session.addMoods({Mood.fete, Mood.aventure}, MoodSource.touch);
      expect(session.currentMoods, [Mood.fete, Mood.aventure]);
      expect(session.themeMoods, {Mood.fete, Mood.aventure});
      await session.addMoods({}, MoodSource.touch);
      expect(session.currentMoods, isEmpty);
      expect(session.themeMoods, isEmpty);
      expect(session.moods, hasLength(2));
    });

    test('modifie et supprime un mood', () async {
      await register();
      await session.addMoods({Mood.fete}, MoodSource.touch);
      await session.updateMood(
        session.moods.single.copyWith(moods: {Mood.culture}, note: 'Musée'),
      );
      expect(session.moods.single.note, 'Musée');
      expect(session.currentMoods, {Mood.culture});
      await session.deleteMood(session.moods.single.id);
      expect(session.moods, isEmpty);
    });

    test('refuse un mauvais mot de passe et un doublon', () async {
      await register();
      await expectLater(register(), throwsA(isA<AppException>()));
      await expectLater(
        session.deleteAccount('faux'),
        throwsA(isA<AppException>()),
      );
      expect(session.user, isNotNull);
      await session.signOut();
      await expectLater(
        session.signIn('camille@example.fr', 'faux'),
        throwsA(isA<AppException>()),
      );
    });

    test('supprime le compte', () async {
      await register();
      await session.deleteAccount(password);
      expect(session.status, SessionStatus.signedOut);
      await expectLater(
        session.signIn('camille@example.fr', password),
        throwsA(isA<AppException>()),
      );
    });

    test('renseigne la session lue par les modules 2 à 5', () async {
      await register();
      expect(Session.userId, int.parse(session.user!.id));
      expect(Session.userName, 'Camille');
      expect(Session.mood, 'culture');
      await session.addMoods({Mood.randonnee, Mood.zen}, MoodSource.touch);
      expect(Session.mood, 'aventure');
      await session.signOut();
      expect(Session.userId, isNull);
    });

    test("change d'e-mail après vérification du mot de passe", () async {
      await register();
      await expectLater(
        session.changeEmail('neuf@example.fr', 'faux'),
        throwsA(isA<AppException>()),
      );
      await session.changeEmail('Neuf@example.fr', password);
      expect(session.user!.email, 'neuf@example.fr');
      await session.signOut();
      await session.signIn('neuf@example.fr', password);
      expect(session.user!.name, 'Camille');
    });
  });
}
