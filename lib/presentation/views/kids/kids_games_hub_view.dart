import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The two practice games, reachable from the kids home.
class KidsGamesHubView extends StatelessWidget {
  const KidsGamesHubView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'الألعاب',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            _GameCard(
              icon: Icons.bubble_chart_rounded,
              title: 'فقاعات الحروف',
              subtitle: 'اضغط الفقاعات اللي فيها حروف الآية',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LetterBubbleGameView(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _GameCard(
              icon: Icons.extension_rounded,
              title: 'وصّل الكلمة',
              subtitle: 'وصّل كلمة من الآية بمعناها',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WordMatchGameView(),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'النجوم بتتجمع من التحفيظ، والحديقة بتتفتح بالنجوم.',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _GameCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE6DCC2)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AdultColors.primaryGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AdultColors.primaryGreen),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF6B7A71),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.play_arrow_rounded, color: AdultColors.goldAccent),
          ],
        ),
      ),
    ),
  );
}

/// Tap the bubbles that carry a letter of the first ayah.
class LetterBubbleGameView extends StatefulWidget {
  const LetterBubbleGameView({super.key});

  @override
  State<LetterBubbleGameView> createState() => _LetterBubbleGameViewState();
}

class _LetterBubbleGameViewState extends State<LetterBubbleGameView> {
  static const List<String> _letters = <String>[
    'عَ', 'مَّ', 'يَ', 'تَ', 'سَ', 'ا', 'ءَ', 'لُ', 'و', 'نَ',
  ];
  static const Set<String> _targets = <String>{'عَ', 'مَّ'};

  final Set<int> _popped = <int>{};
  int _score = 0;

  bool get _done => _popped.length == _letters.length;

  void _pop(int index) {
    if (_popped.contains(index)) return;
    setState(() {
      _popped.add(index);
      if (_targets.contains(_letters[index])) _score += 1;
    });
  }

  void _reset() {
    setState(() {
      _popped.clear();
      _score = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'فقاعات الحروف',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        actions: [
          IconButton(
            onPressed: _reset,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'من جديد',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'اضغط الفقاعات اللي فيها حروف «عَمَّ». النقاط: $_score',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF6FF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFCFE6F5)),
                  ),
                  child: GridView.count(
                    crossAxisCount: 3,
                    padding: const EdgeInsets.all(12),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (var i = 0; i < _letters.length; i++)
                        GestureDetector(
                          onTap: () => _pop(i),
                          child: AnimatedOpacity(
                            opacity: _popped.contains(i) ? 0.15 : 1,
                            duration: const Duration(milliseconds: 150),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: <Color>[
                                    Colors.white,
                                    Color(0xFFA9DCF7),
                                  ],
                                ),
                              ),
                              child: Text(
                                _letters[i],
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F3D57),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_done)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'خلصت اللعبة! $_score نقطة',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AdultColors.primaryGreen,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Match a word from the ayah to its meaning.
class WordMatchGameView extends StatefulWidget {
  const WordMatchGameView({super.key});

  @override
  State<WordMatchGameView> createState() => _WordMatchGameViewState();
}

class _WordMatchGameViewState extends State<WordMatchGameView> {
  static const List<List<String>> _pairs = <List<String>>[
    <String>['مِهَادًا', 'فراشًا ممهّدًا'],
    <String>['أَوْتَادًا', 'مثبِّتات للأرض'],
    <String>['أَزْوَاجًا', 'أصنافًا'],
  ];

  final Set<String> _matched = <String>{};
  String? _picked;

  void _choose(String word) {
    if (_matched.contains(word)) return;
    if (_picked == null) {
      setState(() => _picked = word);
      return;
    }
    if (_picked == word) {
      setState(() {
        _matched.add(word);
        _picked = null;
      });
    } else {
      setState(() => _picked = word);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'وصّل الكلمة',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              const Text(
                'اضغط الكلمة بعدين اضغط معناها.',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          for (final pair in _pairs)
                            _MatchTile(
                              text: pair[0],
                              selected: _picked == pair[0],
                              done: _matched.contains(pair[0]),
                              onTap: () => _choose(pair[0]),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: [
                          for (final pair in _pairs.reversed)
                            _MatchTile(
                              text: pair[1],
                              selected: false,
                              done: _matched.contains(pair[0]),
                              onTap: () => _choose(pair[0]),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_matched.length == _pairs.length)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'وصّلت كل الكلمات',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  final String text;
  final bool selected;
  final bool done;
  final VoidCallback onTap;
  const _MatchTile({
    required this.text,
    required this.selected,
    required this.done,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: done
          ? const Color(0xFF38B000).withValues(alpha: 0.14)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? const Color(0xFF7B2CBF)
                  : done
                      ? const Color(0xFF38B000)
                      : const Color(0xFFE6DCC2),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF14201A),
            ),
          ),
        ),
      ),
    ),
  );
}
