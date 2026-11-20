import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme.dart';
import '../providers/locale_provider.dart';

/// English is the only language that can be selected. The Bemba, Nyanja,
/// Tonga, and Lozi catalogues stay in the repo, but choosing them crashes
/// Material localizations, so they are hidden.
class LanguagePickerScreen extends ConsumerWidget {
  const LanguagePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: VoyaTheme.surface,
      appBar: AppBar(title: const Text('Language')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'English',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Voya is in English for now. Ichibemba, Chinyanja, Chitonga, and Silozi will be added when the app can show them safely.',
                style: TextStyle(fontSize: 15, color: VoyaTheme.textSecondary),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () async {
                    await ref
                        .read(localeProvider.notifier)
                        .setLocale(const Locale('en'));
                    if (context.mounted) context.go('/');
                  },
                  child: const Text('Continue in English'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
