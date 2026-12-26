import 'package:flutter/material.dart';

/// Langage visuel commun (maquettes MoodTrip), en version violette.
class Palette {
  static const primary = Color(0xFF4B2A85);
  static const title = Color(0xFF311B5C);
  static const bg = Color(0xFFF9F8FB);
  static const soft = Color(0xFFEFEAF7);
  static const border = Color(0xFFE5E1EC);
  static const coral = Color(0xFFB5503C);
  static const coralSoft = Color(0xFFF9E9E4);
  static const muted = Color(0xFF6E6878);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7C3AED)).copyWith(
    primary: Palette.primary,
    onPrimary: Colors.white,
    surface: Palette.bg,
    secondaryContainer: Palette.soft,
    outlineVariant: Palette.border,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder input(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.bg,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: shape,
          backgroundColor: Colors.white,
          foregroundColor: Palette.title,
          side: const BorderSide(color: Palette.border),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: input(Palette.border),
      enabledBorder: input(Palette.border),
      focusedBorder: input(Palette.primary, 2),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Palette.border)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Palette.primary, foregroundColor: Colors.white),
    navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white, indicatorColor: Palette.soft, height: 68),
  );
}

/// En-tête : bouton retour rond, surtitre corail, grand titre.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final String overline;
  final String title;
  final List<Widget> actions;
  const AppHeader({super.key, required this.overline, required this.title, this.actions = const []});

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) {
    final back = Navigator.canPop(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(back ? 12 : 20, 8, 8, 4),
        child: Row(children: [
          if (back)
            IconButton(
              style: IconButton.styleFrom(backgroundColor: Colors.white),
              icon: const Icon(Icons.arrow_back, color: Palette.title),
              onPressed: () => Navigator.maybePop(context),
            ),
          if (back) const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(overline.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Palette.coral, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6)),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.title, fontSize: 21, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          ...actions,
        ]),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(color: Palette.title, fontSize: 17, fontWeight: FontWeight.w800))),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

/// Encadré d'information (violet pâle) ou d'alerte (corail).
class InfoBox extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool warn;
  const InfoBox(this.text, {super.key, this.icon = Icons.info_outline, this.warn = false});
  @override
  Widget build(BuildContext context) {
    final color = warn ? Palette.coral : Palette.title;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: warn ? Palette.coralSoft : Palette.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13))),
      ]),
    );
  }
}

/// Rangée de puces arrondies à choix unique.
class Pills<T> extends StatelessWidget {
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  const Pills({super.key, required this.options, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final e in options.entries) Pill(e.value, selected: e.key == value, onTap: () => onChanged(e.key)),
        ],
      );
}

class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const Pill(this.label, {super.key, this.selected = false, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Palette.primary : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: selected ? Palette.primary : Palette.border),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : Palette.title)),
        ),
      );
}

class HeroPhoto extends StatelessWidget {
  final String asset;
  final double height;
  const HeroPhoto(this.asset, {super.key, this.height = 220});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(asset, height: height, width: double.infinity, fit: BoxFit.cover),
      );
}

/// Carte avec photo, badge, favori, titre et sous-titre.
class PhotoCard extends StatelessWidget {
  final String asset;
  final String title;
  final String subtitle;
  final String? badge;
  final bool? favorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double height;
  const PhotoCard({
    super.key,
    required this.asset,
    required this.title,
    required this.subtitle,
    this.badge,
    this.favorite,
    this.onFavorite,
    this.onTap,
    this.trailing,
    this.height = 130,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            Image.asset(asset, height: height, width: double.infinity, fit: BoxFit.cover),
            if (badge != null)
              Positioned(
                left: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: Text(badge!,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Palette.title)),
                ),
              ),
            if (favorite != null)
              Positioned(
                right: 6,
                top: 6,
                child: IconButton(
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  icon: Icon(favorite! ? Icons.favorite : Icons.favorite_border,
                      color: favorite! ? Palette.coral : Palette.title, size: 20),
                  onPressed: onFavorite,
                ),
              ),
          ]),
          ListTile(
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.title)),
            subtitle: Text(subtitle, style: const TextStyle(color: Palette.muted, fontSize: 12.5)),
            trailing: trailing,
          ),
        ]),
      ),
    );
  }
}

/// Photos de Tunisie (crédits : CREDITS.md). Choisies selon le nom du lieu,
/// sinon selon le mood pour les contenus ajoutés par l'utilisateur.
class Photos {
  static String _p(String n) => 'assets/images/$n.jpg';
  static String get sidiBouSaid => _p('sidibousaid');
  static String get carthage => _p('carthage');
  static String get djerba => _p('djerba');
  static String get tozeur => _p('tozeur');
  static String get hammamet => _p('hammamet');
  static String get medina => _p('medina');
  static String get bardo => _p('bardo');
  static String get douz => _p('douz');
  static String get tabarka => _p('tabarka');
  static String get elJem => _p('eljem');
  static String get chebika => _p('chebika');

  // L'ordre compte : « mosaïque » avant « Carthage » (Salle de Carthage au Bardo).
  static String? _match(String text) {
    final t = text.toLowerCase();
    final keys = {
      'mosaïque': bardo, 'bardo': bardo, 'chebika': chebika, 'médina': medina, 'zitouna': medina,
      'sidi bou': sidiBouSaid, 'malouf': sidiBouSaid, 'carthage': carthage, 'djerba': djerba,
      'tozeur': tozeur, 'kasbah': hammamet, 'hammamet': hammamet, 'douz': douz,
      'tabarka': tabarka, 'el jem': elJem,
    };
    for (final e in keys.entries) {
      if (t.contains(e.key)) return e.value;
    }
    return null;
  }

  static String forMood(String mood, [int i = 0]) => switch (mood) {
        'detente' => [djerba, tabarka][i % 2],
        'aventure' => [douz, chebika][i % 2],
        'culture' => [elJem, carthage][i % 2],
        _ => [hammamet, sidiBouSaid][i % 2],
      };

  static String destination(Map<String, Object?> d) =>
      _match('${d['name']}') ?? _match('${d['city']}') ?? forMood('${d['mood']}', (d['id'] as int?) ?? 0);

  static String event(Map<String, Object?> e) =>
      _match('${e['title']}') ??
      _match('${e['site']}') ??
      (e['outdoor'] == 1 ? [elJem, sidiBouSaid] : [bardo, medina])[(e['id'] as int) % 2];

  static String excursion(Map<String, Object?> e) =>
      _match('${e['title']}') ?? _match('${e['dest']}') ?? [douz, chebika, tabarka][(e['id'] as int) % 3];
}
