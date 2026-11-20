import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voya/core/locale_policy.dart';

void main() {
  test('saved non-English locales resolve to English', () {
    const codes = ['bem', 'ny', 'toi', 'loz', 'fr', 'en'];
    for (final code in codes) {
      expect(resolveAppLocale(Locale(code)).languageCode, 'en');
    }
    expect(resolveAppLocale(null).languageCode, 'en');
    expect(isEnglishTag('bem'), isFalse);
    expect(isEnglishTag('en'), isTrue);
    expect(isEnglishTag(null), isTrue);
  });
}
