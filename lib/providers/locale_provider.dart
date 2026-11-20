import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/locale_policy.dart';

const _kLocaleKey = 'selected_locale';
const _kHasPickedLanguage = 'has_picked_language';

class LocaleNotifier extends AsyncNotifier<Locale?> {
  @override
  Future<Locale?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final tag = prefs.getString(_kLocaleKey);
    if (!isEnglishTag(tag)) {
      await prefs.setString(_kLocaleKey, 'en');
    }
    return resolveAppLocale(tag == null ? null : Locale(tag));
  }

  Future<void> setLocale(Locale locale) async {
    state = const AsyncData(Locale('en'));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocaleKey, 'en');
    await prefs.setBool(_kHasPickedLanguage, true);
  }
}

final localeProvider = AsyncNotifierProvider<LocaleNotifier, Locale?>(
  LocaleNotifier.new,
);

/// Kept so older call sites compile. The language picker is no longer a gate.
Future<bool> hasPickedLanguage() async => true;
