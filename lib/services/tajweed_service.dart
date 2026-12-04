import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'database_service.dart';

/// All 17 Riwayat Hafs Tajweed rule classes present in the Quranic Tajweed dataset.
enum TajweedRuleType {
  maddaNecessary('madda_necessary'),
  maddaObligatory('madda_obligatory'),
  maddaPermissible('madda_permissible'),
  maddaNormal('madda_normal'),
  ghunnah('ghunnah'),
  ikhafa('ikhafa'),
  ikhafaShafawi('ikhafa_shafawi'),
  idghamGhunnah('idgham_ghunnah'),
  idghamWithoutGhunnah('idgham_wo_ghunnah'),
  idghamShafawi('idgham_shafawi'),
  idghamMutajanisayn('idgham_mutajanisayn'),
  idghamMutaqaribayn('idgham_mutaqaribayn'),
  iqlab('iqlab'),
  qalaqah('qalaqah'),
  hamWasl('ham_wasl'),
  laamShamsiyah('laam_shamsiyah'),
  silent('slnt');

  final String className;
  const TajweedRuleType(this.className);

  static TajweedRuleType? fromClassName(String raw) {
    final cleaned = raw.trim().replaceAll('"', '').replaceAll("'", '');
    for (final v in values) {
      if (v.className == cleaned) return v;
    }
    return null;
  }

  /// Standard Dar Al-Ma'rifah / Madinah Tajweed color adapted for Light & AMOLED Dark themes.
  Color color({required bool isDark}) {
    return switch (this) {
      TajweedRuleType.maddaNecessary =>
        isDark ? const Color(0xFFFF5252) : const Color(0xFFB71C1C),
      TajweedRuleType.maddaObligatory =>
        isDark ? const Color(0xFFFF6E6E) : const Color(0xFFD32F2F),
      TajweedRuleType.maddaPermissible =>
        isDark ? const Color(0xFFFFB74D) : const Color(0xFFD96B00),
      TajweedRuleType.maddaNormal =>
        isDark ? const Color(0xFFFFCC80) : const Color(0xFFC47A16),
      TajweedRuleType.ghunnah =>
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF1B8A4B),
      TajweedRuleType.ikhafa || TajweedRuleType.ikhafaShafawi =>
        isDark ? const Color(0xFF34D399) : const Color(0xFF157A54),
      TajweedRuleType.iqlab =>
        isDark ? const Color(0xFF2DD4BF) : const Color(0xFF00796B),
      TajweedRuleType.qalaqah =>
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF1565C0),
      TajweedRuleType.idghamGhunnah ||
      TajweedRuleType.idghamWithoutGhunnah ||
      TajweedRuleType.idghamShafawi ||
      TajweedRuleType.idghamMutajanisayn ||
      TajweedRuleType.idghamMutaqaribayn =>
        isDark ? const Color(0xFFC084FC) : const Color(0xFF7B1FA2),
      TajweedRuleType.hamWasl ||
      TajweedRuleType.laamShamsiyah ||
      TajweedRuleType.silent =>
        isDark ? const Color(0xFF8C8C8C) : const Color(0xFF8A8A8A),
    };
  }

  /// Localized rule title (Arabic / English / Urdu).
  String get title => switch (this) {
    TajweedRuleType.maddaNecessary => tr(
      'المد اللازم (٦ حركات)',
      'Necessary Madd (6 Harakat)',
      'مدِ لازم (٦ حرکات)',
    ),
    TajweedRuleType.maddaObligatory => tr(
      'المد الواجب المتصل (٤–٥ حركات)',
      'Obligatory Madd (4–5 Harakat)',
      'مدِ واجب متصل (٤–٥ حرکات)',
    ),
    TajweedRuleType.maddaPermissible => tr(
      'المد الجائز (٢ أو ٤ أو ٦ حركات)',
      'Permissible Madd (2, 4, or 6 Harakat)',
      'مدِ جائز (٢، ٤ یا ٦ حرکات)',
    ),
    TajweedRuleType.maddaNormal => tr(
      'المد الطبيعي (حركتان)',
      'Natural Madd (2 Harakat)',
      'مدِ اصلی / طبیعی (٢ حرکات)',
    ),
    TajweedRuleType.ghunnah => tr(
      'الغنة (حركتان)',
      'Ghunnah — Nasalization (2 Harakat)',
      'غنہ (٢ حرکات)',
    ),
    TajweedRuleType.ikhafa => tr(
      'الإخفاء الحقيقي',
      'Ikhfa (Concealment with Ghunnah)',
      'اخفاءِ حقیقی',
    ),
    TajweedRuleType.ikhafaShafawi => tr(
      'الإخفاء الشفوي',
      'Ikhfa Shafawi (Labial Concealment)',
      'اخفاءِ شفوی',
    ),
    TajweedRuleType.idghamGhunnah => tr(
      'الإدغام بغنة',
      'Idgham with Ghunnah (Merging)',
      'ادغام مع الغنہ',
    ),
    TajweedRuleType.idghamWithoutGhunnah => tr(
      'الإدغام بغير غنة',
      'Idgham without Ghunnah',
      'ادغام بلا غنہ',
    ),
    TajweedRuleType.idghamShafawi => tr(
      'الإدغام الشفوي (المثلين)',
      'Idgham Shafawi (Labial Merging)',
      'ادغامِ شفوی',
    ),
    TajweedRuleType.idghamMutajanisayn => tr(
      'إدغام المتجانسين',
      'Idgham Mutajanisayn (Homorganic)',
      'ادغامِ متجانسین',
    ),
    TajweedRuleType.idghamMutaqaribayn => tr(
      'إدغام المتقاربين',
      'Idgham Mutaqaribayn (Close Articulation)',
      'ادغامِ متقاربین',
    ),
    TajweedRuleType.iqlab => tr(
      'الإقلاب (قلب النون ميماً مخفاة)',
      'Iqlab (Conversion to Nasal Meem)',
      'اقلاب',
    ),
    TajweedRuleType.qalaqah => tr(
      'القلقلة',
      'Qalqalah (Echoing Bounce)',
      'قلقلہ',
    ),
    TajweedRuleType.hamWasl => tr(
      'همزة الوصل',
      'Hamzat al-Wasl (Connecting Hamzah)',
      'ہمزۃ الوصل',
    ),
    TajweedRuleType.laamShamsiyah => tr(
      'اللام الشمسية',
      'Lam Shamsiyyah (Assimilated Lam)',
      'لامِ شمسیہ',
    ),
    TajweedRuleType.silent => tr(
      'حرف ساكن غير منطوق (صامت)',
      'Silent Letter (Not Pronounced)',
      'ساکن / غیر ملفوظ حرف',
    ),
  };

  /// Practical pronunciation guidance in AR / EN / UR.
  String get explanation => switch (this) {
    TajweedRuleType.maddaNecessary => tr(
      'يُمدّ الصوت بمقدار ٦ حركات لزوماً لوقوع سكون أصلي (أو شدة) بعد حرف المد.',
      'Elongate the vowel strictly for 6 counts (harakat) because a permanent sukoon or shaddah follows the madd letter.',
      'حرفِ مد کے بعد اصلی سکون یا تشدید آنے کی وجہ سے ٦ حرکات کے برابر لمبا کھینچ کر پڑھیں۔',
    ),
    TajweedRuleType.maddaObligatory => tr(
      'يُمدّ بمقدار ٤ أو ٥ حركات لوقوع الهمزة بعد حرف المد في الكلمة نفسها.',
      'Elongate for 4 to 5 counts because a hamzah follows the madd letter within the same word.',
      'ایک ہی کلمے میں حرفِ مد کے بعد ہمزہ آنے کی وجہ سے ٤ یا ٥ حرکات تک کھینچ کر پڑھیں۔',
    ),
    TajweedRuleType.maddaPermissible => tr(
      'يجوز مده بمقدار ٢ أو ٤ أو ٦ حركات (مد منفصل بين كلمتين، أو مد عارض للسكون عند الوقف).',
      'May be elongated for 2, 4, or 6 counts (separated madd across two words, or temporary madd when stopping).',
      '٢، ٤ یا ٦ حرکات تک کھینچنا جائز ہے (مدِ منفصل یا وقف کی صورت میں مدِ عارض للسکون)۔',
    ),
    TajweedRuleType.maddaNormal => tr(
      'مد أصلي طبيعي يُمد بمقدار حركتين فقط دون زيادة أو نقصان.',
      'Natural vowel elongation held cleanly for exactly 2 counts.',
      'اصلی مد ہے، اسے ٹھیک ٢ حرکات کے برابر کھینچ کر پڑھیں۔',
    ),
    TajweedRuleType.ghunnah => tr(
      'صوت أغنّ يخرج من الخيشوم على النون والميم المشددتين بمقدار حركتين.',
      'Hold a resonant nasal sound from the nasal passage for 2 counts on a doubled Noon (نّ) or Meem (مّ).',
      'نون مشدد (نّ) یا میم مشدد (مّ) پر ناک کے بانسے سے ٢ حرکات کے برابر غنہ کریں۔',
    ),
    TajweedRuleType.ikhafa => tr(
      'تُخفى النون الساكنة أو التنوين بحالة متوسطة بين الإظهار والإدغام مع غنة بمقدار حركتين.',
      'Softly conceal the Noon Sakinah or Tanween between clear pronunciation and merging, with a 2-count nasal Ghunnah.',
      'نون ساکن یا تنوین کو اظہار اور ادغام کے درمیان ٢ حرکات غنہ کے ساتھ چھپا کر پڑھیں۔',
    ),
    TajweedRuleType.ikhafaShafawi => tr(
      'تُخفى الميم الساكنة عند لقائها بحرف الباء مع غنة لطيفة بمقدار حركتين.',
      'Lightly conceal the Meem Sakinah before the letter Baa (ب) with a 2-count nasal Ghunnah.',
      'میم ساکن کے بعد حرفِ با (ب) آنے پر ٢ حرکات غنہ کے ساتھ ہلکا اخفاء کریں۔',
    ),
    TajweedRuleType.idghamGhunnah => tr(
      'تُدغم النون الساكنة أو التنوين في أحد حروف (ينمو) إدغاماً مصحوباً بغنة بمقدار حركتين.',
      'Merge Noon Sakinah or Tanween smoothly into (ي ن م و) accompanied by a 2-count nasal Ghunnah.',
      'نون ساکن یا تنوین کو حروفِ یرملون میں سے (ی، ن، م، و) میں ٢ حرکات غنہ کے ساتھ ملا کر پڑھیں۔',
    ),
    TajweedRuleType.idghamWithoutGhunnah => tr(
      'تُدغم النون الساكنة أو التنوين في اللام أو الراء إدغاماً كاملاً بدون غنة.',
      'Completely merge Noon Sakinah or Tanween into Lam (ل) or Raa (ر) cleanly without nasalization.',
      'نون ساکن یا تنوین کو لام (ل) یا را (ر) میں بغیر غنہ کے مکمل طور پر ملا کر پڑھیں۔',
    ),
    TajweedRuleType.idghamShafawi => tr(
      'تُدغم الميم الساكنة في ميم متحركة بعدها لتصبحا ميماً مشددة بغنة بمقدار حركتين.',
      'Merge Meem Sakinah into a following Meem to form one doubled Meem with a 2-count Ghunnah.',
      'میم ساکن کو اگلے متحرک میم میں ملا کر تشدید اور ٢ حرکات غنہ کے ساتھ پڑھیں۔',
    ),
    TajweedRuleType.idghamMutajanisayn => tr(
      'يُدغم الحرف الأول الساكن في الحرف الثاني المتفق معه في المخرج والمختلف في الصفة.',
      'Merge the first silent letter into the second letter that shares the exact same articulation point.',
      'پہلے ساکن حرف کو دوسرے ہم مخرج حرف میں ملا کر پڑھیں۔',
    ),
    TajweedRuleType.idghamMutaqaribayn => tr(
      'يُدغم الحرف الأول الساكن في الحرف الثاني المقارب له في المخرج والصفة.',
      'Merge the first silent letter smoothly into the following letter close in articulation.',
      'پہلے ساکن حرف کو قریب المخرج اگلے حرف میں ملا کر پڑھیں۔',
    ),
    TajweedRuleType.iqlab => tr(
      'تُقلب النون الساكنة أو التنوين ميماً مخفاة عند حرف الباء مع غنة بمقدار حركتين.',
      'Convert Noon Sakinah or Tanween into a lightly concealed Meem before Baa (ب) with a 2-count Ghunnah.',
      'نون ساکن یا تنوین کے بعد حرفِ با (ب) آئے تو اسے ٢ حرکات غنہ کے ساتھ میم میں بدل کر پڑھیں۔',
    ),
    TajweedRuleType.qalaqah => tr(
      'اضطراب واهتزاز لطيف في مخرج أحد حروف (قطب جد) عند سكونه ليُسمع له نبرة واضحة.',
      'Give a crisp echoing bounce on any of the five Qalqalah letters (ق ط ب ج د) when it carries sukoon.',
      'حروفِ قلقلہ (ق ط ب ج د) ساکن ہوں تو ان کے مخرج میں ہلکی گونج / جنبش کے ساتھ ادا کریں۔',
    ),
    TajweedRuleType.hamWasl => tr(
      'تُلفظ عند البدء بالكلمة، وتسقط في النطق عند وصلها بما قبلها.',
      'Pronounced only when starting on this word; dropped silently when continuing smoothly from the previous word.',
      'کلمے کی ابتدا میں پڑھی جاتی ہے، اور پچھلے کلمے سے ملا کر پڑھنے میں ساقط ہو جاتی ہے۔',
    ),
    TajweedRuleType.laamShamsiyah => tr(
      'لام التعريف الشمسية تُكتب ولا تُنطق وتُدغم في الحرف المشدد بعدها.',
      'Written but not pronounced directly; it assimilates into the doubled sun-letter immediately after it.',
      'لکھی جاتی ہے مگر پڑھی نہیں جاتی بلکہ اگلے مشدد حرف میں مدغم ہو جاتی ہے۔',
    ),
    TajweedRuleType.silent => tr(
      'حرف مكتوب في الرسم العثماني لكنه لا يُنطق أثناء التلاوة.',
      'Written in the Uthmani script for orthography, but silent (skipped) during recitation.',
      'رسمِ عثمانی میں لکھا ہوا ہے مگر تلاوت میں پڑھا نہیں جاتا۔',
    ),
  };
}

/// A parsed segment of Tajweed-annotated Quranic text.
class TajweedSegment {
  final String text;
  final TajweedRuleType? rule;

  const TajweedSegment({required this.text, this.rule});
}

/// A single detected Tajweed occurrence inside a word or ayah.
class TajweedOccurrence {
  final TajweedRuleType rule;
  final String letters;
  final int wordNo; // 1-based word number in ayah
  final String wordPlainText;

  const TajweedOccurrence({
    required this.rule,
    required this.letters,
    required this.wordNo,
    required this.wordPlainText,
  });
}

/// Complete Tajweed analysis for a single Ayah, aligned word-by-word.
class AyahTajweedData {
  final String verseKey;
  final String rawTajweedMarkup;
  final List<TajweedSegment> ayahSegments;
  final Map<int, List<TajweedSegment>> wordSegmentsByNo; // 1-based wordNo
  final List<TajweedOccurrence> allOccurrences;

  const AyahTajweedData({
    required this.verseKey,
    required this.rawTajweedMarkup,
    required this.ayahSegments,
    required this.wordSegmentsByNo,
    required this.allOccurrences,
  });

  List<TajweedOccurrence> occurrencesForWord(int wordNo) =>
      allOccurrences.where((o) => o.wordNo == wordNo).toList(growable: false);
}

/// Legend entry grouping the standard Tajweed colors for the Settings Legend sheet.
class TajweedLegendItem {
  final TajweedRuleType representativeRule;
  final String title;
  final String subtitle;

  const TajweedLegendItem({
    required this.representativeRule,
    required this.title,
    required this.subtitle,
  });
}

/// Offline Riwayat Hafs Tajweed Service backed by `ayahs.text_tajweed` in `mushaf.db`.
class TajweedService {
  TajweedService._();
  static final TajweedService instance = TajweedService._();

  static final RegExp _tagRegex = RegExp(
    r'<tajweed\s+class=([^>\s]+)>(.*?)</tajweed>',
    dotAll: true,
  );

  final Map<String, AyahTajweedData> _cache = <String, AyahTajweedData>{};
  final Map<int, Map<String, AyahTajweedData>> _pageCache =
      <int, Map<String, AyahTajweedData>>{};

  /// Synchronously returns cached parsed Tajweed data for [pageNumber], if already loaded.
  Map<String, AyahTajweedData>? getCachedTajweedForPage(int pageNumber) =>
      _pageCache[pageNumber];

  /// Loads and parses Tajweed data for all ayahs appearing on [pageNumber].
  Future<Map<String, AyahTajweedData>> getTajweedForPage(int pageNumber) async {
    final cached = _pageCache[pageNumber];
    if (cached != null) return cached;

    final rows = await DatabaseService.instance.getTajweedVersesForPage(
      pageNumber,
    );
    final map = <String, AyahTajweedData>{};
    for (final row in rows) {
      final parsed =
          _cache[row.verseKey] ?? parseAyahMarkup(row.verseKey, row.textTajweed);
      _cache[row.verseKey] = parsed;
      map[row.verseKey] = parsed;
    }

    if (_pageCache.length > 24) {
      final keysToRemove = _pageCache.keys
          .where((k) => (k - pageNumber).abs() > 8)
          .toList(growable: false);
      for (final k in keysToRemove) {
        _pageCache.remove(k);
      }
    }
    _pageCache[pageNumber] = map;
    return map;
  }

  /// Legend items for the Color-Coded Tajweed Mode legend sheet.
  static List<TajweedLegendItem> get legendItems => [
    TajweedLegendItem(
      representativeRule: TajweedRuleType.maddaNecessary,
      title: tr(
        'المد اللازم والمد الواجب المتصل',
        'Necessary (6) & Obligatory (4–5) Madd',
        'مدِ لازم اور مدِ واجب متصل',
      ),
      subtitle: tr(
        'مدّ ٦ حركات (لازم) أو ٤–٥ حركات (واجب متصل)',
        'Elongate 6 counts (necessary) or 4–5 counts (obligatory)',
        '٦ حرکات (لازم) یا ٤–٥ حرکات (واجب)',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.maddaPermissible,
      title: tr(
        'المد الجائز والمد الطبيعي',
        'Permissible (2/4/6) & Natural (2) Madd',
        'مدِ جائز اور مدِ طبیعی',
      ),
      subtitle: tr(
        'مدّ حركتين (طبيعي) أو ٢/٤/٦ حركات (منفصل أو عارض للسكون)',
        'Elongate 2 counts (natural) or 2/4/6 counts (permissible)',
        '٢ حرکات (اصلی) یا ٢/٤/٦ حرکات (جائز)',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.ghunnah,
      title: tr(
        'الغنة والإخفاء (الحقيقي والشفوي)',
        'Ghunnah & Ikhfa (Concealment)',
        'غنہ اور اخفاء (حقیقی و شفوی)',
      ),
      subtitle: tr(
        'إخفاء أو غنة خيشومية بمقدار حركتين',
        '2-count nasalization on Ghunnah and Ikhfa letters',
        '٢ حرکات کے برابر غنہ اور اخفاء',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.idghamGhunnah,
      title: tr(
        'الإدغام (بغنة / بغير غنة / شفوي)',
        'Idgham (Merging)',
        'ادغام (مع الغنہ / بلا غنہ / شفوی)',
      ),
      subtitle: tr(
        'إدخال الحرف الساكن في الحرف التالي له',
        'Merging silent Noon/Meem or close letters into the next letter',
        'ساکن حرف کو اگلے حرف میں ملا کر پڑھنا',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.qalaqah,
      title: tr('القلقلة (قطب جد)', 'Qalqalah (Echoing Bounce)', 'قلقلہ (ق ط ب ج د)'),
      subtitle: tr(
        'نبرة اهتزاز واضحة على حروف (ق ط ب ج د) الساكنة',
        'Crisp bounce on silent ق ط ب ج د letters',
        'ساکن حروفِ قلقلہ پر ہلکی گونج',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.iqlab,
      title: tr('الإقلاب', 'Iqlab (Conversion to Meem)', 'اقلاب'),
      subtitle: tr(
        'قلب النون الساكنة أو التنوين ميماً مخفاة عند الباء',
        'Convert Noon/Tanween into nasal Meem before Baa (ب)',
        'با سے پہلے نون ساکن/تنوین کو میم میں بدلنا',
      ),
    ),
    TajweedLegendItem(
      representativeRule: TajweedRuleType.hamWasl,
      title: tr(
        'همزة الوصل واللام الشمسية والحروف الصامتة',
        'Hamzat al-Wasl, Lam Shamsiyyah & Silent Letters',
        'ہمزۃ الوصل، لامِ شمسیہ اور غیر ملفوظ حروف',
      ),
      subtitle: tr(
        'تُكتب في المصحف ولا تُنطق عند الوصل',
        'Written in Uthmani script, silent when connecting words',
        'لکھے جاتے ہیں مگر ملا کر پڑھنے میں نہیں پڑھے جاتے',
      ),
    ),
  ];

  /// Loads and parses offline Tajweed rules for [verseKey].
  Future<AyahTajweedData?> getTajweedForVerse(String verseKey) async {
    final cached = _cache[verseKey];
    if (cached != null) return cached;

    final raw = await DatabaseService.instance.getTajweedTextForVerse(verseKey);
    if (raw == null || raw.isEmpty) return null;

    final parsed = parseAyahMarkup(verseKey, raw);
    if (_cache.length > 60) {
      _cache.clear();
    }
    _cache[verseKey] = parsed;
    return parsed;
  }

  /// Parses raw `<tajweed class=...>` markup into flat [TajweedSegment]s.
  static List<TajweedSegment> parseSegments(String markup) {
    final segments = <TajweedSegment>[];
    int lastIdx = 0;
    for (final m in _tagRegex.allMatches(markup)) {
      if (m.start > lastIdx) {
        final plain = _stripStrayTags(markup.substring(lastIdx, m.start));
        if (plain.isNotEmpty) {
          segments.add(TajweedSegment(text: plain));
        }
      }
      final rule = TajweedRuleType.fromClassName(m.group(1) ?? '');
      final inner = _stripStrayTags(m.group(2) ?? '');
      if (inner.isNotEmpty) {
        segments.add(TajweedSegment(text: inner, rule: rule));
      }
      lastIdx = m.end;
    }
    if (lastIdx < markup.length) {
      final tail = _stripStrayTags(markup.substring(lastIdx));
      if (tail.isNotEmpty) {
        segments.add(TajweedSegment(text: tail));
      }
    }
    return segments;
  }

  /// Parses an ayah into segments, word-by-word segments (1-based wordNo), and occurrences.
  static AyahTajweedData parseAyahMarkup(String verseKey, String markup) {
    final flatSegments = parseSegments(markup);
    final wordSegments = <int, List<TajweedSegment>>{};
    final occurrences = <TajweedOccurrence>[];

    // Split flat segments cleanly on whitespace into 1-based words
    int currentWordNo = 1;
    var currentWordBuf = <TajweedSegment>[];

    void flushWord() {
      if (currentWordBuf.isEmpty) return;
      final plainWord = currentWordBuf.map((s) => s.text).join().trim();
      // Ignore standalone Quranic waqf/pause marks (e.g., ۖ ۗ ۘ ۙ ۚ ۛ ۜ ۩) when numbering words
      final strippedLetters = plainWord.replaceAll(
        RegExp(r'[\u06D6-\u06ED\u06DE\s]'),
        '',
      );
      if (strippedLetters.isEmpty) {
        currentWordBuf = <TajweedSegment>[];
        return;
      }
      final segsCopy = List<TajweedSegment>.unmodifiable(currentWordBuf);
      wordSegments[currentWordNo] = segsCopy;
      for (final seg in segsCopy) {
        if (seg.rule != null && seg.text.trim().isNotEmpty) {
          occurrences.add(
            TajweedOccurrence(
              rule: seg.rule!,
              letters: seg.text,
              wordNo: currentWordNo,
              wordPlainText: plainWord,
            ),
          );
        }
      }
      currentWordNo++;
      currentWordBuf = <TajweedSegment>[];
    }

    for (final seg in flatSegments) {
      final parts = seg.text.split(RegExp(r'\s+'));
      for (int i = 0; i < parts.length; i++) {
        final chunk = parts[i];
        if (chunk.isNotEmpty) {
          currentWordBuf.add(TajweedSegment(text: chunk, rule: seg.rule));
        }
        if (i < parts.length - 1) {
          flushWord();
        }
      }
    }
    flushWord();

    return AyahTajweedData(
      verseKey: verseKey,
      rawTajweedMarkup: markup,
      ayahSegments: flatSegments,
      wordSegmentsByNo: wordSegments,
      allOccurrences: occurrences,
    );
  }

  /// Builds color-coded Flutter [TextSpan]s from Tajweed markup for display in
  /// either the Ayah Explanation Sheet or full-page Tajweed Mushaf Mode.
  static List<InlineSpan> buildColoredSpans(
    String markup, {
    required TextStyle baseStyle,
    required bool isDark,
    Color? highlightWordBg,
  }) {
    final segments = parseSegments(markup);
    return buildColoredSpansFromSegments(
      segments,
      baseStyle: baseStyle,
      isDark: isDark,
      highlightBg: highlightWordBg,
    );
  }

  static List<InlineSpan> buildColoredSpansFromSegments(
    List<TajweedSegment> segments, {
    required TextStyle baseStyle,
    required bool isDark,
    Color? highlightBg,
  }) {
    return segments
        .map((seg) {
          final color = seg.rule != null
              ? seg.rule!.color(isDark: isDark)
              : baseStyle.color;
          return TextSpan(
            text: seg.text,
            style: baseStyle.copyWith(
              color: color,
              backgroundColor: highlightBg,
            ),
          );
        })
        .toList(growable: false);
  }

  static String _stripStrayTags(String s) {
    if (!s.contains('<')) return s;
    return s.replaceAll(RegExp(r'<[^>]*>'), '');
  }
}
