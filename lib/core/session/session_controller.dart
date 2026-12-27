import 'package:flutter/foundation.dart';

import '../../features/users/data/contracts.dart';
import '../../features/users/models/mood.dart';
import '../../features/users/models/user_models.dart';
import '../services.dart';

enum SessionStatus { loading, signedOut, signedIn }

/// Session partagée avec tous les modules.
///
/// Les autres modules lisent `Session` (`userId`, `userName`, `mood`), tenue à
/// jour ici, ou `context.watch<SessionController>()` pour les 24 moods.
class SessionController extends ChangeNotifier {
  SessionController({
    required this._auth,
    required this._repository,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AuthService _auth;
  final UserRepository _repository;
  final DateTime Function() _now;

  SessionStatus _status = SessionStatus.loading;
  AppUser? _user;
  UserPreference _preference = const UserPreference();
  List<MoodHistory> _moods = const [];

  SessionStatus get status => _status;
  AppUser? get user => _user;
  UserPreference get preference => _preference;
  List<MoodHistory> get moods => List.unmodifiable(_moods);

  /// Moods du moment, dans l'ordre choisi ; vide si aucun.
  Set<Mood> get currentMoods => _moods.firstOrNull?.moods ?? const {};

  /// Moods dont l'application mélange les couleurs ; vide : beige doré.
  Set<Mood> get themeMoods => _preference.theme.resolve(currentMoods);

  String get _dataId => _user!.id;

  @override
  void notifyListeners() {
    final user = _user;
    final mood = currentMoods.firstOrNull ?? _preference.moods.firstOrNull;
    Session.userId = user == null ? null : int.parse(user.id);
    Session.userName = user?.name ?? '';
    Session.mood = (mood ?? Mood.detente).main.name;
    super.notifyListeners();
  }

  Future<void> start() async {
    try {
      final account = await _auth.restore();
      if (account != null) return await _open(account);
    } on AppException catch (e) {
      debugPrint('Session non restaurée : $e');
    }
    _close();
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserPreference preference,
  }) async {
    final account = await _auth.register(
      name.trim(),
      email.trim(),
      password,
    );
    await _open(account, name: name.trim(), initialPreference: preference);
  }

  Future<void> signIn(String email, String password) async =>
      _open(await _auth.signIn(email.trim(), password));

  Future<void> _open(
    AuthAccount account, {
    String? name,
    UserPreference? initialPreference,
  }) async {
    var user = await _repository.getUser(account.id);
    // Crée le profil, ou le répare si l'inscription avait été interrompue.
    if (user == null) {
      user = AppUser(
        id: account.id,
        name: name ?? account.email.split('@').first,
        email: account.email,
        createdAt: _now(),
      );
      await _repository.saveUser(user);
    } else if (user.email != account.email) {
      user = user.copyWith(email: account.email);
      await _repository.saveUser(user);
    }
    var preference = await _repository.getPreference(account.id);
    if (preference == null) {
      preference = initialPreference ?? const UserPreference();
      await _repository.savePreference(account.id, preference);
    }
    final moods = await _repository.getMoods(account.id);

    _user = user;
    _preference = preference;
    _moods = moods;
    _status = SessionStatus.signedIn;
    notifyListeners();
  }

  void _close() {
    _user = null;
    _preference = const UserPreference();
    _moods = const [];
    _status = SessionStatus.signedOut;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _close();
  }

  Future<void> updateProfile({
    required String name,
    required UserPreference preference,
  }) async {
    final user = _user!.copyWith(name: name.trim());
    await _repository.saveUser(user);
    await _repository.savePreference(_dataId, preference);
    _user = user;
    _preference = preference;
    notifyListeners();
  }

  /// Change les couleurs tout de suite, puis enregistre le choix.
  Future<void> setTheme(ThemeChoice theme) async {
    _preference = _preference.copyWith(theme: theme);
    notifyListeners();
    await _repository.savePreference(_dataId, _preference);
  }

  Future<void> changeEmail(String newEmail, String password) async {
    await _auth.reauthenticate(password);
    final email = newEmail.trim().toLowerCase();
    await _auth.changeEmail(email);
    final user = _user!.copyWith(email: email);
    await _repository.saveUser(user);
    _user = user;
    notifyListeners();
  }

  Future<void> deleteAccount(String password) async {
    await _auth.reauthenticate(password);
    await _repository.deleteUserData(_dataId);
    await _auth.deleteAccount();
    _close();
  }

  /// [moods] peut être vide : l'utilisateur n'a pas de mood particulier.
  Future<void> addMoods(Set<Mood> moods, MoodSource source) async {
    final entry = MoodHistory(
      id: _repository.newMoodId(_dataId),
      moods: moods,
      source: source,
      createdAt: _now(),
    );
    await _repository.saveMood(_dataId, entry);
    _moods = [entry, ..._moods];
    notifyListeners();
  }

  Future<void> updateMood(MoodHistory entry) async {
    await _repository.saveMood(_dataId, entry);
    _moods = [for (final m in _moods) m.id == entry.id ? entry : m];
    notifyListeners();
  }

  Future<void> deleteMood(String id) async {
    await _repository.deleteMood(_dataId, id);
    _moods = _moods.where((m) => m.id != id).toList();
    notifyListeners();
  }
}
