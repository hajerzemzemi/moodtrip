import '../models/user_models.dart';
import 'contracts.dart';

/// Implémentations sans base de données, pour les tests.
class InMemoryAuthService implements AuthService {
  final _accounts = <String, ({String id, String password})>{};
  AuthAccount? _current;
  int _nextId = 1;

  @override
  Future<AuthAccount?> restore() async => _current;

  @override
  Future<AuthAccount> register(
    String name,
    String email,
    String password,
  ) async {
    if (_accounts.containsKey(email)) {
      throw const AppException('Un compte existe déjà avec cette adresse.');
    }
    final id = '${_nextId++}';
    _accounts[email] = (id: id, password: password);
    return _current = AuthAccount(id, email);
  }

  @override
  Future<AuthAccount> signIn(String email, String password) async {
    final account = _accounts[email];
    if (account == null || account.password != password) {
      throw const AppException(
        'E-mail ou mot de passe incorrect. Vérifiez vos informations et réessayez.',
      );
    }
    return _current = AuthAccount(account.id, email);
  }

  @override
  Future<void> signOut() async => _current = null;

  @override
  Future<void> reauthenticate(String password) async {
    if (_accounts[_current?.email]?.password != password) {
      throw const AppException('Mot de passe incorrect.');
    }
  }

  @override
  Future<void> changeEmail(String newEmail) async {
    if (_accounts.containsKey(newEmail)) {
      throw const AppException('Un compte existe déjà avec cette adresse.');
    }
    _accounts[newEmail] = _accounts.remove(_current!.email)!;
    _current = AuthAccount(_current!.id, newEmail);
  }

  @override
  Future<void> deleteAccount() async {
    _accounts.remove(_current?.email);
    _current = null;
  }
}

class InMemoryUserRepository implements UserRepository {
  final _users = <String, AppUser>{};
  final _preferences = <String, UserPreference>{};
  final _moods = <String, Map<String, MoodHistory>>{};
  int _nextMoodId = 1;

  @override
  Future<AppUser?> getUser(String userId) async => _users[userId];

  @override
  Future<void> saveUser(AppUser user) async => _users[user.id] = user;

  @override
  Future<UserPreference?> getPreference(String userId) async =>
      _preferences[userId];

  @override
  Future<void> savePreference(String userId, UserPreference preference) async =>
      _preferences[userId] = preference;

  @override
  Future<List<MoodHistory>> getMoods(String userId) async =>
      [...?_moods[userId]?.values]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  String newMoodId(String userId) => 'mood-${_nextMoodId++}';

  @override
  Future<void> saveMood(String userId, MoodHistory entry) async =>
      (_moods[userId] ??= {})[entry.id] = entry;

  @override
  Future<void> deleteMood(String userId, String moodId) async =>
      _moods[userId]?.remove(moodId);

  @override
  Future<void> deleteUserData(String userId) async {
    _users.remove(userId);
    _preferences.remove(userId);
    _moods.remove(userId);
  }
}
