import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/mushaf_models.dart';
import '../services/irab_service.dart';
import '../services/tafsir_service.dart';
import '../services/tajweed_service.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';
import '../widgets/tajweed_legend_sheet.dart';

Future<void> showAyahExplanationSheet(
  BuildContext context, {
  required MushafController controller,
  required String verseKey,
  LineWord? initialWord,
  int initialTabIndex = 0,
}) async {
  final ayah = await controller.getAyahRecord(verseKey);
  if (!context.mounted || ayah == null) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AyahExplanationSheet(
      controller: controller,
      ayah: ayah,
      initialWord: initialWord,
      initialTabIndex: initialTabIndex,
    ),
  );
}

class AyahExplanationSheet extends StatefulWidget {
  final MushafController controller;
  final AyahRecord ayah;
  final LineWord? initialWord;
  final int initialTabIndex;

  const AyahExplanationSheet({
    super.key,
    required this.controller,
    required this.ayah,
    this.initialWord,
    this.initialTabIndex = 0,
  });

  @override
  State<AyahExplanationSheet> createState() => _AyahExplanationSheetState();
}

class _AyahExplanationSheetState extends State<AyahExplanationSheet> {
  late int _selectedTabIndex;
  String? _selectedWordLocation;

  late SummaryTafsirSource _summarySource =
      SummaryTafsirSource.forLanguage().first;
  late DetailedTafsirSource _detailedSource =
      DetailedTafsirSource.forLanguage().first;
  AppLanguage _lang = L10n.language;
  double _tafsirFontSize = 16.5;

  Future<AyahWordMeaningsResult>? _wordMeaningsFuture;
  Future<List<WordIrabItem>>? _irabFuture;
  Future<AyahTajweedData?>? _tajweedFuture;
  Future<TafsirTextResult>? _summaryFuture;
  Future<TafsirTextResult>? _detailedFuture;

  final Map<int, LineWord> _lineWordsByNo = <int, LineWord>{};

  int? get _selectedWordNo {
    final loc = _selectedWordLocation;
    if (loc == null || loc.isEmpty) return null;
    final parts = loc.split(':');
    if (parts.length < 3) return null;
    return int.tryParse(parts[2]);
  }

  void _selectWordNo(int wordNo) {
    setState(() {
      _selectedWordLocation = '${widget.ayah.verseKey}:$wordNo';
    });
  }

  void _pronounceWordNo(int wordNo) {
    final lw = _lineWordsByNo[wordNo];
    if (lw != null) {
      widget.controller.pronounceWord(lw);
    } else if (widget.initialWord != null &&
        widget.initialWord!.wordNumberInAyah == wordNo) {
      widget.controller.pronounceWord(widget.initialWord!);
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex.clamp(0, 4);
    if (widget.initialWord != null &&
        !widget.initialWord!.isStandaloneVerseMarker) {
      _selectedWordLocation = widget.initialWord!.location;
      _lineWordsByNo[widget.initialWord!.wordNumberInAyah] =
          widget.initialWord!;
    }
    _loadAll();
  }

  void _loadAll() {
    final vk = widget.ayah.verseKey;
    _wordMeaningsFuture = TafsirService.instance.getWordMeaningsForAyah(vk)
      ..then((res) {
        if (!mounted) return;
        for (final w in res.words) {
          _lineWordsByNo[w.word.wordNumberInAyah] = w.word;
        }
      });
    _irabFuture = IrabService.instance.getIrabForVerse(vk);
    _tajweedFuture = TajweedService.instance.getTajweedForVerse(vk);
    _summaryFuture = TafsirService.instance.getSummaryTafsir(vk, _summarySource);
    _detailedFuture =
        TafsirService.instance.getDetailedTafsir(vk, _detailedSource);
  }

  /// Re-selects valid default sources when the language changes while open.
  void _syncLanguage() {
    if (_lang == L10n.language) return;
    _lang = L10n.language;
    IrabService.instance.clearCache();
    _summarySource = SummaryTafsirSource.forLanguage().first;
    _detailedSource = DetailedTafsirSource.forLanguage().first;
    _loadAll();
  }

  String get _langName => tr('العربية', 'English');

  String get _headerSubtitle {
    final surah = widget.controller.getSurahById(widget.ayah.surahId);
    final name = surah != null
        ? L10n.surahName(surah)
        : widget.ayah.surahNameArabic;
    return tr(
      'سورة $name • الآية ${L10n.n(widget.ayah.ayahNumber)} • ص ${L10n.n(widget.ayah.pageNumber)}',
      '$name • Ayah ${L10n.n(widget.ayah.ayahNumber)} • p. ${L10n.n(widget.ayah.pageNumber)}',
    );
  }

  void _changeSummarySource(SummaryTafsirSource source) {
    if (_summarySource == source) return;
    setState(() {
      _summarySource = source;
      _summaryFuture = TafsirService.instance.getSummaryTafsir(
        widget.ayah.verseKey,
        _summarySource,
      );
    });
  }

  void _changeDetailedSource(DetailedTafsirSource source) {
    if (_detailedSource == source) return;
    setState(() {
      _detailedSource = source;
      _detailedFuture = TafsirService.instance.getDetailedTafsir(
        widget.ayah.verseKey,
        _detailedSource,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        _syncLanguage();
        final theme = widget.controller.theme;
        final audio = widget.controller.audioService;
        final isPlayingThisAyah = audio.isPlayingAyah &&
            audio.activeVerseKey == widget.ayah.verseKey;

        return Directionality(
          textDirection: L10n.dir,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.88,
            decoration: BoxDecoration(
              color: theme.pageBackground,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: theme.pageOuterBorder, width: 1.5),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.secondaryTextColor.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Top Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          color: theme.ornamentPrimary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(tr('بيان وتفسير الآية الكريمة', 'Ayah Explanation & Tafsir'), 'Ayah Explanation & Tafsir'),
                                style: TextStyle(
                                  color: theme.glyphColor,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                _headerSubtitle,
                                style: TextStyle(
                                  color: theme.ornamentPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isPlayingThisAyah
                                ? const Color(0xFFB54434)
                                : const Color(0xFF2B8A62),
                            side: BorderSide(
                              color: isPlayingThisAyah
                                  ? const Color(0xFFB54434)
                                  : const Color(0xFF2B8A62),
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            if (isPlayingThisAyah) {
                              widget.controller.stopAudio(clearSelection: false);
                            } else {
                              widget.controller.playAyahAudio(
                                widget.ayah.surahId,
                                widget.ayah.ayahNumber,
                              );
                            }
                          },
                          icon: Icon(
                            isPlayingThisAyah
                                ? Icons.stop_rounded
                                : Icons.play_circle_fill_rounded,
                            size: 17,
                          ),
                          label: Text(
                            isPlayingThisAyah
                                ? tr('إيقاف', 'Stop')
                                : tr(tr('تلاوة الآية', 'Recite Ayah'), 'Recite ayah'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            color: theme.glyphColor,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),

                  // Ayah Uthmani Box
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 110),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: theme.ornamentFill,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: theme.pageInnerBorder),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          '${widget.ayah.textUthmani} ﴿${ArabicUtils.toArabicDigits(widget.ayah.ayahNumber)}﴾',
                          textDirection: L10n.dir,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 17.5,
                            height: 1.65,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 5-Tab Horizontally Scrollable Selector
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: theme.ornamentFill,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: theme.pageInnerBorder),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildTabButton(
                              index: 0,
                              label: tr(
                                'معاني الكلمات',
                                'Words',
                                'معانی الفاظ',
                              ),
                              icon: Icons.translate_rounded,
                              theme: theme,
                            ),
                            const SizedBox(width: 4),
                            _buildTabButton(
                              index: 1,
                              label: tr('الإعراب', "I'rab", 'اعراب'),
                              icon: Icons.account_tree_rounded,
                              theme: theme,
                            ),
                            const SizedBox(width: 4),
                            _buildTabButton(
                              index: 2,
                              label: tr('التجويد', 'Tajweed', 'تجوید'),
                              icon: Icons.palette_rounded,
                              theme: theme,
                            ),
                            const SizedBox(width: 4),
                            _buildTabButton(
                              index: 3,
                              label: tr(
                                'المعنى الإجمالي',
                                'Summary',
                                'مختصر تفسیر',
                              ),
                              icon: Icons.short_text_rounded,
                              theme: theme,
                            ),
                            const SizedBox(width: 4),
                            _buildTabButton(
                              index: 4,
                              label: tr(
                                'التفسير التفصيلي',
                                'Detailed Tafsir',
                                'تفصیلی تفسیر',
                              ),
                              icon: Icons.library_books_rounded,
                              theme: theme,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: theme.pageInnerBorder.withValues(alpha: 0.5),
                  ),

                  // Tab Body
                  Expanded(
                    child: IndexedStack(
                      index: _selectedTabIndex,
                      children: [
                        _buildWordMeaningsTab(theme),
                        _buildIrabTab(theme),
                        _buildTajweedTab(theme),
                        _buildSummaryTafsirTab(theme),
                        _buildDetailedTafsirTab(theme),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required IconData icon,
    required MushafThemeData theme,
  }) {
    final isSelected = _selectedTabIndex == index;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 11),
        decoration: BoxDecoration(
          color: isSelected ? theme.ornamentPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : theme.secondaryTextColor,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: isSelected ? Colors.white : theme.glyphColor,
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------- TAB 1: WORD I'RAB (الإعراب) --------------------

  Widget _buildIrabTab(MushafThemeData theme) {
    return FutureBuilder<List<WordIrabItem>>(
      future: _irabFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingView(
            theme,
            tr(
              'جاري تحميل إعراب الآية...',
              "Loading word-by-word I'rab...",
              'آیت کا اعراب لوڈ ہو رہا ہے...',
            ),
          );
        }
        final items = snapshot.data;
        if (items == null || items.isEmpty) {
          return _buildErrorView(
            theme,
            tr(
              'لا تتوفر بيانات إعراب لهذه الآية حالياً.',
              "I'rab data is not available for this ayah.",
              'اس آیت کے اعراب دستیاب نہیں ہیں۔',
            ),
            onRetry: () => setState(() {
              _irabFuture = IrabService.instance.getIrabForVerse(
                widget.ayah.verseKey,
              );
            }),
          );
        }

        final selectedNo = _selectedWordNo;
        final selectedItem =
            (selectedNo != null
                ? items.where((w) => w.wordNo == selectedNo).firstOrNull
                : null) ??
            items.first;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              tr(
                'المس أي كلمة لعرض إعرابها التفصيلي وتحليلها الصرفي:',
                "Tap any word to inspect its detailed Arabic I'rab and morphology:",
                'تفصیلی اعراب اور صرفی تجزیے کے لیے کسی بھی لفظ پر ٹیپ کریں:',
              ),
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            // Word selector chips
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: items.map((item) {
                final isSelected = item.wordNo == selectedItem.wordNo;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _selectWordNo(item.wordNo),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.ornamentPrimary
                          : theme.ornamentFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? theme.ornamentPrimary
                            : theme.pageInnerBorder,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Text(
                      item.wordText,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'UthmanicHafs',
                        color: isSelected ? Colors.white : theme.glyphColor,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 14),

            // Selected Word I'rab Hero Card
            _buildSelectedIrabHeroCard(selectedItem, theme),
            const SizedBox(height: 16),

            // Full Ayah Word-by-Word I'rab List
            Row(
              children: [
                Icon(
                  Icons.format_list_bulleted_rounded,
                  size: 18,
                  color: theme.ornamentPrimary,
                ),
                const SizedBox(width: 6),
                Text(
                  tr(
                    'إعراب جميع كلمات الآية (${L10n.n(items.length)}):',
                    "All words I'rab (${L10n.n(items.length)}):",
                    'پوری آیت کے الفاظ کا اعراب (${L10n.n(items.length)}):',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...items.map(
              (item) => _buildIrabRowCard(
                item,
                isSelected: item.wordNo == selectedItem.wordNo,
                theme: theme,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSelectedIrabHeroCard(WordIrabItem item, MushafThemeData theme) {
    final hasWordAudio = _lineWordsByNo.containsKey(item.wordNo);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.ornamentPrimary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.ornamentPrimary, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.ornamentPrimary),
                ),
                child: Text(
                  item.wordText,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'UthmanicHafs',
                    color: theme.glyphColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        'الكلمة رقم ${L10n.n(item.wordNo)} في الآية',
                        'Word ${L10n.n(item.wordNo)} in the ayah',
                        'آیت میں لفظ نمبر ${L10n.n(item.wordNo)}',
                      ),
                      style: TextStyle(
                        color: theme.ornamentPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (item.root.isNotEmpty)
                      Text(
                        tr(
                          'الجذر: (${item.formattedRoot})',
                          'Root: (${item.formattedRoot})',
                          'مادہ: (${item.formattedRoot})',
                        ),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (item.lemma.isNotEmpty)
                      Text(
                        tr(
                          'الأصل: ${item.lemma}',
                          'Lemma: ${item.lemma}',
                          'اصل: ${item.lemma}',
                        ),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (hasWordAudio)
                IconButton(
                  tooltip: tr('نطق الكلمة', 'Pronounce word', 'لفظ کا تلفظ'),
                  onPressed: () => _pronounceWordNo(item.wordNo),
                  icon: Icon(
                    Icons.volume_up_rounded,
                    color: theme.ornamentPrimary,
                  ),
                ),
              IconButton(
                tooltip: tr('نسخ الإعراب', "Copy I'rab", 'اعراب کاپی کریں'),
                onPressed: () async {
                  final copyText =
                      '﴿ ${item.wordText} ﴾ [${widget.ayah.verseKey}]\n'
                      '${item.irabArabic}'
                      '${item.localizedGrammarSummary.isNotEmpty && !L10n.isAr ? "\n\n${item.localizedGrammarSummary}" : ""}';
                  await Clipboard.setData(ClipboardData(text: copyText));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        duration: const Duration(milliseconds: 1400),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: theme.hudSurface,
                        content: Directionality(
                          textDirection: L10n.dir,
                          child: Text(
                            tr(
                              'تم نسخ إعراب الكلمة',
                              "Word I'rab copied",
                              'لفظ کا اعراب کاپی ہو گیا',
                            ),
                            style: TextStyle(color: theme.hudText),
                          ),
                        ),
                      ),
                    );
                },
                icon: Icon(
                  Icons.copy_rounded,
                  size: 19,
                  color: theme.ornamentPrimary,
                ),
              ),
            ],
          ),

          // Authoritative Arabic I'rab
          if (item.irabArabic.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.pageBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.pageInnerBorder.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_stories_rounded,
                        size: 15,
                        color: theme.ornamentPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr(
                          'الإعراب (مركز تفسير للدراسات القرآنية)',
                          "Classical Arabic I'rab (Markaz Tafseer)",
                          'اعراب القرآن (مرکز تفسیر)',
                        ),
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    item.irabArabic,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 15.5,
                      height: 1.75,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // QAC Morpheme Breakdown Chips
          if (item.segments.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              tr(
                'التحليل الصرفي والنحوي للأجزاء:',
                'Morphological & Grammatical Breakdown:',
                'صرفی اور نحوی تجزیہ:',
              ),
              style: TextStyle(
                color: theme.ornamentPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: item.segments.map((seg) {
                final badgeColor = seg.isPrefix
                    ? (theme.isDark
                          ? const Color(0xFF60A5FA)
                          : const Color(0xFF1565C0))
                    : seg.isSuffix
                    ? (theme.isDark
                          ? const Color(0xFFC084FC)
                          : const Color(0xFF7B1FA2))
                    : (theme.isDark
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF1B8A4B));
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.pageBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            seg.formArabic,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              color: badgeColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            seg.posLabel,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      if (seg.grammaticalTags.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          seg.grammaticalTags.join(' • '),
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIrabRowCard(
    WordIrabItem item, {
    required bool isSelected,
    required MushafThemeData theme,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _selectWordNo(item.wordNo),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.ornamentPrimary.withValues(alpha: 0.11)
                : theme.ornamentFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? theme.ornamentPrimary : theme.pageInnerBorder,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 74),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? theme.ornamentPrimary
                        : theme.pageInnerBorder,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      item.wordText,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'UthmanicHafs',
                        color: theme.glyphColor,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (item.root.isNotEmpty)
                      Text(
                        item.formattedRoot,
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (item.irabArabic.isNotEmpty)
                      Text(
                        item.irabArabic,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 13.5,
                          height: 1.6,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (!L10n.isAr && item.segments.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.segments
                            .map(
                              (s) => s.grammaticalTags.isEmpty
                                  ? s.posLabel
                                  : '${s.posLabel} (${s.grammaticalTags.join(', ')})',
                            )
                            .join(' + '),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------- TAB 2: TAJWEED RULES (أحكام التجويد) --------------------

  Widget _buildTajweedTab(MushafThemeData theme) {
    return FutureBuilder<AyahTajweedData?>(
      future: _tajweedFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingView(
            theme,
            tr(
              'جاري تحليل أحكام التجويد للآية...',
              'Analyzing Tajweed rules for this ayah...',
              'آیت کے احکامِ تجوید لوڈ ہو رہے ہیں...',
            ),
          );
        }
        final data = snapshot.data;
        if (data == null || data.wordSegmentsByNo.isEmpty) {
          return _buildErrorView(
            theme,
            tr(
              'لا تتوفر بيانات تجويد لهذه الآية حالياً.',
              'Tajweed data is not available for this ayah.',
              'اس آیت کے احکامِ تجوید دستیاب نہیں ہیں۔',
            ),
            onRetry: () => setState(() {
              _tajweedFuture = TajweedService.instance.getTajweedForVerse(
                widget.ayah.verseKey,
              );
            }),
          );
        }

        final wordNumbers = data.wordSegmentsByNo.keys.toList()..sort();
        final selectedNo =
            (_selectedWordNo != null &&
                data.wordSegmentsByNo.containsKey(_selectedWordNo))
            ? _selectedWordNo!
            : wordNumbers.first;
        final selectedWordSegments = data.wordSegmentsByNo[selectedNo] ?? const [];
        final selectedOccurrences = data.occurrencesForWord(selectedNo);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Full Ayah Color-Coded Preview Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.ornamentFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: theme.ornamentPrimary.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.palette_rounded,
                            size: 16,
                            color: theme.ornamentPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tr(
                              'الآية بألوان التجويد (رواية حفص)',
                              'Color-Coded Tajweed (Riwayat Hafs)',
                              'رنگین تجوید (روایتِ حفص)',
                            ),
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => showTajweedLegendSheet(
                          context,
                          theme: theme,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: theme.ornamentPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                tr('دليل الألوان', 'Legend', 'رنگوں کی فہرست'),
                                style: TextStyle(
                                  color: theme.ornamentPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        children: [
                          ...TajweedService.buildColoredSpansFromSegments(
                            data.ayahSegments,
                            baseStyle: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              color: theme.glyphColor,
                              fontSize: 22.5,
                              height: 1.9,
                              fontWeight: FontWeight.w500,
                            ),
                            isDark: theme.isDark,
                          ),
                          TextSpan(
                            text:
                                ' ﴿${ArabicUtils.toArabicDigits(widget.ayah.ayahNumber)}﴾',
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Interactive Colored Word Selector Chips
            Text(
              tr(
                'المس أي كلمة لعرض أحكام التجويد الخاصة بها:',
                'Tap any word to inspect its Tajweed rules:',
                'کسی بھی لفظ کے احکامِ تجوید دیکھنے کے لیے اس پر ٹیپ کریں:',
              ),
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: wordNumbers.map((wNo) {
                final isSelected = wNo == selectedNo;
                final segs = data.wordSegmentsByNo[wNo] ?? const [];
                final hasRules = data.occurrencesForWord(wNo).isNotEmpty;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _selectWordNo(wNo),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.ornamentPrimary.withValues(alpha: 0.16)
                          : theme.ornamentFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? theme.ornamentPrimary
                            : (hasRules
                                  ? theme.ornamentPrimary.withValues(alpha: 0.4)
                                  : theme.pageInnerBorder),
                        width: isSelected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: RichText(
                        text: TextSpan(
                          children: TajweedService.buildColoredSpansFromSegments(
                            segs,
                            baseStyle: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              color: theme.glyphColor,
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                            ),
                            isDark: theme.isDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 14),

            // Selected Word Tajweed Hero Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.ornamentPrimary.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.ornamentPrimary, width: 1.6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.pageBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: theme.ornamentPrimary),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: RichText(
                            text: TextSpan(
                              children:
                                  TajweedService.buildColoredSpansFromSegments(
                                    selectedWordSegments,
                                    baseStyle: TextStyle(
                                      fontFamily: 'UthmanicHafs',
                                      color: theme.glyphColor,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    isDark: theme.isDark,
                                  ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(
                                'أحكام التجويد في الكلمة ${L10n.n(selectedNo)}',
                                'Tajweed in Word ${L10n.n(selectedNo)}',
                                'لفظ ${L10n.n(selectedNo)} کے احکامِ تجوید',
                              ),
                              style: TextStyle(
                                color: theme.ornamentPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              selectedOccurrences.isEmpty
                                  ? tr(
                                      'لا توجد أحكام خاصة',
                                      'No special rules',
                                      'کوئی خاص حکم نہیں',
                                    )
                                  : tr(
                                      '${L10n.n(selectedOccurrences.length)} حكم تجويدي',
                                      '${L10n.n(selectedOccurrences.length)} Tajweed rule(s)',
                                      '${L10n.n(selectedOccurrences.length)} تجوید کے احکام',
                                    ),
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_lineWordsByNo.containsKey(selectedNo))
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.ornamentPrimary,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _pronounceWordNo(selectedNo),
                          icon: const Icon(Icons.volume_up_rounded, size: 17),
                          label: Text(
                            tr('نطق', 'Listen', 'سنیں'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (selectedOccurrences.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.pageBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.pageInnerBorder),
                      ),
                      child: Text(
                        tr(
                          'لا توجد أحكام تجويد خاصة في هذه الكلمة (تُقرأ طبيعياً بمخارج حروفها الصحيحة).',
                          'No special Tajweed rules in this word (recite naturally with clear letter articulation).',
                          'اس لفظ میں تجوید کا کوئی خاص حکم نہیں (حروف کو ان کے درست مخارج سے عام طریقے سے ادا کریں)۔',
                        ),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 13.5,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    ...selectedOccurrences.map(
                      (occ) => _buildTajweedRuleCard(occ, theme: theme),
                    ),
                ],
              ),
            ),

            // All Tajweed Rules in this Ayah
            if (data.allOccurrences.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    Icons.rule_rounded,
                    size: 18,
                    color: theme.ornamentPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr(
                      'جميع أحكام التجويد في الآية (${L10n.n(data.allOccurrences.length)}):',
                      'All Tajweed rules in this ayah (${L10n.n(data.allOccurrences.length)}):',
                      'آیت کے تمام احکامِ تجوید (${L10n.n(data.allOccurrences.length)}):',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...data.allOccurrences.map(
                (occ) => _buildTajweedRuleCard(
                  occ,
                  theme: theme,
                  showWordBadge: true,
                  isHighlighted: occ.wordNo == selectedNo,
                  onTap: () => _selectWordNo(occ.wordNo),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildTajweedRuleCard(
    TajweedOccurrence occ, {
    required MushafThemeData theme,
    bool showWordBadge = false,
    bool isHighlighted = false,
    VoidCallback? onTap,
  }) {
    final ruleColor = occ.rule.color(isDark: theme.isDark);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isHighlighted
                ? ruleColor.withValues(alpha: 0.12)
                : theme.pageBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isHighlighted
                  ? ruleColor
                  : ruleColor.withValues(alpha: 0.45),
              width: isHighlighted ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 44),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: ruleColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ruleColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  occ.letters,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'UthmanicHafs',
                    color: ruleColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: ruleColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            occ.rule.title,
                            style: TextStyle(
                              color: ruleColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (showWordBadge)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.ornamentFill,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: theme.pageInnerBorder),
                            ),
                            child: Text(
                              occ.wordPlainText,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'UthmanicHafs',
                                color: theme.glyphColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      occ.rule.explanation,
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 13,
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------- TAB 1: WORD MEANINGS --------------------

  Widget _buildWordMeaningsTab(MushafThemeData theme) {
    return FutureBuilder<AyahWordMeaningsResult>(
      future: _wordMeaningsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingView(theme, tr('جاري تحميل معاني كلمات الآية...', 'Loading word meanings...'));
        }
        final data = snapshot.data;
        if (data == null || data.words.isEmpty) {
          return _buildErrorView(
            theme,
            tr(tr('تعذر تحميل معاني الكلمات', 'Could not load word meanings'), 'Could not load word meanings. Check your connection and try again.'),
            onRetry: () => setState(() {
              _wordMeaningsFuture = TafsirService.instance
                  .getWordMeaningsForAyah(widget.ayah.verseKey);
            }),
          );
        }

        final selectedItem = data.words
            .where((w) => w.word.location == _selectedWordLocation)
            .firstOrNull;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Interactive Word Selector Chips
            Text(
              tr('المس أي كلمة لعرض معناها وسماع نطقها:', 'Tap any word to see its meaning and hear it:'),
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: data.words.map((item) {
                final isSelected =
                    item.word.location == _selectedWordLocation;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      _selectedWordLocation = item.word.location;
                    });
                    widget.controller.pronounceWord(item.word);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.ornamentPrimary
                          : theme.ornamentFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? theme.ornamentPrimary
                            : theme.pageInnerBorder,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.cleanWord,
                          style: TextStyle(
                            color:
                                isSelected ? Colors.white : theme.glyphColor,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.volume_up_rounded,
                          size: 14,
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.9)
                              : theme.ornamentPrimary,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 14),

            // Highlighted Selected Word Card (if a word is selected)
            if (selectedItem != null) ...[
              _buildSelectedWordHeroCard(selectedItem, theme),
              const SizedBox(height: 14),
            ],

            // Concise Arabic Vocabulary Overview of the Ayah (تنوير المقباس / الجلالين)
            if (L10n.isAr &&
                data.ayahVocabularyOverview != null &&
                data.ayahVocabularyOverview!.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.ornamentFill,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: theme.ornamentPrimary.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_stories_rounded,
                          size: 18,
                          color: theme.ornamentPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'بيان مفردات الآية وسياقها:',
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data.ayahVocabularyOverview!,
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 15.5,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Full Word-by-Word List
            Text(
              tr('جميع كلمات الآية (${L10n.n(data.words.length)} كلمات):', 'All words of the ayah (${L10n.n(data.words.length)}):'),
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            ...data.words.map((item) => _buildWordRowCard(item, theme)),
          ],
        );
      },
    );
  }

  Widget _buildSelectedWordHeroCard(
    WordMeaningItem item,
    MushafThemeData theme,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.ornamentPrimary.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.ornamentPrimary, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.pageBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.ornamentPrimary),
                    ),
                    child: Text(
                      item.cleanWord,
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('الكلمة رقم ${L10n.n(item.word.wordNumberInAyah)} في الآية', 'Word ${L10n.n(item.word.wordNumberInAyah)} in the ayah'),
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (L10n.isAr)
                        Text(
                          'الجذر اللغوي: (${item.arabicRoot})',
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else if (item.transliteration != null &&
                          item.transliteration!.isNotEmpty)
                        Text(
                          item.transliteration!,
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.ornamentPrimary,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => widget.controller.pronounceWord(item.word),
                icon: const Icon(Icons.volume_up_rounded, size: 17),
                label: Text(
                  tr('نطق الكلمة', 'Pronounce'),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (L10n.isEn)
            Text(
              (item.englishMeaning != null && item.englishMeaning!.isNotEmpty)
                  ? item.englishMeaning!
                  : 'Meaning not available for this word',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 17,
                height: 1.4,
                fontWeight: FontWeight.w800,
              ),
            )
          else ...[
            Text(
              item.arabicMeaning,
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 15,
                height: 1.55,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (item.englishMeaning != null &&
                item.englishMeaning!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Meaning: ${item.englishMeaning!}'
                '${item.transliteration != null ? " (${item.transliteration})" : ""}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: theme.secondaryTextColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildWordRowCard(WordMeaningItem item, MushafThemeData theme) {
    final isSelected = item.word.location == _selectedWordLocation;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() {
            _selectedWordLocation = item.word.location;
          });
          widget.controller.pronounceWord(item.word);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.ornamentPrimary.withValues(alpha: 0.10)
                : theme.ornamentFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isSelected ? theme.ornamentPrimary : theme.pageInnerBorder,
              width: isSelected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.pageInnerBorder),
                ),
                child: Text(
                  L10n.n(item.word.wordNumberInAyah),
                  style: TextStyle(
                    color: theme.ornamentPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                constraints: const BoxConstraints(minWidth: 74),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.pageInnerBorder),
                ),
                child: Text(
                  item.cleanWord,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (L10n.isEn) ...[
                      Text(
                        (item.englishMeaning ?? '').isNotEmpty
                            ? item.englishMeaning!
                            : '—',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 14.5,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if ((item.transliteration ?? '').isNotEmpty)
                        Text(
                          item.transliteration!,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ] else ...[
                    Text(
                      item.arabicMeaning,
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 13.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          'الجذر: (${item.arabicRoot})',
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (item.englishMeaning != null &&
                            item.englishMeaning!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '• ${item.englishMeaning!}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.volume_up_rounded,
                  color: theme.ornamentPrimary,
                  size: 20,
                ),
                onPressed: () => widget.controller.pronounceWord(item.word),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------- TAB 2: FULL AYAH SUMMARY --------------------

  Widget _buildSummaryTafsirTab(MushafThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: SummaryTafsirSource.forLanguage().map((source) {
                    final isSelected = _summarySource == source;
                    return ChoiceChip(
                      label: Text(
                        source.title,
                        style: TextStyle(
                          color: isSelected ? Colors.white : theme.glyphColor,
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: theme.ornamentPrimary,
                      backgroundColor: theme.ornamentFill,
                      checkmarkColor: Colors.white,
                      side: BorderSide(
                        color: isSelected
                            ? theme.ornamentPrimary
                            : theme.pageInnerBorder,
                      ),
                      onSelected: (_) => _changeSummarySource(source),
                    );
                  }).toList(growable: false),
                ),
              ),
              _buildFontZoomButtons(theme),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<TafsirTextResult>(
            future: _summaryFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return _buildLoadingView(
                  theme,
                  tr('جاري تحميل ${_summarySource.title}...', 'Loading ${_summarySource.title}...'),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return _buildErrorView(
                  theme,
                  _tafsirErrorMessage(detailed: false),
                  onRetry: () => setState(() {
                    _summaryFuture = TafsirService.instance.getSummaryTafsir(
                      widget.ayah.verseKey,
                      _summarySource,
                    );
                  }),
                );
              }
              return _buildTafsirContentCard(snapshot.data!, theme);
            },
          ),
        ),
      ],
    );
  }

  // -------------------- TAB 3: DETAILED TAFSIR --------------------

  Widget _buildDetailedTafsirTab(MushafThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: DetailedTafsirSource.forLanguage().map((source) {
                      final isSelected = _detailedSource == source;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: ChoiceChip(
                          label: Text(
                            source.title,
                            style: TextStyle(
                              color:
                                  isSelected ? Colors.white : theme.glyphColor,
                              fontSize: 12.5,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: theme.ornamentPrimary,
                          backgroundColor: theme.ornamentFill,
                          checkmarkColor: Colors.white,
                          side: BorderSide(
                            color: isSelected
                                ? theme.ornamentPrimary
                                : theme.pageInnerBorder,
                          ),
                          onSelected: (_) => _changeDetailedSource(source),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
              ),
              _buildFontZoomButtons(theme),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<TafsirTextResult>(
            future: _detailedFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return _buildLoadingView(
                  theme,
                  tr('جاري تحميل ${_detailedSource.title}...', 'Loading ${_detailedSource.title}...'),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return _buildErrorView(
                  theme,
                  _tafsirErrorMessage(detailed: true),
                  onRetry: () => setState(() {
                    _detailedFuture = TafsirService.instance.getDetailedTafsir(
                      widget.ayah.verseKey,
                      _detailedSource,
                    );
                  }),
                );
              }
              return _buildTafsirContentCard(snapshot.data!, theme);
            },
          ),
        ),
      ],
    );
  }

  String _tafsirErrorMessage({required bool detailed}) {
    return tr(
      'يتطلب تحميل التفسير للمرة الأولى الاتصال بالإنترنت (ويُحفظ بعدها تلقائياً للقراءة بدون إنترنت)',
      'Tafsir is not available for this ayah in $_langName right now. The first load needs an internet connection (it is then saved for offline reading). Please check your connection and retry.',
    );
  }

  Widget _buildFontZoomButtons(MushafThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: tr('تصغير الخط', 'Decrease font size'),
          icon: Icon(
            Icons.text_decrease_rounded,
            size: 18,
            color: theme.secondaryTextColor,
          ),
          onPressed: () {
            setState(() {
              _tafsirFontSize = (_tafsirFontSize - 1.5).clamp(13.5, 26.0);
            });
          },
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: tr('تكبير الخط', 'Increase font size'),
          icon: Icon(
            Icons.text_increase_rounded,
            size: 19,
            color: theme.ornamentPrimary,
          ),
          onPressed: () {
            setState(() {
              _tafsirFontSize = (_tafsirFontSize + 1.5).clamp(13.5, 26.0);
            });
          },
        ),
      ],
    );
  }

  Widget _buildTafsirContentCard(
    TafsirTextResult result,
    MushafThemeData theme,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.ornamentFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.pageInnerBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.title,
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        result.author,
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final surah =
                        widget.controller.getSurahById(widget.ayah.surahId);
                    final surahLabel = surah != null
                        ? L10n.surahName(surah)
                        : widget.ayah.surahNameArabic;
                    final textToCopy = tr(
                      '﴿ ${widget.ayah.textUthmani} ﴾ [سورة $surahLabel: ${L10n.n(widget.ayah.ayahNumber)}]\n\n'
                          '【${result.title}】:\n${result.text}',
                      '﴿ ${widget.ayah.textUthmani} ﴾ [$surahLabel: ${widget.ayah.ayahNumber}]\n\n'
                          '[${result.title}]:\n${result.text}',
                    );
                    await Clipboard.setData(ClipboardData(text: textToCopy));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(milliseconds: 1500),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: theme.hudSurface,
                          content: Directionality(
                            textDirection: L10n.dir,
                            child: Text(
                              tr('تم نسخ التفسير مع الآية الكريمة', 'Tafsir copied with the ayah'),
                              style: TextStyle(color: theme.hudText),
                            ),
                          ),
                        ),
                      );
                  },
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: theme.ornamentPrimary,
                  ),
                  label: Text(
                    tr('نسخ', 'Copy'),
                    style: TextStyle(
                      color: theme.ornamentPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            Divider(
              height: 18,
              color: theme.pageInnerBorder.withValues(alpha: 0.6),
            ),
            SelectableText(
              result.text,
              textDirection:
                  result.isEnglish ? TextDirection.ltr : TextDirection.rtl,
              textAlign: result.isEnglish ? TextAlign.left : TextAlign.right,
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: _tafsirFontSize,
                height: 1.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingView(MushafThemeData theme, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: theme.ornamentPrimary),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView(
    MushafThemeData theme,
    String message, {
    required VoidCallback onRetry,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: theme.secondaryTextColor,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 13.5,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.ornamentPrimary,
                side: BorderSide(color: theme.ornamentPrimary),
              ),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                tr(tr('إعادة المحاولة', 'Retry'), 'Retry'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
