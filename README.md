# MoodTrip — Le tourisme selon votre mood

Application Flutter (Android) : 5 modules, base SQLite partagée, 5 capteurs, 1 API REST.

## Lancer
```
flutter pub get
flutter run        # sur un téléphone Android réel (les capteurs n'existent pas sur la plupart des émulateurs)
```

## Architecture
- `lib/core/db.dart` : base SQLite unique (sqflite), 14 tables liées par clés étrangères, données de démo (destinations tunisiennes).
- `lib/core/services.dart` : session (SharedPreferences), GPS (geolocator), météo HTTP (Open-Meteo), canal natif luminosité, utilitaires.
- `lib/core/ui.dart` : thème violet et composants communs (en-tête, puces, cartes photo).
- `lib/main.dart` : routes nommées (`/welcome`, `/login`, `/register`, `/home`) et navigation : Accueil, Explorer, Activités, Itinéraires, Profil.
- `assets/images/` : photos de Tunisie (Wikimedia Commons, voir `CREDITS.md`).

| Module | Fichier | Entités | CRUD | Capteur |
|---|---|---|---|---|
| 1 Utilisateurs / mood | `auth_screen.dart`, `profile_screen.dart`, `mood_screen.dart`, `home_screen.dart` | users, user_preferences, mood_history | profil, préférences, historique | Gyroscope : incliner pour changer de mood |
| 2 Destinations | `destinations_screen.dart` | categories, destinations, tourist_sites | les 3 | GPS : distance, tri, filtres, carte OSM |
| 3 Événements | `events_screen.dart` | events, event_registrations | événements, inscriptions/annulations | Luminosité (natif Android) → plein air / intérieur |
| 4 Itinéraires | `itineraries_screen.dart` | itineraries, itinerary_stops, favorites | les 3 | Magnétomètre : boussole vers l'étape |
| 5 Surprise / excursions | `surprise_screen.dart` | excursions, bookings, surprise_suggestions | les 3 | Accéléromètre : secouer pour une surprise |

## Repli quand un capteur manque
- Gyroscope / accéléromètre : tap sur les cartes, bouton « Surprenez-moi ».
- GPS refusé : position par défaut Tunis.
- Luminosité absente : estimation via la météo (Open-Meteo).
- Magnétomètre absent : message d'indisponibilité.

## Limites connues
- La base est locale à l'appareil (pas de comptes partagés entre téléphones).
- Boussole sans compensation d'inclinaison : tenir le téléphone à plat.
- Le mot de passe est haché en SHA-256 sans sel (suffisant pour un projet pédagogique).
