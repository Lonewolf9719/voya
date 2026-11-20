import 'package:flutter/widgets.dart';

/// The app ships in English until Bemba, Nyanja, Tonga, and Lozi have
/// Material/Cupertino localizations. Saved tags for those languages are
/// mapped back to English so an existing install cannot crash on launch.
Locale resolveAppLocale(Locale? saved) => const Locale('en');

bool isEnglishTag(String? tag) => tag == null || tag == 'en';
