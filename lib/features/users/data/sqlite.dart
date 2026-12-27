import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/db.dart';
import '../models/mood.dart';
import '../models/user_models.dart';
import 'contracts.dart';

/// Comptes dans la table `users`, commune aux cinq modules.
/// L'identifiant du compte connecté est gardé dans SharedPreferences.
class SqliteAuthService implements AuthService {
  static const _key = 'userId';
  AuthAccount? _current;

  Database get _db => Db.i.db;

  static String _normalize(String email) => email.trim().toLowerCase();
  static String _hash(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  @override
  Future<AuthAccount?> restore() async {
    final id = (await SharedPreferences.getInstance()).getInt(_key);
    if (id == null) return null;
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return _current = AuthAccount('$id', rows.first['email'] as String);
  }

  Future<AuthAccount> _open(int id, String email) async {
    await (await SharedPreferences.getInstance()).setInt(_key, id);
    return _current = AuthAccount('$id', email);
  }

  @override
  Future<AuthAccount> register(
    String name,
    String email,
    String password,
  ) async {
    final address = _normalize(email);
    final id = await _unique(
      () => _db.insert('users', {
        'name': name,
        'email': address,
        'password_hash': _hash(password),
        'created': DateTime.now().toIso8601String(),
      }),
    );
    return _open(id, address);
  }

  @override
  Future<AuthAccount> signIn(String email, String password) async {
    final address = _normalize(email);
    final rows = await _db.query(
      'users',
      where: 'email = ? AND password_hash = ?',
      whereArgs: [address, _hash(password)],
    );
    if (rows.isEmpty) {
      throw const AppException(
        'E-mail ou mot de passe incorrect. Vérifiez vos informations et réessayez.',
      );
    }
    return _open(rows.first['id'] as int, address);
  }

  @override
  Future<void> signOut() async {
    await (await SharedPreferences.getInstance()).remove(_key);
    _current = null;
  }

  @override
  Future<void> reauthenticate(String password) async {
    final rows = await _db.query(
      'users',
      where: 'id = ? AND password_hash = ?',
      whereArgs: [int.parse(_current!.id), _hash(password)],
    );
    if (rows.isEmpty) throw const AppException('Mot de passe incorrect.');
  }

  @override
  Future<void> changeEmail(String newEmail) async {
    final id = _current!.id;
    final address = _normalize(newEmail);
    await _unique(
      () => _db.update(
        'users',
        {'email': address},
        where: 'id = ?',
        whereArgs: [int.parse(id)],
      ),
    );
    _current = AuthAccount(id, address);
  }

  @override
  Future<void> deleteAccount() async {
    await _db.delete(
      'users',
      where: 'id = ?',
      whereArgs: [int.parse(_current!.id)],
    );
    await signOut();
  }

  Future<T> _unique<T>(Future<T> Function() write) async {
    try {
      return await write();
    } on DatabaseException catch (e) {
      if (!e.isUniqueConstraintError()) rethrow;
      throw const AppException('Un compte existe déjà avec cette adresse.');
    }
  }
}

/// `user_preferences` et `mood_history` gardent leurs colonnes d'origine :
/// `mood_history.mood` contient les moods choisis, séparés par des virgules.
class SqliteUserRepository implements UserRepository {
  Database get _db => Db.i.db;

  @override
  Future<AppUser?> getUser(String userId) async {
    final rows = await _db.query(
      'users',
      where: 'id = ?',
      whereArgs: [int.parse(userId)],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return AppUser(
      id: userId,
      name: row['name'] as String,
      email: row['email'] as String,
      createdAt: DateTime.parse(row['created'] as String),
    );
  }

  @override
  Future<void> saveUser(AppUser user) => _db.update(
    'users',
    {'name': user.name, 'email': user.email},
    where: 'id = ?',
    whereArgs: [int.parse(user.id)],
  );

  @override
  Future<UserPreference?> getPreference(String userId) async {
    final args = [int.parse(userId)];
    final moods = await _db.query(
      'user_preferences',
      where: 'user_id = ?',
      whereArgs: args,
      orderBy: 'id',
    );
    final settings = await _db.query(
      'user_settings',
      where: 'user_id = ?',
      whereArgs: args,
    );
    if (moods.isEmpty && settings.isEmpty) return null;
    final row = settings.firstOrNull;
    return UserPreference(
      moods: {for (final m in moods) ?Mood.fromName(m['mood'])},
      budget: Budget.fromName(row?['budget']),
      theme: ThemeChoice.fromId(row?['theme']),
    );
  }

  @override
  Future<void> savePreference(String userId, UserPreference preference) {
    final id = int.parse(userId);
    return _db.transaction((txn) async {
      await txn.delete(
        'user_preferences',
        where: 'user_id = ?',
        whereArgs: [id],
      );
      for (final mood in preference.moods) {
        await txn.insert('user_preferences', {
          'user_id': id,
          'mood': mood.name,
        });
      }
      await txn.insert('user_settings', {
        'user_id': id,
        'budget': preference.budget.name,
        'theme': preference.theme.id,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  @override
  Future<List<MoodHistory>> getMoods(String userId) async {
    final rows = await _db.query(
      'mood_history',
      where: 'user_id = ?',
      whereArgs: [int.parse(userId)],
      orderBy: 'created DESC, id DESC',
    );
    return [
      for (final row in rows)
        MoodHistory(
          id: '${row['id']}',
          moods: {
            for (final name in (row['mood'] as String).split(','))
              ?Mood.fromName(name),
          },
          source:
              MoodSource.values.asNameMap()[row['source']] ?? MoodSource.touch,
          note: row['note'] as String,
          createdAt: DateTime.parse(row['created'] as String),
        ),
    ];
  }

  @override
  String newMoodId(String userId) => '${DateTime.now().microsecondsSinceEpoch}';

  @override
  Future<void> saveMood(String userId, MoodHistory entry) =>
      _db.insert('mood_history', {
        'id': int.parse(entry.id),
        'user_id': int.parse(userId),
        'mood': entry.moods.map((m) => m.name).join(','),
        'source': entry.source.name,
        'note': entry.note,
        'created': entry.createdAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> deleteMood(String userId, String moodId) => _db.delete(
    'mood_history',
    where: 'id = ? AND user_id = ?',
    whereArgs: [int.parse(moodId), int.parse(userId)],
  );

  /// Les autres tables suivent grâce à ON DELETE CASCADE.
  @override
  Future<void> deleteUserData(String userId) =>
      _db.delete('users', where: 'id = ?', whereArgs: [int.parse(userId)]);
}
