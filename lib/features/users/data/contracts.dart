import '../models/user_models.dart';

/// Erreur dont le message peut être affiché tel quel à l'utilisateur.
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AuthAccount {
  const AuthAccount(this.id, this.email);
  final String id;
  final String email;
}

abstract interface class AuthService {
  /// Compte déjà connecté au démarrage, s'il existe.
  Future<AuthAccount?> restore();
  Future<AuthAccount> register(String name, String email, String password);
  Future<AuthAccount> signIn(String email, String password);
  Future<void> signOut();

  /// Vérifie le mot de passe avant une opération sensible.
  Future<void> reauthenticate(String password);
  Future<void> changeEmail(String newEmail);
  Future<void> deleteAccount();
}

/// CRUD des entités User, UserPreference et MoodHistory.
abstract interface class UserRepository {
  Future<AppUser?> getUser(String userId);
  Future<void> saveUser(AppUser user);

  Future<UserPreference?> getPreference(String userId);
  Future<void> savePreference(String userId, UserPreference preference);

  /// Historique, du plus récent au plus ancien.
  Future<List<MoodHistory>> getMoods(String userId);
  String newMoodId(String userId);
  Future<void> saveMood(String userId, MoodHistory entry);
  Future<void> deleteMood(String userId, String moodId);

  /// Supprime l'utilisateur, ses préférences et son historique.
  Future<void> deleteUserData(String userId);
}
