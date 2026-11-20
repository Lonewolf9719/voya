import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme.dart';
import '../l10n/app_localizations.dart';
import '../providers/locale_provider.dart';

class LanguagePickerScreen extends ConsumerStatefulWidget {
  const LanguagePickerScreen({super.key});

  @override
  ConsumerState<LanguagePickerScreen> createState() =>
      _LanguagePickerScreenState();
}

class _LanguagePickerScreenState extends ConsumerState<LanguagePickerScreen> {
  Locale? _selected;

  static const _languages = [
    _Language(locale: Locale('en'), native: 'English', region: 'Universal'),
    _Language(
        locale: Locale('bem'),
        native: 'Ichibemba',
        region: 'Northern · Copperbelt'),
    _Language(
        locale: Locale('ny'),
        native: 'Chinyanja',
        region: 'Lusaka · Eastern'),
    _Language(
        locale: Locale('toi'), native: 'Chitonga', region: 'Southern'),
    _Language(
        locale: Locale('loz'), native: 'Silozi', region: 'Western'),
  ];

  @override
  void initState() {
    super.initState();
    // Pre-select whatever locale is already active (on re-entry from Settings).
    final current = ref.read(localeProvider).valueOrNull;
    _selected = current ?? const Locale('en');
  }

  Future<void> _confirm() async {
    if (_selected == null) return;
    await ref.read(localeProvider.notifier).setLocale(_selected!);
    if (!mounted) return;
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: VoyaTheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              // Branding mark
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: VoyaTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.language_rounded,
                    color: VoyaTheme.primary, size: 28),
              ),
              const SizedBox(height: 28),
              Text(
                l10n.chooseLanguage,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: VoyaTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.languageSubtitle,
                style: const TextStyle(
                    fontSize: 15, color: VoyaTheme.textSecondary),
              ),
              const SizedBox(height: 36),
              Expanded(
                child: ListView.separated(
                  itemCount: _languages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final lang = _languages[i];
                    final isSelected =
                        _selected?.languageCode == lang.locale.languageCode;
                    return _LanguageTile(
                      language: lang,
                      selected: isSelected,
                      onTap: () => setState(() => _selected = lang.locale),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _selected == null ? null : _confirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VoyaTheme.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: VoyaTheme.divider,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: Text(
                    l10n.getStarted,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _Language {
  final Locale locale;
  final String native;
  final String region;
  const _Language(
      {required this.locale, required this.native, required this.region});
}

class _LanguageTile extends StatelessWidget {
  final _Language language;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageTile({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        padding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? VoyaTheme.primary.withValues(alpha: 0.07)
              : VoyaTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? VoyaTheme.primary : VoyaTheme.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    language.native,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? VoyaTheme.primary
                          : VoyaTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    language.region,
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 24,
              height: 24,
              decoration: selected
                  ? const BoxDecoration(
                      color: VoyaTheme.primary,
                      shape: BoxShape.circle,
                    )
                  : BoxDecoration(
                      shape: BoxShape.circle,
                      border:
                          Border.all(color: VoyaTheme.divider, width: 2),
                    ),
              child: selected
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
