/// The public link for one ayah. quran.com opens it for anyone, in the browser
/// or the app, so a shared verse needs nothing installed.
String ayahLink(int surahNumber, int ayahNumber) =>
    'https://quran.com/$surahNumber/$ayahNumber';

/// What a copied or shared ayah carries: the verse, where it is, and its link.
String ayahSharePayload({
  required int surahNumber,
  required String surahName,
  required int ayahNumber,
  required String ayahText,
}) {
  final verse = ayahText.trim();
  return '$verse\n\n﴿$surahName: $ayahNumber﴾\n'
      '${ayahLink(surahNumber, ayahNumber)}';
}
