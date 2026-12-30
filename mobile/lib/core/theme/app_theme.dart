import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ============================================================================
/// SAMA SAGNSÉ — Charte graphique officielle
/// Système de Design Flutter Material 3 (Android & iOS)
/// Application stricte de la charte graphique :
///   - Noir Ébène (#1C1A19), Or Satiné (#C69C4E), Terracotta Velours (#9E4B3B)
///   - Fond Lin Pur (#FAF9F6), Surface Blanc Pur (#FFFFFF)
///   - Gris Taupe (#6E6862), Bordures Sable (#E5E0D8)
///   - Statuts : Succès (#2E6F4E), En cours (#D9822B), Rupture/Annulé (#A62C2B)
///   - Typographie : Playfair Display (Titres) & Plus Jakarta Sans (UI & FCFA)
///   - Cartes : Rayon 10px, Photos 4:5 (porté) & 1:1 (texture), Icônes 1.5px
/// ============================================================================

abstract final class SamaSagnsePalette {
  // Identité de marque
  static const Color ebony = Color(0xFF1C1A19);       // Primaire
  static const Color satinGold = Color(0xFFC69C4E);   // Secondaire (Prestige / Actif)
  static const Color terracotta = Color(0xFF9E4B3B);  // Tertiaire (Promos / Nouveau)

  // Fonds & Surfaces lumineuses (neutres pour ne pas dénaturer les tissus)
  static const Color pureLinen = Color(0xFFFAF9F6);   // Fond principal
  static const Color pureWhite = Color(0xFFFFFFFF);   // Cartes produits & modales

  // Textes secondaires & Bordures
  static const Color taupeGrey = Color(0xFF6E6862);   // Texte secondaire
  static const Color sandBorder = Color(0xFFE5E0D8);  // Bordures & filets

  // Statuts métier (Commandes, Paiements, Disponibilité stock)
  static const Color statusSuccess = Color(0xFF2E6F4E); // Payé / Livré / En stock
  static const Color statusWarning = Color(0xFFD9822B); // En cours / Préparation
  static const Color statusDanger = Color(0xFFA62C2B);  // Annulé / Rupture
}

/// Extension sémantique de thème pour accéder aux couleurs métier Sama Sagnsé
/// via `Theme.of(context).extension<SamaSagnseSemantics>()!`
@immutable
class SamaSagnseSemantics extends ThemeExtension<SamaSagnseSemantics> {
  const SamaSagnseSemantics({
    required this.success,
    required this.warning,
    required this.danger,
    required this.satinGold,
    required this.terracotta,
    required this.sandBorder,
    required this.taupeText,
  });

  final Color success;
  final Color warning;
  final Color danger;
  final Color satinGold;
  final Color terracotta;
  final Color sandBorder;
  final Color taupeText;

  static const SamaSagnseSemantics light = SamaSagnseSemantics(
    success: SamaSagnsePalette.statusSuccess,
    warning: SamaSagnsePalette.statusWarning,
    danger: SamaSagnsePalette.statusDanger,
    satinGold: SamaSagnsePalette.satinGold,
    terracotta: SamaSagnsePalette.terracotta,
    sandBorder: SamaSagnsePalette.sandBorder,
    taupeText: SamaSagnsePalette.taupeGrey,
  );

  @override
  SamaSagnseSemantics copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? satinGold,
    Color? terracotta,
    Color? sandBorder,
    Color? taupeText,
  }) {
    return SamaSagnseSemantics(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      satinGold: satinGold ?? this.satinGold,
      terracotta: terracotta ?? this.terracotta,
      sandBorder: sandBorder ?? this.sandBorder,
      taupeText: taupeText ?? this.taupeText,
    );
  }

  @override
  SamaSagnseSemantics lerp(
    covariant ThemeExtension<SamaSagnseSemantics>? other,
    double t,
  ) {
    if (other is! SamaSagnseSemantics) return this;
    return SamaSagnseSemantics(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      satinGold: Color.lerp(satinGold, other.satinGold, t)!,
      terracotta: Color.lerp(terracotta, other.terracotta, t)!,
      sandBorder: Color.lerp(sandBorder, other.sandBorder, t)!,
      taupeText: Color.lerp(taupeText, other.taupeText, t)!,
    );
  }
}

abstract final class SamaSagnseTheme {
  /// Familles typographiques (déclarées dans `pubspec.yaml` ou via `google_fonts`)
  static const String serifFontFamily = 'Playfair Display';
  static const String sansFontFamily = 'Plus Jakarta Sans';

  /// Constantes géométriques UI Sama Sagnsé
  static const double cardRadius = 10.0;
  static const double fabricWornAspectRatio = 4 / 5;    // Tissus portés
  static const double fabricTextureAspectRatio = 1 / 1; // Zoom texture 1:1
  static const double iconStrokeWeight = 1.5;

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: SamaSagnsePalette.ebony,
      onPrimary: SamaSagnsePalette.pureWhite,
      secondary: SamaSagnsePalette.satinGold,
      onSecondary: SamaSagnsePalette.ebony,
      tertiary: SamaSagnsePalette.terracotta,
      onTertiary: SamaSagnsePalette.pureWhite,
      error: SamaSagnsePalette.statusDanger,
      onError: SamaSagnsePalette.pureWhite,
      surface: SamaSagnsePalette.pureWhite,
      onSurface: SamaSagnsePalette.ebony,
      onSurfaceVariant: SamaSagnsePalette.taupeGrey,
      outline: SamaSagnsePalette.sandBorder,
      outlineVariant: SamaSagnsePalette.sandBorder,
    );

    const textTheme = TextTheme(
      // Titres & Identité (Playfair Display)
      displayLarge: TextStyle(
        fontFamily: serifFontFamily,
        fontSize: 34,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontFamily: serifFontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontFamily: serifFontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
      ),
      headlineSmall: TextStyle(
        fontFamily: serifFontFamily,
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
      ),
      // Interface, fiches produits & prix FCFA (Plus Jakarta Sans)
      titleMedium: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
      ),
      titleSmall: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: SamaSagnsePalette.ebony,
      ),
      bodyLarge: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: SamaSagnsePalette.ebony,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: SamaSagnsePalette.taupeGrey,
        height: 1.45,
      ),
      labelLarge: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
      labelSmall: TextStyle(
        fontFamily: sansFontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: SamaSagnsePalette.taupeGrey,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: SamaSagnsePalette.pureLinen,
      fontFamily: sansFontFamily,
      textTheme: textTheme,
      extensions: const <ThemeExtension<dynamic>>[
        SamaSagnseSemantics.light,
      ],

      // Barre supérieure épurée Lin Pur / Noir Ébène
      appBarTheme: const AppBarTheme(
        backgroundColor: SamaSagnsePalette.pureLinen,
        foregroundColor: SamaSagnsePalette.ebony,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: serifFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: SamaSagnsePalette.ebony,
          letterSpacing: 0.4,
        ),
      ),

      // Cartes produits : Blanc Pur #FFFFFF, coins arrondis 10px, filet Sable #E5E0D8
      cardTheme: CardThemeData(
        color: SamaSagnsePalette.pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(
            color: SamaSagnsePalette.sandBorder,
            width: 1,
          ),
        ),
      ),

      // Boutons d'action principaux ("Ajouter au panier", "Payer avec PayDunya")
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SamaSagnsePalette.ebony,
          foregroundColor: SamaSagnsePalette.pureWhite,
          disabledBackgroundColor: SamaSagnsePalette.sandBorder,
          disabledForegroundColor: SamaSagnsePalette.taupeGrey,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontFamily: sansFontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SamaSagnsePalette.ebony,
          side: const BorderSide(color: SamaSagnsePalette.sandBorder, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),

      // Champs de saisie (Panier, Adresse & Téléphone Sénégal)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SamaSagnsePalette.pureWhite,
        hintStyle: const TextStyle(color: SamaSagnsePalette.taupeGrey),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: SamaSagnsePalette.sandBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: SamaSagnsePalette.ebony, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: SamaSagnsePalette.statusDanger),
        ),
      ),

      // Bottom Navigation Material 3 à 4 onglets : Accueil, Catalogue, Panier, Commandes
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: SamaSagnsePalette.pureWhite,
        surfaceTintColor: Colors.transparent,
        indicatorColor: SamaSagnsePalette.satinGold.withValues(alpha: 0.16),
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(
              color: SamaSagnsePalette.satinGold,
              size: 23,
            );
          }
          return const IconThemeData(
            color: SamaSagnsePalette.taupeGrey,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontFamily: sansFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SamaSagnsePalette.ebony,
            );
          }
          return const TextStyle(
            fontFamily: sansFontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: SamaSagnsePalette.taupeGrey,
          );
        }),
      ),

      // Badges (Panier, Étiquette "Nouveau" en Terracotta Velours)
      badgeTheme: const BadgeThemeData(
        backgroundColor: SamaSagnsePalette.terracotta,
        textColor: SamaSagnsePalette.pureWhite,
      ),

      dividerTheme: const DividerThemeData(
        color: SamaSagnsePalette.sandBorder,
        thickness: 1,
        space: 1,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: SamaSagnsePalette.pureWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
    );
  }
}
