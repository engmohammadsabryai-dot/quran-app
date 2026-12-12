import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Where every recitation, text and image inside the app comes from, plus the
/// privacy statement the store listing points at.
class SourcesView extends StatelessWidget {
  const SourcesView({super.key});

  static const String contactEmail = 'eng.mohammad.sabry2015@gmail.com';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'المصادر والخصوصية',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: const [
            _SourceCard(
              title: 'التلاوة',
              rows: <_SourceRow>[
                _SourceRow(
                  'المنشاوي — المصحف المعلّم (ترديد الأطفال)',
                  'everyayah.com آية بآية، و mp3quran.net سورة كاملة',
                ),
                _SourceRow(
                  'الحصري — مرتل',
                  'everyayah.com آية بآية، و mp3quran.net سورة كاملة',
                ),
                _SourceRow(
                  'روابط صوت إضافية',
                  'Quran Foundation (api.quran.com) — التلاوات من مصادرها، '
                      'والحقوق لأصحابها.',
                ),
              ],
            ),
            _SourceCard(
              title: 'نص المصحف',
              rows: <_SourceRow>[
                _SourceRow(
                  'مصحف المدينة (KFGQPC) — رواية حفص',
                  'نص عثماني، ٦٢٣٦ آية',
                ),
                _SourceRow(
                  'بيانات السور والأجزاء',
                  'مشروع Tanzil — رخصة CC-BY 3.0، tanzil.net',
                ),
              ],
            ),
            _SourceCard(
              title: 'التجويد الملوّن',
              rows: <_SourceRow>[
                _SourceRow(
                  'Quran Foundation (quran.com)',
                  'ترميز التجويد uthmani_tajweed',
                ),
              ],
            ),
            _SourceCard(
              title: 'صور صفحات المصحف',
              rows: <_SourceRow>[
                _SourceRow(
                  'مصحف المدينة — النسخة الرقمية ١٤٤١، ٦٠٤ صفحة',
                  'مجمع الملك فهد لطباعة المصحف الشريف، مضغوطة داخل التطبيق',
                ),
              ],
            ),
            _SourceCard(
              title: 'التفسير',
              rows: <_SourceRow>[
                _SourceRow(
                  'تفسير القرآن العظيم — الحافظ ابن كثير (ت ٧٧٤هـ / ١٣٧٣م)',
                  'النص من ويكي مصدر (ar.wikisource.org) — رخصة CC BY-SA 4.0، '
                      'مدمج داخل التطبيق ويعمل أوفلاين، ومغطّي لكل آيات '
                      'المصحف، بعد تنظيف ترميز الويكي وتقسيم النص حسب الآيات. '
                      'المصدر بيجمّع تفسير بعض الآيات في فقرة واحدة، '
                      'فالتعليق بيظهر كامل ومكتوب فوقه إنه بيغطي آيات '
                      'متجاورة.',
                ),
                _SourceRow(
                  'تيسير الكريم الرحمن — عبد الرحمن بن ناصر السعدي '
                      '(ت ١٣٧٦هـ / ١٩٥٦م)',
                  'ملك عام: انتهت مدة الحماية بعد ٥٠ سنة من وفاة المؤلف '
                      '(٢٠٠٦). النص مجرّد من حواشي التحقيق وترقيم الطبعة.',
                ),
              ],
            ),
            _SourceCard(
              title: 'الخصوصية',
              rows: <_SourceRow>[
                _SourceRow(
                  'مفيش جمع بيانات',
                  'التقدّم والتسجيلات بتتخزن على الجهاز بس، ومفيش حساب ولا تتبّع ولا إعلانات.',
                ),
                _SourceRow(
                  'الأذونات المستخدمة',
                  'الإنترنت (تحميل التلاوة) • تشغيل الصوت في الخلفية • الإشعارات • الميكروفون (تسجيل التسميع على الجهاز فقط).',
                ),
                _SourceRow('للتواصل', contactEmail),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'كل النصوص والتلاوات والصور من مصادر عامة موثّقة، ومفيش أي محتوى مولّد.',
              style: TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  final String title;
  final List<_SourceRow> rows;
  const _SourceCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6DCC2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: AdultColors.primaryGreen,
          ),
        ),
        const SizedBox(height: 6),
        for (final row in rows) row,
      ],
    ),
  );
}

class _SourceRow extends StatelessWidget {
  final String name;
  final String detail;
  const _SourceRow(this.name, this.detail);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Color(0xFF14201A),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
        ),
      ],
    ),
  );
}
