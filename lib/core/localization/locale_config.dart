import 'package:flutter/widgets.dart';

/// Centralized locale configuration.
///
/// Version 1 ships with English (LTR) only. Layout code uses directional
/// APIs (`EdgeInsetsDirectional`, `AlignmentDirectional`, etc.) so adding
/// `Locale('ar')` in Phase 6 enables full RTL layout automatically.
final class LocaleConfig {
  LocaleConfig._();

  static const Locale defaultLocale = Locale('en');

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    // Phase 6: uncomment when Arabic ARB translations are implemented.
    // Locale('ar'),
  ];
}
