import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:moodtrip/core/db.dart';
import 'package:moodtrip/core/session/session_controller.dart';
import 'package:moodtrip/features/users/data/gemini_day_analyzer.dart';
import 'package:moodtrip/features/users/logic/day_analyzer.dart';
import 'package:moodtrip/features/users/models/mood.dart';
import 'package:moodtrip/features/users/models/user_models.dart';
import 'package:moodtrip/main.dart';

import 'test_database.dart';

class _FakeAnalyzer implements DayAnalyzer {
  _FakeAnalyzer(this.answer);
  final Future<DayAnalysis> Function(String) answer;
  @override
  Future<DayAnalysis> analyze(String text) => answer(text);
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  Future<Set<Mood>> moods(String text) async =>
      (await const KeywordDayAnalyzer().analyze(text)).moods;

  test('mots-clés : reconnaît, respecte les refus et les faux amis', () async {
    expect(await moods('Journée stressante, je veux du calme'), {
      Mood.zen,
      Mood.detente,
    });
    expect(await moods('Pas envie de faire la fête'), isEmpty);
    expect(await moods('Pas envie de fête, plutôt un musée !'), {Mood.culture});
    expect(await moods('Ma mère a seulement appelé'), isEmpty);
    expect(await moods('Une soirée avec mes amis à la mer'), {
      Mood.plage,
      Mood.nocturne,
      Mood.amis,
    });
    expect(await moods('bla'), isEmpty);
  });

  test('une détresse oriente vers de l\'aide, sans mood', () async {
    final result = await const KeywordDayAnalyzer().analyze(
      "J'ai envie de mourir après cette fête",
    );
    expect(result.needsSupport, isTrue);
    expect(result.moods, isEmpty);
  });

  test("réponse de l'IA : moods inconnus ignorés, trois au plus", () {
    final result = parseDayAnalysis(
      '{"moods":["zen","volcan","nature","plage","art"],"message":" Ok. "}',
    );
    expect(result.moods, {Mood.zen, Mood.nature, Mood.plage});
    expect(result.message, 'Ok.');
    expect(result.fromAi, isTrue);
    for (final bad in [null, '', 'x', '{}', '{"moods":[],"message":""}']) {
      expect(() => parseDayAnalysis(bad), throwsFormatException);
    }
  });

  test('IA en erreur ou trop lente : les mots-clés répondent', () async {
    for (final answer in <Future<DayAnalysis> Function(String)>[
      (_) => throw Exception('quota'),
      (_) => Completer<DayAnalysis>().future,
    ]) {
      final result = await FallbackDayAnalyzer(
        _FakeAnalyzer(answer),
        timeout: const Duration(milliseconds: 20),
      ).analyze('Envie de plage');
      expect(result.moods, {Mood.plage});
      expect(result.fromAi, isFalse);
    }
  });

  Future<SessionController> openDayScreen(
    WidgetTester tester,
    DayAnalysis answer,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await useTestDatabase();
      await Db.i.init();
    });
    final session = sqliteSession();
    await tester.pumpWidget(
      MoodTripApp(
        session: session,
        dayAnalyzer: _FakeAnalyzer((_) async => answer),
      ),
    );
    await session.register(
      name: 'Camille',
      email: 'c@example.fr',
      password: 'Voyageur2026',
      preference: const UserPreference(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Décris ta journée'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Grosse journée');
    await tester.pump();
    await tester.tap(find.text('Trouver mes moods'));
    await tester.pumpAndSettle();
    return session;
  }

  testWidgets('les moods proposés se corrigent puis se valident', (
    tester,
  ) async {
    final session = await openDayScreen(
      tester,
      const DayAnalysis(
        moods: {Mood.zen, Mood.nature},
        message: 'Du calme vous fera du bien.',
      ),
    );
    expect(find.text('Du calme vous fera du bien.'), findsOneWidget);
    expect(session.currentMoods, isEmpty);
    await tester.tap(find.byTooltip('Retirer Nature'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bien-être'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Valider mes 2 moods'));
    await tester.pumpAndSettle();
    expect(session.currentMoods, {Mood.zen, Mood.bienEtre});
    expect(session.moods.single.source, MoodSource.ai);
    expect(find.text('Zen + Bien-être'), findsOneWidget);
  });

  testWidgets('en cas de détresse, aucun mood n\'est proposé', (tester) async {
    await openDayScreen(
      tester,
      const DayAnalysis(moods: {}, message: 'Merci.', needsSupport: true),
    );
    expect(find.textContaining('appelez les secours'), findsOneWidget);
    expect(find.textContaining('mood'), findsNothing);
  });
}
