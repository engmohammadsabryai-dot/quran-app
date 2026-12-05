import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/datasources/local/quran_text_data.dart';
import '../../../blocs/audio/audio_cubit.dart';

class QuranSearchDialog extends StatefulWidget {
  final void Function(int surahNumber, int ayahNumber, int pageNumber)
  onSelectVerse;

  const QuranSearchDialog({super.key, required this.onSelectVerse});

  static Future<void> show(
    BuildContext context, {
    required void Function(int surahNumber, int ayahNumber, int pageNumber)
    onSelectVerse,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => QuranSearchDialog(onSelectVerse: onSelectVerse),
    );
  }

  @override
  State<QuranSearchDialog> createState() => _QuranSearchDialogState();
}

class _QuranSearchDialogState extends State<QuranSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<QuranSearchResult> _results = [];
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query.length < 2) {
      if (mounted) {
        setState(() {
          _results = [];
          _hasSearched = query.isNotEmpty;
        });
      }
      return;
    }
    final searchMatches = QuranTextData.searchQuran(query, limit: 60);
    if (mounted) {
      setState(() {
        _results = searchMatches;
        _hasSearched = true;
      });
    }
  }

  void _setQuery(String query) {
    _searchController.text = query;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: query.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isKeyboardOpen = media.viewInsets.bottom > 0;

    return Container(
      height: media.size.height * (isKeyboardOpen ? 0.90 : 0.85),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: AdultColors.primaryGreen,
                        size: 24,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'البحث في القرآن الكريم',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontFamilyFallback: ['NotoEmoji'],
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AdultColors.primaryGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText:
                    'ابحث بالكلمة أو جزء الآية (مثال: نزلنا الذكر، الكرسي)...',
                hintStyle: TextStyle(
                  fontFamily: 'Cairo',
                  fontFamilyFallback: const ['NotoEmoji'],
                  fontSize: 13,
                  color: Colors.grey.shade500,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  color: AdultColors.primaryGreen,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AdultColors.goldAccent,
                    width: 1.6,
                  ),
                ),
              ),
            ),
          ),

          // Quick Suggestion Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Text(
                  'بحث سريع:',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontFamilyFallback: const ['NotoEmoji'],
                    fontSize: 11.5,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(width: 8),
                _buildQuickChip('نزلنا الذكر', 'نزلنا الذكر'),
                _buildQuickChip('الله نور السماوات', 'الله نور السماوات'),
                _buildQuickChip('ألا بذكر الله', 'ألا بذكر الله'),
                _buildQuickChip('اهدنا الصراط', 'اهدنا الصراط'),
                _buildQuickChip('الكوثر', 'الكوثر'),
                _buildQuickChip('الحمد لله', 'الحمد لله'),
              ],
            ),
          ),

          // Status & Count bar
          if (_hasSearched)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Row(
                children: [
                  Text(
                    _results.isEmpty
                        ? 'لم يتم العثور على نتائج للبحث'
                        : 'تم العثور على ${_results.length} موضع في القرآن الكريم',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontFamilyFallback: const ['NotoEmoji'],
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _results.isEmpty
                          ? Colors.red.shade700
                          : AdultColors.primaryGreen,
                    ),
                  ),
                ],
              ),
            ),

          const Divider(height: 12),

          // Search Results List
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _hasSearched
                                ? Icons.search_off_rounded
                                : Icons.menu_book_rounded,
                            size: 56,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _hasSearched
                                ? 'لا توجد آيات مطابقة لكلمة البحث.\nجرّب كلمة أخرى أو تأكد من صحة الحروف.'
                                : 'اكتب أي كلمة أو آية للبحث السريع في المصحف الشريف بالرسم العثماني والإملائي.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontFamilyFallback: const ['NotoEmoji'],
                              fontSize: 13,
                              color: Colors.grey.shade600,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final item = _results[index];
                      return _buildResultCard(context, item);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(String label, String query) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ActionChip(
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontFamilyFallback: ['NotoEmoji'],
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFFF1F5F9),
        side: const BorderSide(color: Color(0xFFCBD5E1)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => _setQuery(query),
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, QuranSearchResult item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AdultColors.goldAccent.withValues(alpha: 0.3)),
      ),
      color: const Color(0xFFFCFDFD),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top info: Surah & Ayah metadata
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AdultColors.primaryGreen,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'سورة ${item.surahArabicName} • آية ${QuranTextData.toArabicDigits(item.ayahNumber)}',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontFamilyFallback: ['NotoEmoji'],
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AdultColors.goldAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ص ${QuranTextData.toArabicDigits(item.pageNumber)}',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontFamilyFallback: ['NotoEmoji'],
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AdultColors.primaryGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'جزء ${QuranTextData.toArabicDigits(item.juzNumber)} • ربع ${QuranTextData.toArabicDigits(item.rubNumber)}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontFamilyFallback: const ['NotoEmoji'],
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Uthmanic Verse Text
            Text(
              '${item.uthmanicText} ﴿${QuranTextData.toArabicDigits(item.ayahNumber)}﴾',
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 19,
                height: 1.8,
                color: Color(0xFF1E293B),
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 8),

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Listen & Repeat
                OutlinedButton.icon(
                  onPressed: () {
                    final surahInfo = AppConstants.getSurah(item.surahNumber);
                    final audio = context.read<AudioCubit>();
                    if (audio.state.reciter.riwayahId != 'hafs') {
                      audio.setRepetitionSettings(
                        reciter: AppConstants.getRecitersForRiwayah(
                          'hafs',
                        ).first,
                      );
                    }
                    context.read<AudioCubit>().playAyahRange(
                      surahNumber: item.surahNumber,
                      surahArabicName: surahInfo.nameArabic,
                      fromAyah: item.ayahNumber,
                      toAyah: item.ayahNumber,
                      startAyah: item.ayahNumber,
                      autoPlay: true,
                    );
                    Navigator.of(context).pop();
                    widget.onSelectVerse(
                      item.surahNumber,
                      item.ayahNumber,
                      item.pageNumber,
                    );
                  },
                  icon: const Icon(Icons.play_circle_outline, size: 16),
                  label: const Text(
                    'تلاوة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontFamilyFallback: ['NotoEmoji'],
                      fontSize: 11.5,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AdultColors.primaryGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // View in Mushaf
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onSelectVerse(
                      item.surahNumber,
                      item.ayahNumber,
                      item.pageNumber,
                    );
                  },
                  icon: const Icon(Icons.auto_stories_rounded, size: 16),
                  label: const Text(
                    'عرض بالمصحف',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontFamilyFallback: ['NotoEmoji'],
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AdultColors.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
