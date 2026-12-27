import 'package:flutter_test/flutter_test.dart';
import 'package:moodtrip/core/db.dart';
import 'package:moodtrip/core/services.dart' show Session;
import 'package:moodtrip/core/session/session_controller.dart';
import 'package:moodtrip/features/users/data/contracts.dart';
import 'package:moodtrip/features/users/models/mood.dart';
import 'package:moodtrip/features/users/models/user_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_database.dart';

const _password = 'Voyageur2026';

Future<void> _register(SessionController session, [String email = 'Camille@example.fr']) =>
    session.register(
      name: 'Camille',
      email: email,
      password: _password,
      preference: const UserPreference(moods: {Mood.plage, Mood.art}, budget: Budget.upTo50),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tout est relu après un redémarrage', () async {
    await useTestDatabase();
    await Db.i.init();
    final session = sqliteSession();
    await session.start();
    expect(session.status, SessionStatus.signedOut);
    await _register(session);
    await session.addMoods({Mood.fete, Mood.aventure}, MoodSource.tilt);
    await session.updateMood(session.moods.single.copyWith(note: 'Concert'));
    await session.addMoods({}, MoodSource.ai);
    await session.setTheme(ThemeChoice.fixed(Mood.nature));

    final restarted = sqliteSession();
    await restarted.start();
    expect(restarted.user!.name, 'Camille');
    expect(restarted.user!.email, 'camille@example.fr');
    expect(restarted.preference.moods, [Mood.plage, Mood.art]);
    expect(restarted.preference.budget, Budget.upTo50);
    expect(restarted.themeMoods, {Mood.nature});
    expect(restarted.currentMoods, isEmpty);
    expect(restarted.moods, hasLength(2));
    expect(restarted.moods.last.moods, [Mood.fete, Mood.aventure]);
    expect(restarted.moods.last.source, MoodSource.tilt);
    expect(restarted.moods.last.note, 'Concert');
  });

  test('doublons, mauvais mot de passe et changement d\'e-mail', () async {
    await useTestDatabase();
    await Db.i.init();
    final session = sqliteSession();
    await _register(session);
    await expectLater(_register(session), throwsA(isA<AppException>()));
    await _register(session, 'autre@example.fr');
    await expectLater(
      session.changeEmail('camille@example.fr', _password),
      throwsA(isA<AppException>()),
    );
    await session.changeEmail('neuf@example.fr', _password);
    await session.signOut();
    await expectLater(session.signIn('neuf@example.fr', 'faux'), throwsA(isA<AppException>()));
    await session.signIn('NEUF@example.fr', _password);
    expect(session.user!.email, 'neuf@example.fr');
  });

  test('supprimer le compte supprime aussi les données des autres modules', () async {
    await useTestDatabase();
    await Db.i.init();
    final session = sqliteSession();
    await _register(session);
    await session.addMoods({Mood.zen}, MoodSource.touch);
    final user = Session.userId;
    await Db.i.insert('bookings', {'excursion_id': 1, 'user_id': user, 'date': '2027-01-01'});
    await Db.i.insert('event_registrations', {'event_id': 1, 'user_id': user, 'created': ''});
    await Db.i.insert('itineraries', {'user_id': user, 'name': 'Nord', 'created': ''});
    await session.deleteAccount(_password);
    for (final table in [
      'users', 'user_preferences', 'user_settings', 'mood_history',
      'bookings', 'event_registrations', 'itineraries',
    ]) {
      expect(await Db.i.all(table), isEmpty, reason: table);
    }
    expect(await Db.i.all('destinations'), hasLength(10));
  });

  test('une base de la version 1 garde ses comptes et ses moods', () async {
    final path = await useTestDatabase();
    // Crée la base actuelle, puis la ramène à la structure de la version 1.
    await Db.i.init();
    final v1 = Db.i.db;
    await v1.execute('DROP TABLE user_settings');
    await v1.execute('ALTER TABLE mood_history DROP COLUMN source');
    await v1.execute('ALTER TABLE mood_history DROP COLUMN note');
    final id = await v1.insert('users', {
      'name': 'Ancien',
      'email': 'ancien@example.fr',
      // SHA-256 de « secret », comme dans la version 1.
      'password_hash': '2bb80d537b1da3e38bd30361aa855686bde0eacd7162fef6a25fe97bf527a25b',
      'created': '2026-12-01T10:00:00.000',
    });
    await v1.insert('user_preferences', {'user_id': id, 'mood': 'fete'});
    await v1.insert('mood_history', {'user_id': id, 'mood': 'culture', 'created': '2026-12-02T10:00:00.000'});
    await v1.setVersion(1);
    await v1.close();

    await Db.i.init();
    expect(await Db.i.db.getVersion(), 2);
    expect(Db.i.db.path.replaceAll(r'\', '/'), path.replaceAll(r'\', '/'));
    final session = sqliteSession();
    await session.signIn('ancien@example.fr', 'secret');
    expect(session.preference.moods, {Mood.fete});
    expect(session.currentMoods, {Mood.culture});
    await session.addMoods({Mood.plage}, MoodSource.touch);
    expect(session.moods, hasLength(2));
  });
}
