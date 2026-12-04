import '../l10n/l10n.dart';
import 'database_service.dart';

/// A single morphological segment of a Quranic word (prefix, stem, or suffix).
class IrabSegment {
  final String formArabic;
  final String posCode;
  final String posLabel;
  final List<String> grammaticalTags;
  final bool isPrefix;
  final bool isSuffix;

  const IrabSegment({
    required this.formArabic,
    required this.posCode,
    required this.posLabel,
    required this.grammaticalTags,
    required this.isPrefix,
    required this.isSuffix,
  });
}

/// Complete offline I'rab (إعراب) and morphological analysis for a single Quranic word.
class WordIrabItem {
  final String location; // e.g., "2:255:1"
  final String verseKey; // e.g., "2:255"
  final int wordNo; // 1-based word number in ayah
  final String wordText;
  final String irabArabic; // Authoritative Markaz Tafseer classical Arabic I'rab
  final String root;
  final String lemma;
  final List<IrabSegment> segments;

  const WordIrabItem({
    required this.location,
    required this.verseKey,
    required this.wordNo,
    required this.wordText,
    required this.irabArabic,
    required this.root,
    required this.lemma,
    required this.segments,
  });

  /// Returns spaced root letters (e.g., "أ ل ه").
  String get formattedRoot {
    if (root.isEmpty) return '';
    return root.split('').join(' ');
  }

  /// Generates a concise, readable summary of the word's grammar in the active UI language
  /// (helpful for English and Urdu readers alongside the authentic Arabic I'rab).
  String get localizedGrammarSummary {
    if (segments.isEmpty) return '';
    return segments
        .map((s) {
          final tags = s.grammaticalTags.isEmpty
              ? ''
              : ' (${s.grammaticalTags.join(' • ')})';
          return '${s.formArabic}: ${s.posLabel}$tags';
        })
        .join('\n');
  }
}

/// Offline Quranic I'rab (إعراب القرآن) & Morphology Service backed by `mushaf.db`.
class IrabService {
  IrabService._();
  static final IrabService instance = IrabService._();

  final Map<String, List<WordIrabItem>> _cache = <String, List<WordIrabItem>>{};

  /// Loads word-by-word offline I'rab & QAC morphology for [verseKey] (e.g. "2:255").
  Future<List<WordIrabItem>> getIrabForVerse(String verseKey) async {
    final cached = _cache[verseKey];
    if (cached != null) return cached;

    final rows = await DatabaseService.instance.getWordIrabRowsForVerse(
      verseKey,
    );
    final items = rows
        .map((r) {
          final morphRaw = (r['morph_data'] as String?) ?? '';
          return WordIrabItem(
            location: r['location'] as String,
            verseKey: r['verse_key'] as String,
            wordNo: r['word_no'] as int,
            wordText: (r['word_text'] as String?) ?? '',
            irabArabic: (r['irab_text'] as String?) ?? '',
            root: (r['root'] as String?) ?? '',
            lemma: (r['lemma'] as String?) ?? '',
            segments: _parseSegments(morphRaw),
          );
        })
        .toList(growable: false);

    if (_cache.length > 60) {
      _cache.clear();
    }
    _cache[verseKey] = items;
    return items;
  }

  /// Clears parsed cache when app language changes so localized labels refresh cleanly.
  void clearCache() => _cache.clear();

  static List<IrabSegment> _parseSegments(String raw) {
    if (raw.isEmpty) return const <IrabSegment>[];
    final segParts = raw.split('||');
    final list = <IrabSegment>[];
    for (final sp in segParts) {
      final fields = sp.split('~');
      if (fields.length < 3) continue;
      final form = fields[0];
      final pos = fields[1];
      final feats = fields[2].split('|');

      final isPref = feats.contains('PREF');
      final isSuff = feats.contains('SUFF');
      final posLabel = _resolvePosLabel(pos, feats);
      final tags = _resolveTags(feats);

      list.add(
        IrabSegment(
          formArabic: form,
          posCode: pos,
          posLabel: posLabel,
          grammaticalTags: tags,
          isPrefix: isPref,
          isSuffix: isSuff,
        ),
      );
    }
    return list;
  }

  static String _resolvePosLabel(String pos, List<String> feats) {
    if (feats.contains('DET')) {
      return tr('أل التعريف', 'Definite Article', 'حرفِ تعریف (ال)');
    }
    if (feats.contains('PN')) {
      return tr('اسم علم', 'Proper Noun', 'اسمِ علم');
    }
    if (feats.contains('ADJ')) {
      return tr('صفة / نعت', 'Adjective', 'صفت / نعت');
    }
    if (feats.contains('PRON')) {
      if (feats.contains('SUFF')) {
        return tr('ضمير متصل', 'Attached Pronoun', 'ضمیرِ متصل');
      }
      return tr('ضمير', 'Pronoun', 'ضمیر');
    }
    if (feats.contains('DEM')) {
      return tr('اسم إشارة', 'Demonstrative', 'اسمِ اشارہ');
    }
    if (feats.contains('REL')) {
      return tr('اسم موصول', 'Relative Pronoun', 'اسمِ موصول');
    }
    if (feats.contains('CONJ')) {
      return tr('حرف عطف', 'Conjunction', 'حرفِ عطف');
    }
    if (feats.contains('NEG')) {
      return tr('حرف نفي', 'Negative Particle', 'حرفِ نفی');
    }
    if (feats.contains('INTG')) {
      return tr('حرف استفهام', 'Interrogative', 'حرفِ استفہام');
    }
    if (feats.contains('COND')) {
      return tr('أداة شرط', 'Conditional', 'حرفِ شرط');
    }
    if (feats.contains('ACC')) {
      if (pos == 'P') {
        return tr('حرف ناسخ (إنّ وأخواتها)', 'Accusative Particle', 'حرفِ مشبہ بالفعل');
      }
    }
    if (feats.contains('EMPH')) {
      return tr('لام التوكيد', 'Emphatic Particle', 'لامِ تاکید');
    }
    if (feats.contains('FUT')) {
      return tr('حرف استقبال', 'Future Particle', 'حرفِ استقبال');
    }
    if (feats.contains('VOC')) {
      return tr('أداة نداء', 'Vocative Particle', 'حرفِ ندا');
    }
    if (feats.contains('T')) {
      return tr('ظرف زمان', 'Time Adverb', 'ظرفِ زمان');
    }
    if (feats.contains('LOC')) {
      return tr('ظرف مكان', 'Location Adverb', 'ظرفِ مکان');
    }
    if (pos == 'V') {
      if (feats.contains('PERF')) {
        return tr('فعل ماضٍ', 'Past Verb (Perfect)', 'فعلِ ماضی');
      }
      if (feats.contains('IMPF')) {
        return tr('فعل مضارع', 'Present/Imperfect Verb', 'فعلِ مضارع');
      }
      if (feats.contains('IMPV')) {
        return tr('فعل أمر', 'Imperative Verb', 'فعلِ امر');
      }
      return tr('فعل', 'Verb', 'فعل');
    }
    if (pos == 'P') {
      if (feats.contains('P')) {
        return tr('حرف جر', 'Preposition', 'حرفِ جار');
      }
      return tr('حرف', 'Particle', 'حرف');
    }
    return tr('اسم', 'Noun', 'اسم');
  }

  static List<String> _resolveTags(List<String> feats) {
    final tags = <String>[];
    for (final f in feats) {
      if (f.startsWith('ROOT:') ||
          f.startsWith('LEM:') ||
          f.startsWith('SP:') ||
          f == 'PREF' ||
          f == 'SUFF' ||
          f == 'STEM' ||
          f == 'DET' ||
          f == 'PN' ||
          f == 'ADJ' ||
          f == 'PRON' ||
          f == 'P' ||
          f == 'PERF' ||
          f == 'IMPF' ||
          f == 'IMPV') {
        continue;
      }
      final mapped = switch (f) {
        'NOM' => tr('مرفوع', 'Nominative', 'مرفوع (رفع)'),
        'ACC' => tr('منصوب', 'Accusative', 'منصوب (نصب)'),
        'GEN' => tr('مجرور', 'Genitive', 'مجرور (جر)'),
        'IND' => tr('مرفوع', 'Indicative', 'مرفوع'),
        'SUBJ' => tr('منصوب', 'Subjunctive', 'منصوب'),
        'JUS' => tr('مجزوم', 'Jussive', 'مجزوم'),
        'PASS' => tr('مبني للمجهول', 'Passive Voice', 'مجہول'),
        'INDEF' => tr('نكرة', 'Indefinite', 'نکرہ'),
        'ACT_PCPL' => tr('اسم فاعل', 'Active Participle', 'اسمِ فاعل'),
        'PASS_PCPL' => tr('اسم مفعول', 'Passive Participle', 'اسمِ مفعول'),
        'VN' => tr('مصدر', 'Verbal Noun', 'مصدر'),
        'M' => tr('مذكر', 'Masculine', 'مذکر'),
        'F' => tr('مؤنث', 'Feminine', 'مؤنث'),
        'S' => tr('مفرد', 'Singular', 'واحد'),
        'D' => tr('مثنى', 'Dual', 'تثنیہ'),
        'MP' => tr('جمع مذكر', 'Masc. Plural', 'جمع مذکر'),
        'FP' => tr('جمع مؤنث', 'Fem. Plural', 'جمع مؤنث'),
        'MS' => tr('مفرد مذكر', 'Masc. Singular', 'واحد مذکر'),
        'FS' => tr('مفرد مؤنث', 'Fem. Singular', 'واحد مؤنث'),
        'MD' => tr('مثنى مذكر', 'Masc. Dual', 'تثنیہ مذکر'),
        'FD' => tr('مثنى مؤنث', 'Fem. Dual', 'تثنیہ مؤنث'),
        '1S' => tr('متكلم مفرد', '1st Person Sing.', 'واحد متکلم'),
        '1P' => tr('متكلم جمع', '1st Person Pl.', 'جمع متکلم'),
        '2MS' => tr('مخاطب مفرد', '2nd Masc. Sing.', 'واحد مذکر حاضر'),
        '2FS' => tr('مخاطبة مفردة', '2nd Fem. Sing.', 'واحد مؤنث حاضر'),
        '2MP' => tr('مخاطبون جمع', '2nd Masc. Pl.', 'جمع مذکر حاضر'),
        '2FP' => tr('مخاطبات جمع', '2nd Fem. Pl.', 'جمع مؤنث حاضر'),
        '3MS' => tr('غائب مفرد', '3rd Masc. Sing.', 'واحد مذکر غائب'),
        '3FS' => tr('غائبة مفردة', '3rd Fem. Sing.', 'واحد مؤنث غائب'),
        '3MP' => tr('غائبون جمع', '3rd Masc. Pl.', 'جمع مذکر غائب'),
        '3FP' => tr('غائبات جمع', '3rd Fem. Pl.', 'جمع مؤنث غائب'),
        '3MD' => tr('غائبان مثنى', '3rd Masc. Dual', 'تثنیہ مذکر غائب'),
        _ when f.startsWith('VF:') => tr(
          'الوزن ${f.substring(3)}',
          'Verb Form ${f.substring(3)}',
          'باب ${f.substring(3)}',
        ),
        _ => null,
      };
      if (mapped != null && !tags.contains(mapped)) {
        tags.add(mapped);
      }
    }
    return tags;
  }
}
