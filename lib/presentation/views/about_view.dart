import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';

/// «عن التطبيق»: مين اللي عمل التطبيق، ولينك موقعه.
///
/// اللينك بيتفتح في المتصفح الخارجي مش جوه التطبيق، عشان التطبيق يفضل
/// تطبيقًا حقيقيًا ومش عارض صفحة ويب.
class AboutView extends StatelessWidget {
  const AboutView({super.key});

  static const String developerName = 'المهندس محمد صبري';
  static const String siteLabel = 'myenghome.com';
  static final Uri developerSite = Uri.parse('https://myenghome.com');

  Future<void> _openSite(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        developerSite,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('مش قادر أفتح المتصفح. الموقع: $siteLabel')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AdultColors.parchmentBackground,
    appBar: AppBar(
      backgroundColor: AdultColors.parchmentBackground,
      elevation: 0,
      foregroundColor: AdultColors.primaryGreen,
      title: const Text(
        'عن التطبيق',
        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
      ),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6DCC2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مصحف الحفظ والورد',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AdultColors.primaryGreen,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'تطبيق لحفظ القرآن الكريم وتلاوته، بيشتغل على الجهاز من غير '
                  'حساب ولا تتبّع، وفيه قسم للأطفال وقسم للكبار.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
                ),
                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 18),
                const Text(
                  'التطوير',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AdultColors.primaryGreen,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  developerName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF14201A),
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _openSite(context),
                  icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                  label: const Text(siteLabel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AdultColors.primaryGreen,
                    side: const BorderSide(color: Color(0xFFE6DCC2)),
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
