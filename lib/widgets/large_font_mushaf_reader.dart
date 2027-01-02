import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/hizb_quarters_data.dart';
import '../l10n/l10n.dart';
import '../models/khatma_models.dart';
import '../models/mushaf_models.dart';
import '../services/font_loader_service.dart';
import '../services/tajweed_service.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';
import 'surah_header_banner.dart';

/// Vision-impaired Large-Font Accessibility Mode reader:
/// 1. Very large Quranic calligraphy (~3–4 words per line by default, with
///    Large / Extra Large / Huge presets).
/// 2. Each Ayah enclosed in its own soft light-blue shaded rounded block
///    (and calm high-contrast navy in Dark Mode) so verse boundaries stay
///    unmistakable.
/// 3. Zero side borders — page boundaries appear strictly as crisp double
///    horizontal lines with a centered page badge.
/// 4. Continuous bi-directional vertical scrolling across all 604 pages via
///    a centered `CustomScrollView`, enabling instant O(1) jumps to any page.
class LargeFontMushafReader extends StatefulWidget {
  final MushafController controller;
  final VoidCallback onCenterTap;
  final void Function(LineWord word)? onWordTap;
  final void Function(LineWord word)? onVerseMarkerTap;
  final void Function(List<({KhatmaRecord khatma, int slotNumber})> matches)?
  onKhatmaBadgeTap;
  final void Function(String verseKey, LineWord? tappedWord)? onAyahLongPress;
  final VoidCallback? onCompleteKhatmaTap;

  const LargeFontMushafReader({
    super.key,
    required this.controller,
    required this.onCenterTap,
    this.onWordTap,
    this.onVerseMarkerTap,
    this.onKhatmaBadgeTap,
    this.onAyahLongPress,
    this.onCompleteKhatmaTap,
  });

  @override
  State<LargeFontMushafReader> createState() => _LargeFontMushafReaderState();
}

class _LargeFontMushafReaderState extends State<LargeFontMushafReader> {
  static const Duration _doubleTapWindow = Duration(milliseconds: 340);
  static const Duration _singleTapHudDelay = Duration(milliseconds: 260);

  late int _anchorPage;
  int _scrollEpoch = 0;
  late ScrollController _scrollController;
  final Key _centerKey = const ValueKey<String>('large_font_center_sliver');
  final Map<int, GlobalKey> _pageKeys = <int, GlobalKey>{};

  bool _isJumping = false;
  DateTime? _lastSyncCheck;

  Timer? _pendingHudToggleTimer;
  String? _lastTappedWordLocation;
  DateTime? _lastWordTapAt;

  @override
  void initState() {
    super.initState();
    _anchorPage = widget.controller.currentPage.clamp(1, 604);
    _scrollController = ScrollController()..addListener(_onScroll);
    widget.controller.largeFontJumpHandler = _jumpToPage;
  }

  @override
  void dispose() {
    if (widget.controller.largeFontJumpHandler == _jumpToPage) {
      widget.controller.largeFontJumpHandler = null;
    }
    _pendingHudToggleTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForPage(int pageNumber) {
    return _pageKeys.putIfAbsent(
      pageNumber,
      () => GlobalKey(debugLabel: 'lf_page_$pageNumber'),
    );
  }

  void _jumpToPage(int targetPage) {
    final clamped = targetPage.clamp(1, 604);
    _isJumping = true;
    final oldController = _scrollController;
    setState(() {
      _anchorPage = clamped;
      _scrollEpoch++;
      _pageKeys.clear();
      _scrollController = ScrollController()..addListener(_onScroll);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldController.removeListener(_onScroll);
      oldController.dispose();
      _isJumping = false;
    });
  }

  void _onScroll() {
    if (_isJumping || !mounted) return;
    final now = DateTime.now();
    if (_lastSyncCheck != null &&
        now.difference(_lastSyncCheck!).inMilliseconds < 120) {
      return;
    }
    _lastSyncCheck = now;
    _syncVisiblePage();
  }

  void _syncVisiblePage() {
    if (!mounted) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final viewportTop = renderBox.localToGlobal(Offset.zero).dy;
    final probeY = viewportTop + math.min(180.0, renderBox.size.height * 0.28);

    int? bestPage;
    double bestDist = double.infinity;

    for (final entry in _pageKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;

      if (probeY >= top && probeY <= bottom) {
        bestPage = entry.key;
        break;
      }
      final dist = probeY < top ? (top - probeY) : (probeY - bottom);
      if (dist < bestDist) {
        bestDist = dist;
        bestPage = entry.key;
      }
    }

    if (bestPage != null && bestPage != widget.controller.currentPage) {
      widget.controller.onPageChanged(bestPage - 1);
    }
  }

  void _cancelPendingTap() {
    _pendingHudToggleTimer?.cancel();
    _pendingHudToggleTimer = null;
    _lastTappedWordLocation = null;
    _lastWordTapAt = null;
  }

  void _handleWordTapCandidate(LineWord word) {
    if (!widget.controller.enableSingleTapWordPronunciation) {
      widget.onCenterTap();
      return;
    }
    final now = DateTime.now();
    final isDoubleTap =
        _lastTappedWordLocation == word.location &&
        _lastWordTapAt != null &&
        now.difference(_lastWordTapAt!) <= _doubleTapWindow;

    _pendingHudToggleTimer?.cancel();
    _pendingHudToggleTimer = null;

    if (isDoubleTap) {
      _lastTappedWordLocation = null;
      _lastWordTapAt = null;
      HapticFeedback.selectionClick();
      widget.onWordTap?.call(word);
      return;
    }

    _lastTappedWordLocation = word.location;
    _lastWordTapAt = now;
    _pendingHudToggleTimer = Timer(_singleTapHudDelay, () {
      _pendingHudToggleTimer = null;
      if (!mounted) return;
      _lastTappedWordLocation = null;
      _lastWordTapAt = null;
      widget.onCenterTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final currentPage = widget.controller.currentPage;
    final currentPageData = widget.controller.getCachedPageData(currentPage);
    final surahTitle = _surahTitleForPage(currentPage, currentPageData);
    final juzNum = currentPageData?.info.juzNumber ?? _juzForPage(currentPage);

    final int pagesAbove = _anchorPage - 1;
    final int pagesFromAnchor = 604 - _anchorPage + 1;

    return Container(
      color: theme.pageBackground,
      child: Column(
        children: [
          // Slim sticky top bar (Surah name on right, Juz • Page on left)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onCenterTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 9),
              decoration: BoxDecoration(
                color: theme.pageBackground,
                border: Border(
                  bottom: BorderSide(
                    color: theme.ornamentPrimary.withValues(alpha: 0.28),
                    width: 1.0,
                  ),
                ),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        surahTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      tr(
                        'الجزء ${ArabicUtils.toArabicDigits(juzNum)} • صفحة ${ArabicUtils.toArabicDigits(currentPage)}',
                        'Juz $juzNum • Page $currentPage',
                        'پارہ ${ArabicUtils.toArabicDigits(juzNum)} • صفحہ ${ArabicUtils.toArabicDigits(currentPage)}',
                      ),
                      style: TextStyle(
                        color: theme.secondaryTextColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Continuous bi-directional scroll view across all 604 pages
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double maxCardWidth = math.min(
                  constraints.maxWidth,
                  660.0,
                );
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (_pendingHudToggleTimer == null) {
                      widget.onCenterTap();
                    }
                  },
                  child: CustomScrollView(
                    key: ValueKey<int>(_scrollEpoch),
                    controller: _scrollController,
                    center: _centerKey,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      if (pagesAbove > 0)
                        SliverList(
                          delegate: SliverChildBuilderDelegate((context, idx) {
                            final pageNumber = _anchorPage - 1 - idx;
                            return _buildCenteredPageSliverItem(
                              pageNumber,
                              maxCardWidth,
                            );
                          }, childCount: pagesAbove),
                        ),
                      SliverList(
                        key: _centerKey,
                        delegate: SliverChildBuilderDelegate((context, idx) {
                          final pageNumber = _anchorPage + idx;
                          return _buildCenteredPageSliverItem(
                            pageNumber,
                            maxCardWidth,
                          );
                        }, childCount: pagesFromAnchor),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredPageSliverItem(int pageNumber, double maxCardWidth) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxCardWidth),
        child: _LargeFontPageSection(
          key: _keyForPage(pageNumber),
          pageNumber: pageNumber,
          controller: widget.controller,
          viewportWidth: maxCardWidth,
          onWordTapCandidate: _handleWordTapCandidate,
          onVerseMarkerTap: (word) {
            _cancelPendingTap();
            widget.onVerseMarkerTap?.call(word);
          },
          onKhatmaBadgeTap: widget.onKhatmaBadgeTap,
          onAyahLongPress: (verseKey, word) {
            _cancelPendingTap();
            HapticFeedback.mediumImpact();
            widget.onAyahLongPress?.call(verseKey, word);
          },
          onCompleteKhatmaTap: widget.onCompleteKhatmaTap,
        ),
      ),
    );
  }

  String _surahTitleForPage(int page, MushafPageData? cached) {
    if (cached != null) {
      if (L10n.isEn && cached.info.surahNamesEnglish.isNotEmpty) {
        return cached.info.surahNamesEnglish;
      }
      if (cached.info.surahNamesArabic.isNotEmpty) {
        return cached.info.surahNamesArabic;
      }
    }
    final surahs = widget.controller.surahs;
    for (int i = surahs.length - 1; i >= 0; i--) {
      if (page >= surahs[i].startPage) {
        return tr(
          'سورة ${surahs[i].nameArabic}',
          'Surah ${surahs[i].nameEnglish}',
          'سورۃ ${surahs[i].nameArabic}',
        );
      }
    }
    return tr('القرآن الكريم', 'The Holy Quran', 'قرآنِ مجید');
  }

  int _juzForPage(int page) {
    for (int i = widget.controller.juzs.length - 1; i >= 0; i--) {
      if (page >= widget.controller.juzs[i].startPage) {
        return widget.controller.juzs[i].id;
      }
    }
    return 1;
  }
}

/// Ordered block inside a single page rendered in Large-Font Mode.
sealed class _LargeFontBlock {
  const _LargeFontBlock();
}

class _SurahHeaderBlock extends _LargeFontBlock {
  final int surahId;
  final String headerText;
  const _SurahHeaderBlock({required this.surahId, required this.headerText});
}

class _BasmalaBlock extends _LargeFontBlock {
  const _BasmalaBlock();
}

class _AyahCardBlock extends _LargeFontBlock {
  final String verseKey;
  final int surahId;
  final int ayahNumber;
  final List<LineWord> words;

  const _AyahCardBlock({
    required this.verseKey,
    required this.surahId,
    required this.ayahNumber,
    required this.words,
  });
}

class _LargeFontPageSection extends StatefulWidget {
  final int pageNumber;
  final MushafController controller;
  final double viewportWidth;
  final void Function(LineWord word) onWordTapCandidate;
  final void Function(LineWord word) onVerseMarkerTap;
  final void Function(List<({KhatmaRecord khatma, int slotNumber})> matches)?
  onKhatmaBadgeTap;
  final void Function(String verseKey, LineWord? word) onAyahLongPress;
  final VoidCallback? onCompleteKhatmaTap;

  const _LargeFontPageSection({
    super.key,
    required this.pageNumber,
    required this.controller,
    required this.viewportWidth,
    required this.onWordTapCandidate,
    required this.onVerseMarkerTap,
    this.onKhatmaBadgeTap,
    required this.onAyahLongPress,
    this.onCompleteKhatmaTap,
  });

  @override
  State<_LargeFontPageSection> createState() => _LargeFontPageSectionState();
}

class _LargeFontPageSectionState extends State<_LargeFontPageSection> {
  Future<MushafPageData>? _loadFuture;
  MushafPageData? _pageData;
  int? _tajweedLoadingPage;

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  @override
  void didUpdateWidget(covariant _LargeFontPageSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _initLoad();
    } else {
      _ensureTajweedLoadedIfNeeded();
    }
  }

  void _initLoad() {
    final cached = widget.controller.getCachedPageData(widget.pageNumber);
    final fontReady = QpcFontLoaderService.instance.isPageFontLoaded(
      widget.pageNumber,
    );
    if (cached != null && fontReady) {
      _pageData = cached;
      _loadFuture = null;
      _ensureTajweedLoadedIfNeeded();
    } else {
      _pageData = cached;
      _loadFuture = widget.controller.loadPageAndFont(widget.pageNumber).then((
        data,
      ) {
        if (mounted) {
          setState(() {
            _pageData = data;
          });
        }
        return data;
      });
    }
  }

  void _ensureTajweedLoadedIfNeeded() {
    if (!widget.controller.tajweedColorsEnabled) return;
    final page = widget.pageNumber;
    if (TajweedService.instance.getCachedTajweedForPage(page) != null) return;
    if (_tajweedLoadingPage == page) return;
    _tajweedLoadingPage = page;
    TajweedService.instance.getTajweedForPage(page).then((_) {
      if (!mounted) return;
      if (_tajweedLoadingPage == page) _tajweedLoadingPage = null;
      setState(() {});
    });
  }

  List<_LargeFontBlock> _buildBlocks(MushafPageData data) {
    final blocks = <_LargeFontBlock>[];
    String? currentVerseKey;
    int currentSurahId = 1;
    int currentAyahNum = 1;
    List<LineWord> currentWords = <LineWord>[];

    void flushAyah() {
      if (currentVerseKey != null && currentWords.isNotEmpty) {
        blocks.add(
          _AyahCardBlock(
            verseKey: currentVerseKey!,
            surahId: currentSurahId,
            ayahNumber: currentAyahNum,
            words: List<LineWord>.unmodifiable(currentWords),
          ),
        );
      }
      currentVerseKey = null;
      currentWords = <LineWord>[];
    }

    for (final line in data.lines) {
      if (line.isSurahHeader) {
        flushAyah();
        blocks.add(
          _SurahHeaderBlock(
            surahId: line.surahId ?? 1,
            headerText: line.headerText ?? '',
          ),
        );
      } else if (line.isBasmala) {
        flushAyah();
        blocks.add(const _BasmalaBlock());
      } else if (line.isText) {
        for (final word in line.words) {
          if (currentVerseKey != word.verseKey) {
            flushAyah();
            currentVerseKey = word.verseKey;
            currentSurahId = word.surahId;
            currentAyahNum = word.ayahNumber;
          }
          currentWords.add(word);
        }
      }
    }
    flushAyah();
    return blocks;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final data = _pageData;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        10,
        widget.pageNumber == 1 ? 12 : 4,
        10,
        widget.pageNumber == 604 ? 32 : 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Page border shown ONLY as clean double horizontal lines between pages
          if (widget.pageNumber > 1)
            _DoubleLinePageDivider(
              pageNumber: widget.pageNumber,
              theme: theme,
              isBookmarked: widget.controller.isPageBookmarked(
                widget.pageNumber,
              ),
            ),

          if (data == null)
            FutureBuilder<MushafPageData>(
              future: _loadFuture,
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  return _buildPageContent(snapshot.data!, theme);
                }
                return SizedBox(
                  height: 260,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: theme.ornamentPrimary,
                    ),
                  ),
                );
              },
            )
          else
            _buildPageContent(data, theme),
        ],
      ),
    );
  }

  Widget _buildPageContent(MushafPageData data, MushafThemeData theme) {
    final blocks = _buildBlocks(data);
    final division = mushafDivisionByPage[widget.pageNumber];
    final tajweedPageMap = widget.controller.tajweedColorsEnabled
        ? TajweedService.instance.getCachedTajweedForPage(widget.pageNumber)
        : null;
    final fontSizeLevel = widget.controller.largeFontSizeLevel;
    final isIndoPak = widget.controller.isIndoPakScript;
    final useTajweed =
        widget.controller.tajweedColorsEnabled && tajweedPageMap != null;
    final useQcf4 =
        !isIndoPak &&
        !useTajweed &&
        QpcFontLoaderService.instance.isPageFontLoaded(widget.pageNumber);

    // Responsive sizing: matches ~3-4 words/line cleanly on standard phones
    // (width ~390-430) and scales gently on narrow/wide screens.
    final double widthRatio = (widget.viewportWidth / 400.0).clamp(0.84, 1.18);
    final double qcfFontSize = fontSizeLevel.qcfFontSize * widthRatio;
    final double textFontSize = fontSizeLevel.textFontSize * widthRatio;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 11),
          switch (blocks[i]) {
            _SurahHeaderBlock(:final surahId, :final headerText) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SizedBox(
                height: 58,
                child: SurahHeaderBanner(
                  surahId: surahId,
                  headerText: headerText,
                  surahInfo: widget.controller.getSurahById(surahId),
                  theme: theme,
                  openingSpreadStyle: true,
                ),
              ),
            ),
            _BasmalaBlock() => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Center(
                child: Text(
                  '\uE000',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: 'QPC1BSML',
                    fontSize: (qcfFontSize * 0.92).clamp(32.0, 52.0),
                    height: 1.15,
                    color: theme.glyphColor,
                  ),
                ),
              ),
            ),
            _AyahCardBlock(
              :final verseKey,
              :final surahId,
              :final ayahNumber,
              :final words,
            ) =>
              _buildAyahCard(
                verseKey: verseKey,
                surahId: surahId,
                ayahNumber: ayahNumber,
                words: words,
                theme: theme,
                useQcf4: useQcf4,
                isIndoPak: isIndoPak,
                tajweedData: useTajweed ? tajweedPageMap[verseKey] : null,
                qcfFontSize: qcfFontSize,
                textFontSize: textFontSize,
                divisionMarker:
                    (division != null &&
                        division.surahId == surahId &&
                        division.ayahNumber == ayahNumber)
                    ? division
                    : null,
              ),
          },
        ],

        // Page 604 Complete Active Khatma CTA
        if (widget.pageNumber == 604 &&
            widget.controller.activeKhatmas.isNotEmpty &&
            widget.onCompleteKhatmaTap != null) ...[
          const SizedBox(height: 18),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2B8A62),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: widget.onCompleteKhatmaTap,
            icon: const Icon(Icons.workspace_premium_rounded, size: 24),
            label: Text(
              tr(
                'إتمام الختمة وإصدار الشهادة',
                'Complete Khatma & Issue Certificate',
                'ختمہ مکمل کریں اور سرٹیفکیٹ حاصل کریں',
              ),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAyahCard({
    required String verseKey,
    required int surahId,
    required int ayahNumber,
    required List<LineWord> words,
    required MushafThemeData theme,
    required bool useQcf4,
    required bool isIndoPak,
    required AyahTajweedData? tajweedData,
    required double qcfFontSize,
    required double textFontSize,
    required MushafDivisionMarker? divisionMarker,
  }) {
    final isDark = theme.isDark;
    final isBookmarked = widget.controller.isAyahBookmarked(verseKey);
    final bookmarkColor = isBookmarked
        ? widget.controller.highlightColorForAyah(verseKey)
        : null;
    final khatmaMatches = widget.controller.activeKhatmasAtVerse(verseKey);
    final hasKhatmaMark = khatmaMatches.isNotEmpty;
    final isPlayingAyah = widget.controller.playingAyahVerseKey == verseKey;
    final isSelectedAyah = widget.controller.selectedVerseKey == verseKey;
    final activeWordLoc = widget.controller.selectedWordLocation;

    // Default very light blue shaded background (and high-contrast navy in dark mode)
    Color cardBg = isDark ? const Color(0xFF122233) : const Color(0xFFE8F4FD);
    Color cardBorder = isDark
        ? const Color(0xFF244566)
        : const Color(0xFFC5E0F6);
    double borderWidth = 1.5;

    if (hasKhatmaMark) {
      cardBg = isDark
          ? const Color(0xFF122B22)
          : const Color(0xFFE2F5EB);
      cardBorder = const Color(0xFF2B8A62);
      borderWidth = 2.0;
    } else if (bookmarkColor != null) {
      cardBg = Color.alphaBlend(
        bookmarkColor.withValues(alpha: isDark ? 0.24 : 0.16),
        theme.pageBackground,
      );
      cardBorder = bookmarkColor.withValues(alpha: 0.85);
      borderWidth = 1.9;
    } else if (isPlayingAyah || isSelectedAyah) {
      cardBg = Color.alphaBlend(
        theme.ornamentPrimary.withValues(alpha: isDark ? 0.24 : 0.16),
        cardBg,
      );
      cardBorder = theme.ornamentPrimary;
      borderWidth = 2.0;
    }

    final Color textColor = isDark
        ? const Color(0xFFF7F5EF)
        : const Color(0xFF10161E);
    final Color verseMarkerColor = isDark
        ? const Color(0xFF78C3F5)
        : const Color(0xFF1D6E9E);
    final FontWeight fontWeight = widget.controller.boldQuranFont
        ? FontWeight.w600
        : FontWeight.w400;

    final String pageFont = QpcFontLoaderService.fontFamilyForPage(
      widget.pageNumber,
    );

    // Pair trailing standalone verse marker with the preceding word so verse
    // medallions are never orphaned alone on a line.
    final wordWidgets = <Widget>[];
    int i = 0;
    while (i < words.length) {
      final w = words[i];
      final bool hasNextStandaloneMarker =
          i + 1 < words.length && words[i + 1].isStandaloneVerseMarker;
      if (hasNextStandaloneMarker) {
        final markerWord = words[i + 1];
        wordWidgets.add(
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              _buildSingleWordWidget(
                word: w,
                verseKey: verseKey,
                pageFont: pageFont,
                useQcf4: useQcf4,
                isIndoPak: isIndoPak,
                tajweedData: tajweedData,
                qcfFontSize: qcfFontSize,
                textFontSize: textFontSize,
                textColor: textColor,
                verseMarkerColor: verseMarkerColor,
                fontWeight: fontWeight,
                isActiveWord: activeWordLoc == w.location,
                theme: theme,
              ),
              const SizedBox(width: 4),
              _buildSingleWordWidget(
                word: markerWord,
                verseKey: verseKey,
                pageFont: pageFont,
                useQcf4: useQcf4,
                isIndoPak: isIndoPak,
                tajweedData: tajweedData,
                qcfFontSize: qcfFontSize,
                textFontSize: textFontSize,
                textColor: textColor,
                verseMarkerColor: verseMarkerColor,
                fontWeight: fontWeight,
                isActiveWord: false,
                theme: theme,
              ),
            ],
          ),
        );
        i += 2;
      } else {
        wordWidgets.add(
          _buildSingleWordWidget(
            word: w,
            verseKey: verseKey,
            pageFont: pageFont,
            useQcf4: useQcf4,
            isIndoPak: isIndoPak,
            tajweedData: tajweedData,
            qcfFontSize: qcfFontSize,
            textFontSize: textFontSize,
            textColor: textColor,
            verseMarkerColor: verseMarkerColor,
            fontWeight: fontWeight,
            isActiveWord: activeWordLoc == w.location,
            theme: theme,
          ),
        );
        i += 1;
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => widget.onAyahLongPress(verseKey, null),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder, width: borderWidth),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.28)
                  : const Color(0xFF266CA8).withValues(alpha: 0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasKhatmaMark || divisionMarker != null) ...[
              Directionality(
                textDirection: TextDirection.rtl,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (divisionMarker != null)
                        _buildDivisionChip(divisionMarker, theme),
                      if (hasKhatmaMark)
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () =>
                              widget.onKhatmaBadgeTap?.call(khatmaMatches),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F7A53),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.flag_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  widget.controller.hasMultipleActiveKhatmas
                                      ? khatmaMatches
                                            .map(
                                              (m) =>
                                                  '(${L10n.n(m.slotNumber)}) ${m.khatma.displayTitle}',
                                            )
                                            .join(' • ')
                                      : khatmaMatches.first.khatma.displayTitle,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                direction: Axis.horizontal,
                textDirection: TextDirection.rtl,
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6.0,
                runSpacing: 2.0,
                children: wordWidgets,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivisionChip(
    MushafDivisionMarker marker,
    MushafThemeData theme,
  ) {
    final label = switch (marker.kind) {
      MushafDivisionKind.juzStart => tr(
        'الجزء ${ArabicUtils.toArabicDigits(marker.juzNumber)}',
        'Juz ${marker.juzNumber}',
        'پارہ ${ArabicUtils.toArabicDigits(marker.juzNumber)}',
      ),
      MushafDivisionKind.halfJuz => tr(
        'الحزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
        'Hizb ${marker.hizbNumber}',
        'حزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
      ),
      MushafDivisionKind.quarterHizb => tr(
        'ربع الحزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
        '¼ Hizb ${marker.hizbNumber}',
        'ربع حزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
      ),
      MushafDivisionKind.halfHizb => tr(
        'نصف الحزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
        '½ Hizb ${marker.hizbNumber}',
        'نصف حزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
      ),
      MushafDivisionKind.threeQuartersHizb => tr(
        'ثلاثة أرباع الحزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
        '¾ Hizb ${marker.hizbNumber}',
        'تین چوتھائی حزب ${ArabicUtils.toArabicDigits(marker.hizbNumber)}',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: theme.ornamentPrimary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.ornamentPrimary.withValues(alpha: 0.65),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 13,
            color: theme.ornamentPrimary,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: theme.ornamentPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleWordWidget({
    required LineWord word,
    required String verseKey,
    required String pageFont,
    required bool useQcf4,
    required bool isIndoPak,
    required AyahTajweedData? tajweedData,
    required double qcfFontSize,
    required double textFontSize,
    required Color textColor,
    required Color verseMarkerColor,
    required FontWeight fontWeight,
    required bool isActiveWord,
    required MushafThemeData theme,
  }) {
    final isStandaloneMarker = word.isStandaloneVerseMarker;

    Widget content;
    if (useQcf4) {
      if (isStandaloneMarker) {
        content = Text(
          word.qpcV1.trim(),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontFamily: pageFont,
            fontSize: qcfFontSize * 0.94,
            height: 1.48,
            color: verseMarkerColor,
            fontWeight: FontWeight.w400,
          ),
        );
      } else if (word.hasTrailingVerseMarker) {
        final markerGlyph = word.verseMarkerQpcV1;
        content = Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              word.wordOnlyQpcV1,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: pageFont,
                fontSize: qcfFontSize,
                height: 1.48,
                color: textColor,
                fontWeight: fontWeight,
              ),
            ),
            if (markerGlyph != null) ...[
              const SizedBox(width: 4),
              Text(
                markerGlyph,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: pageFont,
                  fontSize: qcfFontSize * 0.94,
                  height: 1.48,
                  color: verseMarkerColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ],
        );
      } else {
        content = Text(
          word.qpcV1,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontFamily: pageFont,
            fontSize: qcfFontSize,
            height: 1.48,
            color: textColor,
            fontWeight: fontWeight,
          ),
        );
      }
    } else if (tajweedData != null && !isStandaloneMarker) {
      final segs = tajweedData.wordSegmentsByNo[word.wordNumberInAyah];
      if (segs != null && segs.isNotEmpty) {
        content = RichText(
          textDirection: TextDirection.rtl,
          text: TextSpan(
            children: [
              for (final seg in segs)
                TextSpan(
                  text: seg.text,
                  style: TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: textFontSize,
                    height: 1.68,
                    color: seg.rule != null
                        ? seg.rule!.color(isDark: theme.isDark)
                        : textColor,
                    fontWeight: fontWeight,
                  ),
                ),
              if (word.hasTrailingVerseMarker)
                TextSpan(
                  text: ' ﴿${ArabicUtils.toArabicDigits(word.ayahNumber)}﴾',
                  style: TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: textFontSize * 0.88,
                    height: 1.68,
                    color: verseMarkerColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        );
      } else {
        content = Text(
          word.wordUthmani,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'UthmanicHafs',
            fontSize: textFontSize,
            height: 1.68,
            color: textColor,
            fontWeight: fontWeight,
          ),
        );
      }
    } else if (isStandaloneMarker) {
      content = Text(
        '﴿${ArabicUtils.toArabicDigits(word.ayahNumber)}﴾',
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: isIndoPak ? 'IndoPak' : 'UthmanicHafs',
          fontSize: textFontSize * 0.88,
          height: 1.68,
          color: verseMarkerColor,
          fontWeight: FontWeight.w700,
        ),
      );
    } else {
      content = Text(
        word.wordUthmani,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: isIndoPak ? 'IndoPak' : 'UthmanicHafs',
          fontSize: textFontSize,
          height: isIndoPak ? 1.85 : 1.68,
          color: textColor,
          fontWeight: fontWeight,
        ),
      );
    }

    if (isActiveWord) {
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: theme.ornamentPrimary.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.ornamentPrimary, width: 1.2),
        ),
        child: content,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isStandaloneMarker
          ? () => widget.onVerseMarkerTap(word)
          : () => widget.onWordTapCandidate(word),
      onLongPress: () => widget.onAyahLongPress(
        verseKey,
        isStandaloneMarker ? null : word,
      ),
      child: content,
    );
  }
}

/// Clean horizontal double-line page separator shown between pages in
/// Large-Font Accessibility Mode (replacing full rectangular page borders).
class _DoubleLinePageDivider extends StatelessWidget {
  final int pageNumber;
  final MushafThemeData theme;
  final bool isBookmarked;

  const _DoubleLinePageDivider({
    required this.pageNumber,
    required this.theme,
    required this.isBookmarked,
  });

  @override
  Widget build(BuildContext context) {
    final Color primaryLine = theme.ornamentPrimary;
    final Color secondaryLine = theme.ornamentPrimary.withValues(alpha: 0.65);

    Widget buildDoubleRule() {
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 2.0,
              decoration: BoxDecoration(
                color: primaryLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 3.5),
            Container(
              height: 1.4,
              decoration: BoxDecoration(
                color: secondaryLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            buildDoubleRule(),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: theme.ornamentFill,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: theme.ornamentPrimary.withValues(alpha: 0.72),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isBookmarked) ...[
                    Icon(
                      Icons.bookmark_rounded,
                      size: 14,
                      color: theme.bookmarkRibbon,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    tr(
                      'صفحة ${ArabicUtils.toArabicDigits(pageNumber)}',
                      'Page $pageNumber',
                      'صفحہ ${ArabicUtils.toArabicDigits(pageNumber)}',
                    ),
                    style: TextStyle(
                      color: theme.ornamentPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            buildDoubleRule(),
          ],
        ),
      ),
    );
  }
}
