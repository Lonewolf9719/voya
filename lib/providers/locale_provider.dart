import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kLocaleKey = 'selected_locale';
const _kHasPickedLanguage = 'has_picked_language';

class LocaleNotifier extends AsyncNotifier<Locale?> {
  @override
  Future<Locale?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final tag = prefs.getString(_kLocaleKey);
    return tag != null ? Locale(tag) : null;
  }

  Future<void> setLocale(Locale locale) async {
    // Update state immediately so UI responds without waiting for disk.
    state = AsyncData(locale);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocaleKey, locale.languageCode);
    await prefs.setBool(_kHasPickedLanguage, true);
  }
}

final localeProvider = AsyncNotifierProvider<LocaleNotifier, Locale?>(
  LocaleNotifier.new,
);

/// Called by the router redirect to determine whether to show the
/// first-launch language picker.
Future<bool> hasPickedLanguage() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_kHasPickedLanguage) ?? false;
}
