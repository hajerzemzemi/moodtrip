# MoodTrip — Le tourisme selon votre mood

Application Flutter (Android) : 5 modules, base SQLite partagée, 5 capteurs, 1 API REST, un assistant IA.

## Lancer
```
flutter pub get
flutter run        # sur un téléphone Android réel (les capteurs n'existent pas sur la plupart des émulateurs)
```

## Architecture
- `lib/core/db.dart` : base SQLite unique (sqflite), 15 tables liées par clés étrangères, données de démo (destinations tunisiennes).
- `lib/core/session/session_controller.dart` : compte, préférences et moods. Tient à jour `Session` (`userId`, `userName`, `mood`), que lisent les autres modules.
- `lib/core/services.dart` : `Session` (lecture seule), GPS (geolocator), météo HTTP (Open-Meteo), canal natif luminosité, utilitaires.
- `lib/core/theme/app_theme.dart` : couleurs selon le mood. Dans un écran, utiliser `context.colors` (`ink`, `card`, `accent`...) et jamais une couleur fixe.
- `lib/core/ui.dart` : composants communs (en-tête, puces, cartes photo).
- `lib/features/users/` : module 1.
- `lib/main.dart` : démarrage, accès selon la connexion et navigation : Accueil, Explorer, Activités, Itinéraires, Profil.
- `assets/images/` : photos de Tunisie (Wikimedia Commons, voir `CREDITS.md`).

| Module | Fichier | Entités | CRUD | Capteur |
|---|---|---|---|---|
| 1 Utilisateurs / mood | `features/users/`, `home_screen.dart` | users, user_preferences, user_settings, mood_history | profil, préférences, historique | Gyroscope : incliner pour choisir ses moods |
| 2 Destinations | `destinations_screen.dart` | categories, destinations, tourist_sites | les 3 | GPS : distance, tri, filtres, carte OSM |
| 3 Événements | `events_screen.dart` | events, event_registrations | événements, inscriptions/annulations | Luminosité (natif Android) → plein air / intérieur |
| 4 Itinéraires | `itineraries_screen.dart` | itineraries, itinerary_stops, favorites | les 3 | Magnétomètre : boussole vers l'étape |
| 5 Surprise / excursions | `surprise_screen.dart` | excursions, bookings, surprise_suggestions | les 3 | Accéléromètre : secouer pour une surprise |

## Moods
24 moods à choix multiple (`features/users/models/mood.dart`). Les modules 2 à 5 en connaissent 4 : `Mood.main` donne le mood correspondant, et `Session.mood` contient celui du premier mood choisi.

## Décris ta journée (IA)
Le texte est envoyé à Gemini par Firebase AI Logic (projet `moodtrip-app-2026`), sans clé à installer. Firebase ne sert qu'à cela : les comptes et les données restent dans SQLite. Sans réseau, sans quota ou hors Android/Web, l'analyse se fait par mots-clés.

Le dépôt étant public, le jeton de test Firebase n'y est pas. Demander `secrets.json` au responsable du module 1, le placer à la racine (il est ignoré par Git), puis :
```
flutter run --dart-define-from-file=secrets.json
```
Sans ce fichier, `flutter run` fonctionne normalement et le bot analyse par mots-clés.

## Tests
```
flutter test
```

## Repli quand un capteur manque
- Gyroscope / accéléromètre : tap sur les cartes, bouton « Surprenez-moi ».
- GPS refusé : position par défaut Tunis.
- Luminosité absente : estimation via la météo (Open-Meteo).
- Magnétomètre absent : message d'indisponibilité.

## Limites connues
- La base est locale à l'appareil (pas de comptes partagés entre téléphones).
- Boussole sans compensation d'inclinaison : tenir le téléphone à plat.
- Le mot de passe est haché en SHA-256 sans sel (suffisant pour un projet pédagogique).
