import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodtrip/core/db.dart';
import 'package:moodtrip/core/session/session_controller.dart';
import 'package:moodtrip/features/users/data/sqlite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Dossier temporaire pour la base ; renvoie le chemin de `moodtrip.db`.
Future<String> useTestDatabase() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  SharedPreferences.setMockInitialValues({});
  final folder = await Directory.systemTemp.createTemp('moodtrip_test');
  await databaseFactory.setDatabasesPath(folder.path);
  addTearDown(() => folder.delete(recursive: true));
  addTearDown(() => Db.i.db.close());
  return '${folder.path}/moodtrip.db';
}

SessionController sqliteSession() => SessionController(
  auth: SqliteAuthService(),
  repository: SqliteUserRepository(),
);
