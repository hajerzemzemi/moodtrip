import 'package:firebase_app_check/firebase_app_check.dart';

/// Jeton de test commun à l'équipe, à demander au responsable du module 1.
///
/// Il se place dans `secrets.json`, ignoré par Git car le dépôt est public :
/// `flutter run --dart-define-from-file=secrets.json`
const _teamDebugToken = String.fromEnvironment('APP_CHECK_TOKEN');

Future<void> activateAppCheck() async {
  if (_teamDebugToken.isEmpty) {
    throw StateError('APP_CHECK_TOKEN absent, voir le README.');
  }
  await FirebaseAppCheck.instance.activate(
    providerAndroid: const AndroidDebugProvider(debugToken: _teamDebugToken),
    providerWeb: WebDebugProvider(debugToken: _teamDebugToken),
  );
}
