import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base SQLite unique et partagée par les 5 modules.
/// Entités : users, user_preferences, user_settings, mood_history (M1) · categories,
/// destinations, tourist_sites (M2) · events, event_registrations (M3) ·
/// itineraries, itinerary_stops, favorites (M4) · excursions, bookings,
/// surprise_suggestions (M5).
class Db {
  Db._();
  static final Db i = Db._();
  late Database db;

  Future<void> init() async {
    final path = p.join(await getDatabasesPath(), 'moodtrip.db');
    db = await openDatabase(
      path,
      version: 2,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) async {
        await _create(d);
        await _upgradeUsers(d);
        await _seed(d);
      },
      onUpgrade: (d, from, to) async {
        if (from < 2) await _upgradeUsers(d);
      },
    );
  }

  Future<void> _create(Database d) async {
    const t = [
      '''CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
         email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, created TEXT NOT NULL)''',
      '''CREATE TABLE user_preferences(id INTEGER PRIMARY KEY AUTOINCREMENT,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         mood TEXT NOT NULL, UNIQUE(user_id, mood))''',
      '''CREATE TABLE mood_history(id INTEGER PRIMARY KEY AUTOINCREMENT,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         mood TEXT NOT NULL, created TEXT NOT NULL)''',
      '''CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE)''',
      '''CREATE TABLE destinations(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
         city TEXT, description TEXT, category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
         mood TEXT NOT NULL, budget INTEGER NOT NULL DEFAULT 0, lat REAL NOT NULL, lon REAL NOT NULL)''',
      '''CREATE TABLE tourist_sites(id INTEGER PRIMARY KEY AUTOINCREMENT,
         destination_id INTEGER NOT NULL REFERENCES destinations(id) ON DELETE CASCADE,
         name TEXT NOT NULL, type TEXT, lat REAL NOT NULL, lon REAL NOT NULL)''',
      '''CREATE TABLE events(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, description TEXT,
         category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
         site_id INTEGER REFERENCES tourist_sites(id) ON DELETE SET NULL,
         date TEXT NOT NULL, time TEXT NOT NULL, price REAL NOT NULL DEFAULT 0,
         seats INTEGER NOT NULL DEFAULT 20, outdoor INTEGER NOT NULL DEFAULT 0)''',
      '''CREATE TABLE event_registrations(id INTEGER PRIMARY KEY AUTOINCREMENT,
         event_id INTEGER NOT NULL REFERENCES events(id) ON DELETE CASCADE,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         created TEXT NOT NULL, UNIQUE(event_id, user_id))''',
      '''CREATE TABLE itineraries(id INTEGER PRIMARY KEY AUTOINCREMENT,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         name TEXT NOT NULL, created TEXT NOT NULL)''',
      '''CREATE TABLE itinerary_stops(id INTEGER PRIMARY KEY AUTOINCREMENT,
         itinerary_id INTEGER NOT NULL REFERENCES itineraries(id) ON DELETE CASCADE,
         site_id INTEGER NOT NULL REFERENCES tourist_sites(id) ON DELETE CASCADE,
         position INTEGER NOT NULL, visited INTEGER NOT NULL DEFAULT 0)''',
      '''CREATE TABLE favorites(id INTEGER PRIMARY KEY AUTOINCREMENT,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         itinerary_id INTEGER NOT NULL REFERENCES itineraries(id) ON DELETE CASCADE,
         UNIQUE(user_id, itinerary_id))''',
      '''CREATE TABLE excursions(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL,
         description TEXT, destination_id INTEGER REFERENCES destinations(id) ON DELETE SET NULL,
         price REAL NOT NULL DEFAULT 0, difficulty TEXT NOT NULL DEFAULT 'Facile')''',
      '''CREATE TABLE bookings(id INTEGER PRIMARY KEY AUTOINCREMENT,
         excursion_id INTEGER NOT NULL REFERENCES excursions(id) ON DELETE CASCADE,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         date TEXT NOT NULL, persons INTEGER NOT NULL DEFAULT 1)''',
      '''CREATE TABLE surprise_suggestions(id INTEGER PRIMARY KEY AUTOINCREMENT,
         user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
         destination_id INTEGER NOT NULL REFERENCES destinations(id) ON DELETE CASCADE,
         mood TEXT, saved INTEGER NOT NULL DEFAULT 0, created TEXT NOT NULL)''',
    ];
    for (final s in t) {
      await d.execute(s);
    }
  }

  /// Version 2, module 1 : thème et budget, moods multiples, source et note.
  Future<void> _upgradeUsers(Database d) async {
    await d.execute('''CREATE TABLE user_settings(
         user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
         budget TEXT NOT NULL, theme TEXT NOT NULL)''');
    await d.execute("ALTER TABLE mood_history ADD COLUMN source TEXT NOT NULL DEFAULT 'touch'");
    await d.execute("ALTER TABLE mood_history ADD COLUMN note TEXT NOT NULL DEFAULT ''");
  }

  Future<void> _seed(Database d) async {
    final cats = ['Plage', 'Monument', 'Musée', 'Site naturel', 'Festival', 'Visite guidée'];
    for (final c in cats) {
      await d.insert('categories', {'name': c});
    }
    // name, city, description, category(1..4), mood, budget TND/jour, lat, lon
    final dest = [
      ['Sidi Bou Saïd', 'Tunis', 'Village blanc et bleu surplombant la mer.', 2, 'culture', 80, 36.8702, 10.3417],
      ['Carthage', 'Tunis', 'Ruines puniques et romaines classées UNESCO.', 2, 'culture', 40, 36.8528, 10.3233],
      ['Île de Djerba', 'Médenine', 'Plages, souks et artisanat insulaire.', 1, 'detente', 150, 33.8756, 10.8575],
      ['Tozeur', 'Tozeur', 'Oasis, palmeraie et lac salé.', 4, 'aventure', 100, 33.9197, 8.1335],
      ['Hammamet', 'Nabeul', 'Station balnéaire et médina fortifiée.', 1, 'fete', 160, 36.4, 10.6167],
      ['Médina de Tunis', 'Tunis', 'Souks, mosquées et ruelles historiques.', 2, 'culture', 50, 36.7983, 10.17],
      ['Musée du Bardo', 'Tunis', 'Plus riche collection de mosaïques romaines.', 3, 'culture', 30, 36.8092, 10.1342],
      ['Douz', 'Kébili', 'Porte du Sahara, dunes et balades en dromadaire.', 4, 'aventure', 120, 33.4569, 9.0208],
      ['Tabarka', 'Jendouba', 'Côte corallienne, plongée et forêts.', 1, 'detente', 130, 36.954, 8.758],
      ['Amphithéâtre d\'El Jem', 'Mahdia', 'Colisée romain très bien conservé.', 2, 'culture', 35, 35.2964, 10.7068],
    ];
    for (final x in dest) {
      await d.insert('destinations', {
        'name': x[0], 'city': x[1], 'description': x[2], 'category_id': x[3],
        'mood': x[4], 'budget': x[5], 'lat': x[6], 'lon': x[7],
      });
    }
    // destination_id, name, type, lat, lon
    final sites = [
      [1, 'Café des Nattes', 'Café historique', 36.8707, 10.3412],
      [1, 'Palais Ennejma Ezzahra', 'Palais', 36.8722, 10.3451],
      [2, 'Thermes d\'Antonin', 'Ruines', 36.8531, 10.3305],
      [2, 'Colline de Byrsa', 'Colline', 36.8528, 10.3238],
      [3, 'Souk de Houmt Souk', 'Souk', 33.8760, 10.8570],
      [3, 'Synagogue de la Ghriba', 'Lieu de culte', 33.8089, 10.8575],
      [4, 'Chott el Djerid', 'Lac salé', 33.8667, 8.4],
      [5, 'Kasbah d\'Hammamet', 'Forteresse', 36.4013, 10.6228],
      [6, 'Mosquée Zitouna', 'Mosquée', 36.7983, 10.1713],
      [6, 'Souk el Attarine', 'Souk', 36.7990, 10.1700],
      [7, 'Salle de Carthage', 'Musée', 36.8093, 10.1341],
      [10, 'Amphithéâtre', 'Monument', 35.2964, 10.7068],
    ];
    for (final x in sites) {
      await d.insert('tourist_sites', {
        'destination_id': x[0], 'name': x[1], 'type': x[2], 'lat': x[3], 'lon': x[4],
      });
    }
    final ev = [
      ['Festival International de Carthage', 'Concerts en plein air dans le théâtre romain.', 5, 4, '2027-07-15', '21:00', 45.0, 200, 1],
      ['Visite guidée de la médina', 'Parcours commenté des souks et monuments.', 6, 10, '2027-03-10', '10:00', 15.0, 25, 1],
      ['Exposition de mosaïques', 'Mosaïques romaines et ateliers de restauration.', 5, 11, '2027-04-02', '14:00', 10.0, 40, 0],
      ['Soirée musique malouf', 'Concert de musique traditionnelle.', 5, 1, '2027-05-20', '20:30', 25.0, 60, 0],
      ['Coucher de soleil à la Kasbah', 'Balade et photographie au crépuscule.', 6, 8, '2027-06-05', '18:30', 12.0, 30, 1],
    ];
    for (final x in ev) {
      await d.insert('events', {
        'title': x[0], 'description': x[1], 'category_id': x[2], 'site_id': x[3],
        'date': x[4], 'time': x[5], 'price': x[6], 'seats': x[7], 'outdoor': x[8],
      });
    }
    final ex = [
      ['Randonnée dans les dunes de Douz', 'Marche et nuit sous tente dans le désert.', 8, 90.0, 'Moyen'],
      ['Quad dans l\'oasis de Tozeur', 'Parcours en quad à travers la palmeraie.', 4, 70.0, 'Facile'],
      ['Plongée à Tabarka', 'Baptême de plongée au milieu du corail.', 9, 110.0, 'Difficile'],
      ['Balade en kayak à Djerba', 'Tour des lagunes en kayak.', 3, 45.0, 'Facile'],
      ['Trek aux montagnes de Chebika', 'Cascades et canyons dans l\'atlas.', 4, 60.0, 'Moyen'],
    ];
    for (final x in ex) {
      await d.insert('excursions', {
        'title': x[0], 'description': x[1], 'destination_id': x[2],
        'price': x[3], 'difficulty': x[4],
      });
    }
  }

  // ---- Helpers génériques CRUD ----
  Future<List<Map<String, Object?>>> all(String table,
          {String? where, List<Object?>? args, String? orderBy}) =>
      db.query(table, where: where, whereArgs: args, orderBy: orderBy);

  Future<int> insert(String table, Map<String, Object?> v) => db.insert(table, v);

  Future<int> update(String table, int id, Map<String, Object?> v) =>
      db.update(table, v, where: 'id = ?', whereArgs: [id]);

  Future<int> delete(String table, int id) =>
      db.delete(table, where: 'id = ?', whereArgs: [id]);

  Future<List<Map<String, Object?>>> raw(String sql, [List<Object?>? args]) =>
      db.rawQuery(sql, args);
}
