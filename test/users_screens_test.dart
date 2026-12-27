import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:moodtrip/core/db.dart';
import 'package:moodtrip/core/session/session_controller.dart';
import 'package:moodtrip/core/theme/app_theme.dart';
import 'package:moodtrip/features/users/logic/mood_suggestions.dart';
import 'package:moodtrip/features/users/models/mood.dart';
import 'package:moodtrip/features/users/models/user_models.dart';
import 'package:moodtrip/features/users/widgets/tilt_picker.dart';
import 'package:moodtrip/main.dart';
import 'package:moodtrip/screens/surprise_screen.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'test_database.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<SessionController> openApp(WidgetTester tester) async {
    await tester.runAsync(() async {
      await useTestDatabase();
      await Db.i.init();
    });
    final session = sqliteSession();
    await tester.pumpWidget(MoodTripApp(session: session));
    await session.start();
    await tester.pumpAndSettle();
    return session;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    // ListView ne construit pas les éléments trop loin sous l'écran.
    for (var i = 0; i < 5 && find.text(text).evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 5 && find.text(text).evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, 300));
      await tester.pumpAndSettle();
    }
    final finder = find.text(text).last;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('inscription, choix, modification du mood et suppression', (
    tester,
  ) async {
    usePhoneSize(tester);
    final session = await openApp(tester);

    await tapText(tester, "C'est parti");
    await tapText(tester, 'Culture');
    await tapText(tester, 'Créer mon compte');
    await tapText(tester, 'Créer mon compte');
    expect(find.text('Indiquez votre prénom.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Camille');
    await tester.enterText(find.byType(TextFormField).at(1), 'c@example.fr');
    await tester.enterText(find.byType(TextFormField).at(2), 'Voyageur2026');
    await tapText(tester, 'Créer mon compte');
    expect(find.text('Bonjour Camille ☀'), findsOneWidget);
    expect(session.preference.moods, {Mood.culture});

    expect(find.text('Quel est votre mood ?'), findsOneWidget);
    await tapText(tester, 'Choisir');
    expect(find.text('Romantique'), findsNothing);
    await tapText(tester, 'Fête');
    expect(find.text('Musique'), findsOneWidget);
    await tapText(tester, 'Aventure');
    expect(find.text('Randonnée'), findsOneWidget);
    await tapText(tester, 'Valider mes 2 moods');
    expect(session.currentMoods, [Mood.fete, Mood.aventure]);
    expect(find.text('Fête + Aventure'), findsOneWidget);

    await tapText(tester, 'Profil');
    await tapText(tester, 'Historique des moods');
    await tapText(tester, 'Fête + Aventure (actuel)');
    await tester.tap(find.byTooltip('Retirer Fête'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Enregistrer');
    expect(session.currentMoods, {Mood.aventure});
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();

    await tapText(tester, 'Supprimer mon compte');
    await tester.enterText(find.byType(TextFormField).last, 'Voyageur2026');
    await tapText(tester, 'Supprimer');
    expect(find.text("C'est parti"), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('le thème choisi recolore tous les onglets', (tester) async {
    usePhoneSize(tester);
    final session = await openApp(tester);
    await session.register(
      name: 'Camille',
      email: 'c@example.fr',
      password: 'Voyageur2026',
      preference: const UserPreference(),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Profil');
    await tester.tap(find.byTooltip('Thème'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Nature');
    expect(session.preference.theme, ThemeChoice.fixed(Mood.nature));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapText(tester, 'Mon carnet');
    expect(find.byType(CarnetScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final nature = AppPalette.blend({Mood.nature});
    for (final (tab, title) in [
      ('Accueil', 'Bonjour Camille ☀'),
      ('Explorer', "L'évasion, juste ici"),
      ('Activités', 'À vivre en Tunisie'),
      ('Itinéraires', 'Vos chemins de traverse'),
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text(title)).style!.color, nature.ink);
      expect(tester.takeException(), isNull);
    }
  });

  Widget picker(Stream<GyroscopeEvent> stream, ValueChanged<Mood> onPick) =>
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TiltPicker(
              options: suggestMoods({}),
              events: () => stream,
              onPick: onPick,
              onUseTouch: () {},
            ),
          ),
        ),
      );

  testWidgets('incliner vers la droite choisit Aventure', (tester) async {
    final events = StreamController<GyroscopeEvent>();
    addTearDown(events.close);
    final picked = <Mood>[];
    await tester.pumpWidget(picker(events.stream, picked.add));
    final start = DateTime(2026);
    for (var i = 0; i < 30; i++) {
      events.add(
        GyroscopeEvent(0, 1, 0, start.add(Duration(milliseconds: 20 * i))),
      );
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(picked, [Mood.aventure]);
    expect(find.text('Choisir au toucher'), findsNothing);
  });

  testWidgets('sans gyroscope, propose le choix tactile', (tester) async {
    final events = StreamController<GyroscopeEvent>();
    addTearDown(events.close);
    await tester.pumpWidget(picker(events.stream, (_) {}));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Choisir au toucher'), findsOneWidget);
  });
}
