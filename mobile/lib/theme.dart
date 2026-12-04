import 'package:material_ui/material_ui.dart';

/// Jetons du design system FasoGuardian (frontend/projects/ui/src/styles/tokens.css), thème sombre et clair.
/// L'ambre est réservé aux alertes (SOS, retrait non autorisé, sortie de zone).
@immutable
class Couleurs extends ThemeExtension<Couleurs> {
  const Couleurs({
    required this.fond,
    required this.surface,
    required this.surface2,
    required this.trait,
    required this.traitFort,
    required this.texte,
    required this.texte2,
    required this.texte3,
    required this.accent,
    required this.primaire,
    required this.succes,
    required this.attention,
    required this.danger,
    required this.alerte,
    required this.surAlerte,
    required this.sombre,
  });

  final Color fond, surface, surface2, trait, traitFort, texte, texte2, texte3;
  final Color accent, primaire, succes, attention, danger, alerte, surAlerte;
  final bool sombre;

  Color get accentDoux => accent.withValues(alpha: sombre ? 0.16 : 0.12);
  Color get succesDoux => succes.withValues(alpha: sombre ? 0.16 : 0.12);
  Color get alerteDouce => alerte.withValues(alpha: sombre ? 0.16 : 0.18);
  Color get dangerDoux => danger.withValues(alpha: sombre ? 0.16 : 0.12);

  static const nuit = Couleurs(
    fond: Color(0xFF0A0E1A),
    surface: Color(0xFF121829),
    surface2: Color(0xFF1A2139),
    trait: Color(0xFF232B45),
    traitFort: Color(0xFF323C5C),
    texte: Color(0xFFF3F5FA),
    texte2: Color(0xFFA9B1C7),
    texte3: Color(0xFF7F89A5),
    accent: Color(0xFF2FA8FF),
    primaire: Color(0xFF245BAE),
    succes: Color(0xFF3DD39B),
    attention: Color(0xFFB79CFF),
    danger: Color(0xFFFF6B78),
    alerte: Color(0xFFFF9F1C),
    surAlerte: Color(0xFF0A0E1A),
    sombre: true,
  );

  static const jour = Couleurs(
    fond: Color(0xFFF5F7FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEAEEF5),
    trait: Color(0xFFDCE2EC),
    traitFort: Color(0xFFC2CADA),
    texte: Color(0xFF0A0E1A),
    texte2: Color(0xFF3D4767),
    texte3: Color(0xFF5F6A8C),
    accent: Color(0xFF0067B5),
    primaire: Color(0xFF123C7A),
    succes: Color(0xFF0E7A52),
    attention: Color(0xFF5B3FC4),
    danger: Color(0xFFC42B3B),
    alerte: Color(0xFFFF9F1C),
    surAlerte: Color(0xFF0A0E1A),
    sombre: false,
  );

  @override
  Couleurs copyWith() => this;

  @override
  Couleurs lerp(ThemeExtension<Couleurs>? other, double t) => t < 0.5 ? this : (other as Couleurs? ?? this);
}

/// Accès court aux couleurs : `context.c.accent`.
extension AccesCouleurs on BuildContext {
  Couleurs get c => Theme.of(this).extension<Couleurs>()!;
}

/// Rayons (radius-sm, md, lg, xl).
abstract final class Rayons {
  static const sm = 10.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}

/// Police variable : la graisse passe aussi par l'axe « wght », que toutes les versions d'Android n'infèrent pas.
TextStyle _style(String famille, double taille, FontWeight graisse, double hauteur, {double espacement = 0}) => TextStyle(
  fontFamily: famille,
  fontSize: taille,
  fontWeight: graisse,
  fontVariations: [FontVariation.weight(graisse.value.toDouble())],
  height: hauteur,
  letterSpacing: espacement * taille,
);

/// Échelle typographique : Sora pour les titres, Inter pour le texte.
abstract final class Textes {
  static final titreEcran = _style('Sora', 26, FontWeight.w700, 1.2, espacement: -0.02);
  static final h2 = _style('Sora', 20, FontWeight.w700, 1.25, espacement: -0.01);
  static final h3 = _style('Inter', 17, FontWeight.w600, 1.3);
  static final donnee = _style('Sora', 24, FontWeight.w700, 1.15);
  static final corps = _style('Inter', 15, FontWeight.w400, 1.5);
  static final corpsFort = _style('Inter', 15, FontWeight.w600, 1.5);
  static final label = _style('Inter', 13, FontWeight.w500, 1.4);
  static final labelFort = _style('Inter', 13, FontWeight.w600, 1.4);
  static final legende = _style('Inter', 12, FontWeight.w500, 1.35);
  static final surtitre = _style('Inter', 12, FontWeight.w600, 1.35, espacement: 0.08);
}

ThemeData construireTheme(Couleurs c) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: c.sombre ? Brightness.dark : Brightness.light,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: c.fond,
    colorScheme: ColorScheme(
      brightness: c.sombre ? Brightness.dark : Brightness.light,
      primary: c.primaire,
      onPrimary: Colors.white,
      secondary: c.accent,
      onSecondary: c.fond,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.texte,
      surfaceContainerHighest: c.surface2,
      outline: c.traitFort,
      outlineVariant: c.trait,
    ),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.texte, displayColor: c.texte, fontFamily: 'Inter'),
    appBarTheme: AppBarTheme(
      backgroundColor: c.fond,
      foregroundColor: c.texte,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: Textes.h3.copyWith(color: c.texte),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.accentDoux,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (etats) => Textes.legende.copyWith(color: etats.contains(WidgetState.selected) ? c.accent : c.texte2),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (etats) => IconThemeData(color: etats.contains(WidgetState.selected) ? c.accent : c.texte2, size: 24),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: Textes.label.copyWith(color: c.texte2),
      floatingLabelStyle: Textes.label.copyWith(color: c.accent),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.md),
        borderSide: BorderSide(color: c.traitFort),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.md),
        borderSide: BorderSide(color: c.traitFort),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.md),
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.xl))),
    ),
    dividerTheme: DividerThemeData(color: c.trait, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.surface2,
      contentTextStyle: Textes.corps.copyWith(color: c.texte),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
