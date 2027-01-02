import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../l10n/l10n.dart';
import '../models/khatma_models.dart';
import '../models/mushaf_models.dart';
import '../services/database_service.dart';
import '../services/font_loader_service.dart';
import '../services/irab_service.dart';
import '../services/khatma_service.dart';
import '../services/mushaf_system_service.dart';
import '../services/quran_audio_service.dart';
import '../services/smart_search_service.dart';
import '../services/tajweed_service.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';

/// Quran script style: Madinah Uthmani (15-line QPC) or Indo-Pak Nastaleeq.
enum MushafScript { uthmani, indoPak }

/// Font size presets inside Large-Font Accessibility Mode (for vision-impaired readers).
enum LargeFontSizeLevel {
  large(qcfFontSize: 38.0, textFontSize: 33.0),
  extraLarge(qcfFontSize: 44.0, textFontSize: 38.0),
  huge(qcfFontSize: 52.0, textFontSize: 45.0);

  final double qcfFontSize;
  final double textFontSize;

  const LargeFontSizeLevel({
    required this.qcfFontSize,
    required this.textFontSize,
  });

  String get label => switch (this) {
    LargeFontSizeLevel.large => tr('كبير', 'Large', 'بڑا'),
    LargeFontSizeLevel.extraLarge => tr('كبير جداً', 'Extra Large', 'بہت بڑا'),
    LargeFontSizeLevel.huge => tr('ضخم', 'Huge', 'انتہائی بڑا'),
  };

  String get wordsHint => switch (this) {
    LargeFontSizeLevel.large => tr('٤–٥ كلمات', '4–5 words', '٤–٥ الفاظ'),
    LargeFontSizeLevel.extraLarge => tr('٣–٤ كلمات', '3–4 words', '٣–٤ الفاظ'),
    LargeFontSizeLevel.huge => tr('٢–٣ كلمات', '2–3 words', '٢–٣ الفاظ'),
  };
}

/// Controls how pages are navigated in the Mushaf reader.
enum MushafScrollMode {
  sideFlip(icon: Icons.swipe_rounded),
  verticalContinuous(icon: Icons.swap_vert_rounded),
  verticalSnap(icon: Icons.vertical_align_center_rounded);

  final IconData icon;
  const MushafScrollMode({required this.icon});

  String get title => switch (this) {
    MushafScrollMode.sideFlip => tr(
      'قلب الصفحات جانبياً',
      'Side flip',
      'صفحات دائیں بائیں پلٹنا',
    ),
    MushafScrollMode.verticalContinuous => tr(
      'تمرير عمودي مستمر',
      'Continuous vertical scroll',
      'مسلسل عمودی اسکرول',
    ),
    MushafScrollMode.verticalSnap => tr(
      'تمرير عمودي مع محاذاة الحواف',
      'Vertical Scroll with snap to edge',
      'کنارے سے جڑنے والا عمودی اسکرول',
    ),
  };

  String get subtitle => switch (this) {
    MushafScrollMode.sideFlip => tr(
      'تصفح المصحف بقلب الصفحات من اليمين لليسار (الافتراضي)',
      'Flip pages horizontally from side to side (default)',
      'صفحات کو دائیں سے بائیں پلٹیں (ڈیفالٹ)',
    ),
    MushafScrollMode.verticalContinuous => tr(
      'تمرير حر وسلس للأعلى والأسفل عبر صفحات المصحف',
      'Free, smooth up/down scrolling across Mushaf pages',
      'صفحات کے درمیان اوپر نیچے آزاد اور ہموار اسکرولنگ',
    ),
    MushafScrollMode.verticalSnap => tr(
      'تمرير عمودي سلس يستقر تلقائياً عند حافة الصفحة',
      'Smooth vertical scrolling that snaps cleanly to page edges',
      'ہموار عمودی اسکرولنگ جو خودکار طور پر صفحے کے کنارے پر رکتی ہے',
    ),
  };
}

/// Controls how the 15-line Uthmani Mushaf page is sized/zoomed.
/// All modes strictly preserve the 15-line Madinah Mushaf page & line breaks.
enum MushafFontScaleMode {
  standard(
    scaleFactor: 1.0,
    heightMultiplier: 1.0,
    arabicTitle: 'قياسي (كامل الصفحة)',
    arabicSubtitle: 'عرض الـ ١٥ سطراً كاملة على الشاشة بدون تمرير',
    badgeText: '١٠٠٪',
    icon: Icons.fit_screen_rounded,
  ),
  large(
    scaleFactor: 1.24,
    heightMultiplier: 1.55,
    arabicTitle: 'كبير',
    arabicSubtitle: 'تكبير حقيقي لحجم خط المصحف مع تمرير عمودي سلس',
    badgeText: '١٢٥٪',
    icon: Icons.text_increase_rounded,
  ),
  extraLarge(
    scaleFactor: 1.48,
    heightMultiplier: 2.15,
    arabicTitle: 'كبير جداً',
    arabicSubtitle: 'خط كبير وواضح جداً مع الحفاظ على حدود كل صفحة',
    badgeText: '١٥٠٪',
    icon: Icons.format_size_rounded,
  ),
  pinchToZoom(
    scaleFactor: 1.0,
    heightMultiplier: 1.0,
    arabicTitle: 'تكبير حر باللمس (Pinch-to-Zoom)',
    arabicSubtitle: 'استخدم إصبعين لتكبير وتصغير الصفحة بحرية تامة',
    badgeText: 'حر  pinch',
    icon: Icons.pinch_rounded,
  );

  /// Localized (Arabic/English) title for the active app language.
  String get title => tr(arabicTitle, switch (this) {
    MushafFontScaleMode.standard => 'Standard (full page)',
    MushafFontScaleMode.large => 'Large',
    MushafFontScaleMode.extraLarge => 'Extra large',
    MushafFontScaleMode.pinchToZoom => 'Free pinch-to-zoom',
  });

  /// Localized (Arabic/English) subtitle for the active app language.
  String get subtitle => tr(arabicSubtitle, switch (this) {
    MushafFontScaleMode.standard =>
      'Shows all 15 lines on screen without scrolling',
    MushafFontScaleMode.large =>
      'Enlarged Mushaf font with smooth vertical scrolling',
    MushafFontScaleMode.extraLarge =>
      'Extra-large, clear font while keeping each page boundary',
    MushafFontScaleMode.pinchToZoom =>
      'Use two fingers to zoom the page freely',
  });

  String get badge => tr(badgeText, switch (this) {
    MushafFontScaleMode.pinchToZoom => 'Free pinch',
    _ =>
      badgeText
          .replaceAll('٪', '%')
          .replaceAllMapped(
            RegExp(r'[٠-٩]'),
            (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
          ),
  });

  final double scaleFactor;
  final double heightMultiplier;
  final String arabicTitle;
  final String arabicSubtitle;
  final String badgeText;
  final IconData icon;

  const MushafFontScaleMode({
    required this.scaleFactor,
    required this.heightMultiplier,
    required this.arabicTitle,
    required this.arabicSubtitle,
    required this.badgeText,
    required this.icon,
  });
}

class MushafController extends ChangeNotifier {
  static const String _prefLastReadPage = 'mushaf_last_read_page';
  static const String _prefThemeIndex = 'mushaf_theme_index';
  static const String _prefFontScaleModeIndex = 'mushaf_font_scale_mode_index';
  static const String _prefKeepScreenAwake = 'mushaf_keep_screen_awake';
  static const String _prefShowLastPageKhatmaButton =
      'mushaf_show_last_page_khatma_button';
  static const String _prefSingleTapWordPronunciation =
      'mushaf_single_tap_word_pronunciation';
  static const String _prefShownSingleTapWordIntro =
      'mushaf_shown_single_tap_word_intro';
  static const String _prefAutoPlayAyahAfterWord =
      'mushaf_auto_play_ayah_after_word';
  static const String _prefReciterIndex = 'mushaf_reciter_index';
  static const String _prefAskKhatmaOnStartup = 'mushaf_ask_khatma_on_startup';
  static const String _prefLanguage = 'mushaf_language'; // 'ar' | 'en' | 'ur'
  static const String _prefMushafScript =
      'mushaf_script'; // 'uthmani' | 'indopak'
  static const String _prefSavedHighlightIndex =
      'mushaf_saved_ayah_highlight_index';
  static const String _prefVerticalScroll = 'mushaf_vertical_scroll';
  static const String _prefScrollMode = 'mushaf_scroll_mode';
  static const String _prefSnapHaptic = 'mushaf_snap_haptic';
  static const String _prefAllowLandscape = 'mushaf_allow_landscape';
  static const String _prefBoldQuranFont = 'mushaf_bold_quran_font';
  static const String _prefTajweedColorsEnabled =
      'mushaf_tajweed_colors_enabled';
  static const String _prefShowPageBorder = 'mushaf_show_page_border';
  static const String _prefHasCompletedOnboarding =
      'mushaf_has_completed_onboarding';
  static const String _prefAppLaunchCount = 'mushaf_app_launch_count';
  static const String _prefRatePromptCompleted = 'mushaf_rate_prompt_completed';
  static const String _prefRatePromptTargetCount =
      'mushaf_rate_prompt_target_count';
  static const String _prefCertificateUserName = 'mushaf_certificate_user_name';
  static const String _prefLastSearchQuery = 'mushaf_last_search_query';
  static const String _prefAlMulkReminderEnabled =
      'mushaf_almulk_reminder_enabled';
  static const String _prefAlMulkReminderHour = 'mushaf_almulk_reminder_hour';
  static const String _prefAlMulkReminderMinute =
      'mushaf_almulk_reminder_minute';
  static const String _prefAlKahfReminderEnabled =
      'mushaf_alkahf_reminder_enabled';
  static const String _prefAlKahfReminderHour = 'mushaf_alkahf_reminder_hour';
  static const String _prefAlKahfReminderMinute =
      'mushaf_alkahf_reminder_minute';
  static const String _prefTwoPageSpread = 'mushaf_two_page_spread';
  static const String _prefOrnateTabletBorder = 'mushaf_ornate_tablet_border';
  static const String _prefSelectedActiveKhatmaId =
      'mushaf_selected_active_khatma_id';
  static const String _prefLargeFontMode = 'mushaf_large_font_mode';
  static const String _prefLargeFontSizeLevel = 'mushaf_large_font_size_level';

  /// Selectable highlight colors for saved (bookmarked) ayahs.
  static const List<({Color color, String ar, String en})>
  savedHighlightPalette = [
    (color: Color(0xFFD9A441), ar: 'ذهبي', en: 'Gold'),
    (color: Color(0xFF2B8A62), ar: 'أخضر', en: 'Green'),
    (color: Color(0xFF3A7BD5), ar: 'أزرق', en: 'Blue'),
    (color: Color(0xFFE07A9B), ar: 'وردي', en: 'Pink'),
    (color: Color(0xFF8E5BD0), ar: 'بنفسجي', en: 'Purple'),
    (color: Color(0xFFE67E3C), ar: 'برتقالي', en: 'Orange'),
    (color: Color(0xFF22A6B3), ar: 'فيروزي', en: 'Teal'),
  ];

  final DatabaseService _dbService = DatabaseService.instance;
  final QpcFontLoaderService _fontLoader = QpcFontLoaderService.instance;
  final KhatmaService _khatmaService = KhatmaService.instance;
  final QuranAudioService audioService = QuranAudioService.instance;

  SharedPreferences? _prefs;
  PageController? _pageController;

  bool _isInitialized = false;
  int _currentPage = 1;
  MushafThemeType _themeType = MushafThemeType.warmPaper;
  MushafFontScaleMode _fontScaleMode = MushafFontScaleMode.standard;
  bool _keepScreenAwake = true;
  bool _showLastPageKhatmaButton = true;
  bool _enableSingleTapWordPronunciation = true;
  bool _hasShownSingleTapIntroDialog = false;
  bool _autoPlayAyahAfterWord = false;
  bool _askKhatmaOnStartup = true;
  bool _languageChosen = false;
  int _savedHighlightIndex = 0;
  MushafScript _mushafScript = MushafScript.uthmani;
  bool _hasShownStartupSessionPrompt = false;
  QuranReciter _selectedReciter = QuranReciter.husaryMurattal;
  bool _isHudVisible = false;
  String? _selectedVerseKey;
  MushafScrollMode _scrollMode = MushafScrollMode.sideFlip;
  bool _snapHapticEnabled = true;
  bool _allowLandscape = true;
  bool _boldQuranFont = false;
  bool _tajweedColorsEnabled = false;
  bool _showPageBorder = false;
  bool _hasCompletedOnboarding = false;
  int _appLaunchCount = 0;
  bool _ratePromptCompleted = false;
  int _ratePromptTargetCount = 10;
  bool _hasCheckedRatePromptThisSession = false;
  String _certificateUserName = '';
  String _lastSearchQuery = '';
  DateTime? _lastSnapHapticAt;
  bool _alMulkReminderEnabled = false;
  int _alMulkReminderHour = 22;
  int _alMulkReminderMinute = 0;
  bool _alKahfReminderEnabled = false;
  int _alKahfReminderHour = 7;
  int _alKahfReminderMinute = 30;
  bool _twoPageSpreadOnLargeScreens = true;
  bool _ornateTabletBorderEnabled = true;
  bool _largeFontMode = false;
  LargeFontSizeLevel _largeFontSizeLevel = LargeFontSizeLevel.extraLarge;
  int? _selectedActiveKhatmaId;
  ({int page, int surahId})? _pendingDeepLinkSurah;

  /// Registered by the reader screen while Large-Font Accessibility Mode
  /// is active, so [goToPage] jumps straight to the target page.
  void Function(int page)? largeFontJumpHandler;

  /// Registered by the reader screen while the continuous vertical-scroll
  /// list is active, so [goToPage] can scroll it to a target page.
  void Function(int page)? verticalJumpHandler;

  /// Registered by the reader screen while single-page horizontal flip mode
  /// is active, so [goToPage] jumps cleanly even across portrait/landscape swaps.
  void Function(int page)? singlePageJumpHandler;

  /// Registered by the reader screen while two-page open-book spread mode
  /// is active (tablets, Android Fold, iPhone Duo), so [goToPage] jumps
  /// straight to the spread containing the target page.
  void Function(int page)? spreadJumpHandler;

  List<SurahInfo> _surahs = const <SurahInfo>[];
  List<JuzInfo> _juzs = const <JuzInfo>[];
  List<BookmarkItem> _bookmarks = const <BookmarkItem>[];
  List<KhatmaRecord> _khatmas = const <KhatmaRecord>[];
  final Set<int> _bookmarkedPages = <int>{};
  final Map<String, int?> _bookmarkedVerseColors = <String, int?>{};

  bool get isInitialized => _isInitialized;
  int get currentPage => _currentPage;
  MushafThemeType get themeType => _themeType;
  MushafThemeData get theme => MushafThemeData.fromType(_themeType);
  MushafFontScaleMode get fontScaleMode => _fontScaleMode;
  bool get keepScreenAwake => _keepScreenAwake;
  bool get boldQuranFont => _boldQuranFont;
  bool get tajweedColorsEnabled =>
      _tajweedColorsEnabled && _mushafScript == MushafScript.uthmani;
  bool get showPageBorder => _showPageBorder;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  String get certificateUserName => _certificateUserName;
  String get lastSearchQuery => _lastSearchQuery;

  bool get alMulkReminderEnabled => _alMulkReminderEnabled;
  int get alMulkReminderHour => _alMulkReminderHour;
  int get alMulkReminderMinute => _alMulkReminderMinute;

  bool get alKahfReminderEnabled => _alKahfReminderEnabled;
  int get alKahfReminderHour => _alKahfReminderHour;
  int get alKahfReminderMinute => _alKahfReminderMinute;
  bool get twoPageSpreadOnLargeScreens => _twoPageSpreadOnLargeScreens;
  bool get ornateTabletBorderEnabled => _ornateTabletBorderEnabled;
  bool get largeFontMode => _largeFontMode;
  LargeFontSizeLevel get largeFontSizeLevel => _largeFontSizeLevel;

  /// Consumes any cold-launch notification deep-link target (Surah Al-Mulk / Al-Kahf).
  ({int page, int surahId})? consumePendingDeepLinkSurah() {
    final target = _pendingDeepLinkSurah;
    _pendingDeepLinkSurah = null;
    return target;
  }

  /// Looks up a [JuzInfo] by its 1..30 ID.
  JuzInfo? getJuzById(int juzId) {
    for (final j in _juzs) {
      if (j.id == juzId) return j;
    }
    return null;
  }

  /// Returns the [JuzInfo] whose first verse begins on [pageNumber] (Juz 2..30),
  /// or `null` if no new Juz begins on that page.
  JuzInfo? getJuzStartingOnPage(int pageNumber) {
    if (pageNumber <= 1) return null;
    for (final j in _juzs) {
      if (j.startPage == pageNumber && j.id > 1) {
        return j;
      }
    }
    return null;
  }

  void setLastSearchQuery(String query) {
    final trimmed = query.trim();
    if (_lastSearchQuery == trimmed) return;
    _lastSearchQuery = trimmed;
    _prefs?.setString(_prefLastSearchQuery, trimmed);
  }

  /// True when the user has reached the target number of reading sessions
  /// (cold starts + foreground resumes, default every 10 sessions) and hasn't
  /// yet rated or permanently dismissed the prompt.
  bool get shouldShowRateAppDialog =>
      !_ratePromptCompleted &&
      !_hasCheckedRatePromptThisSession &&
      _appLaunchCount >= _ratePromptTargetCount;

  /// Always enabled (shown on Page 604 only when an active Khatma exists).
  bool get showLastPageKhatmaButton => true;
  bool get enableSingleTapWordPronunciation =>
      _enableSingleTapWordPronunciation;
  bool get hasShownSingleTapIntroDialog => _hasShownSingleTapIntroDialog;
  bool get autoPlayAyahAfterWord => _autoPlayAyahAfterWord;

  /// Always enabled: asks about Khatma on startup.
  bool get askKhatmaOnStartup => true;

  /// Active page scrolling mode (Side flip or Vertical scroll with snap).
  MushafScrollMode get scrollMode => _scrollMode;

  /// True when vertical scrolling is active.
  bool get verticalScroll => _scrollMode != MushafScrollMode.sideFlip;

  /// Snap-to-edge is always enabled whenever vertical scrolling is active.
  bool get verticalSnap => verticalScroll;

  /// Subtle haptic tick on page snap-to-edge is always enabled.
  bool get snapHapticEnabled => true;

  /// Rotate to a landscape (horizontal) layout when the phone is turned.
  bool get allowLandscape => _allowLandscape;

  /// False on the very first run, until the user picks a language.
  bool get languageChosen => _languageChosen;
  AppLanguage get language => L10n.language;
  bool get isEnglish => L10n.isEn;
  bool get isUrdu => L10n.isUr;
  MushafScript get mushafScript => _mushafScript;
  bool get isIndoPakScript => _mushafScript == MushafScript.indoPak;

  int get savedHighlightIndex => _savedHighlightIndex;

  /// Color used to highlight saved (bookmarked) ayahs on the page.
  Color get savedAyahHighlightColor =>
      savedHighlightPalette[_savedHighlightIndex].color;
  bool get hasShownStartupSessionPrompt => _hasShownStartupSessionPrompt;
  QuranReciter get selectedReciter => _selectedReciter;
  bool get isHudVisible => _isHudVisible;
  String? get selectedVerseKey => _selectedVerseKey;
  LineWord? get selectedWord => audioService.activeWord;
  String? get selectedWordLocation => audioService.activeWord?.location;
  String? get playingAyahVerseKey =>
      audioService.isPlayingAyah ? audioService.activeVerseKey : null;
  List<SurahInfo> get surahs => _surahs;
  List<JuzInfo> get juzs => _juzs;
  List<BookmarkItem> get bookmarks => _bookmarks;
  List<BookmarkItem> get pageBookmarks =>
      _bookmarks.where((b) => b.isPageBookmark).toList(growable: false);
  List<BookmarkItem> get ayahBookmarks =>
      _bookmarks.where((b) => b.isAyahBookmark).toList(growable: false);

  List<KhatmaRecord> get khatmas => _khatmas;

  /// All currently open/active Khatmas ordered ascending by serial number so
  /// open slot numbers (1, 2, 3...) stay stable when new Khatmas are added.
  List<KhatmaRecord> get activeKhatmas {
    final list = _khatmas.where((k) => k.isActive).toList();
    list.sort((a, b) => a.serialNumber.compareTo(b.serialNumber));
    return List<KhatmaRecord>.unmodifiable(list);
  }

  /// True when 2 or more Khatmas are open simultaneously (triggers circled
  /// slot-number badges on top of each green Khatma highlight).
  bool get hasMultipleActiveKhatmas => activeKhatmas.length >= 2;

  /// The currently focused active Khatma (persisted across sessions).
  /// Falls back cleanly to the first open Khatma if none is selected.
  KhatmaRecord? get activeKhatma {
    final open = activeKhatmas;
    if (open.isEmpty) return null;
    if (_selectedActiveKhatmaId != null) {
      for (final k in open) {
        if (k.id == _selectedActiveKhatmaId) return k;
      }
    }
    return open.first;
  }

  /// Returns the compact 1-based open-slot number (1, 2, 3...) for an active
  /// Khatma, or null if it is not currently active.
  int? openSlotNumberFor(int khatmaId) {
    final open = activeKhatmas;
    for (int i = 0; i < open.length; i++) {
      if (open[i].id == khatmaId) return i + 1;
    }
    return null;
  }

  /// Returns all open Khatmas whose current mark is [verseKey], paired with
  /// their compact 1-based open-slot numbers.
  List<({KhatmaRecord khatma, int slotNumber})> activeKhatmasAtVerse(
    String verseKey,
  ) {
    final open = activeKhatmas;
    final matches = <({KhatmaRecord khatma, int slotNumber})>[];
    for (int i = 0; i < open.length; i++) {
      final k = open[i];
      if (k.currentMark?.verseKey == verseKey) {
        matches.add((khatma: k, slotNumber: i + 1));
      }
    }
    return matches;
  }

  List<KhatmaRecord> get completedKhatmas =>
      _khatmas.where((k) => k.isCompleted).toList(growable: false);

  KhatmaProgressEntry? get currentKhatmaMark => activeKhatma?.currentMark;

  /// True if [verseKey] is the current mark of ANY open Khatma.
  bool isKhatmaCurrentVerse(String verseKey) {
    for (final k in _khatmas) {
      if (k.isActive && k.currentMark?.verseKey == verseKey) return true;
    }
    return false;
  }

  PageController get pageController {
    _pageController ??= PageController(initialPage: _currentPage - 1);
    return _pageController!;
  }

  MushafPageData? get currentPageData =>
      _dbService.getCachedPageData(_currentPage);

  SurahInfo? getSurahById(int id) {
    if (id < 1 || id > _surahs.length) return null;
    return _surahs[id - 1];
  }

  bool isPageBookmarked(int pageNumber) =>
      _bookmarkedPages.contains(pageNumber);

  bool get isCurrentPageBookmarked => _bookmarkedPages.contains(_currentPage);

  bool isAyahBookmarked(String verseKey) =>
      _bookmarkedVerseColors.containsKey(verseKey);

  /// Returns the specific highlight color that [verseKey] was saved with,
  /// falling back to the current default color only for unmigrated rows.
  Color highlightColorForAyah(String verseKey) {
    final storedArgb = _bookmarkedVerseColors[verseKey];
    if (storedArgb != null) return Color(storedArgb);
    return savedAyahHighlightColor;
  }

  Future<void> initialize() async {
    if (_isInitialized) return;

    audioService.addListener(_onAudioServiceChanged);

    _prefs = await SharedPreferences.getInstance();
    final savedPage = (_prefs?.getInt(_prefLastReadPage) ?? 1).clamp(1, 604);
    final savedThemeIdx = (_prefs?.getInt(_prefThemeIndex) ?? 0).clamp(
      0,
      MushafThemeType.values.length - 1,
    );
    final savedScaleIdx = (_prefs?.getInt(_prefFontScaleModeIndex) ?? 0).clamp(
      0,
      MushafFontScaleMode.values.length - 1,
    );
    final savedWake = _prefs?.getBool(_prefKeepScreenAwake) ?? true;
    final savedShowKhatmaBtn =
        _prefs?.getBool(_prefShowLastPageKhatmaButton) ?? true;
    final savedSingleTapWord =
        _prefs?.getBool(_prefSingleTapWordPronunciation) ?? true;
    final savedShownSingleTapIntro =
        _prefs?.getBool(_prefShownSingleTapWordIntro) ?? false;
    final savedAutoPlayAyah =
        _prefs?.getBool(_prefAutoPlayAyahAfterWord) ?? false;
    final savedAskKhatmaStartup =
        _prefs?.getBool(_prefAskKhatmaOnStartup) ?? true;
    final savedReciterIdx = (_prefs?.getInt(_prefReciterIndex) ?? 0).clamp(
      0,
      QuranReciter.values.length - 1,
    );

    _currentPage = savedPage;
    _themeType = MushafThemeType.values[savedThemeIdx];
    _fontScaleMode = MushafFontScaleMode.values[savedScaleIdx];
    _keepScreenAwake = savedWake;
    _showLastPageKhatmaButton = savedShowKhatmaBtn;
    _enableSingleTapWordPronunciation = savedSingleTapWord;
    _hasShownSingleTapIntroDialog = savedShownSingleTapIntro;
    _autoPlayAyahAfterWord = savedAutoPlayAyah;
    _askKhatmaOnStartup = savedAskKhatmaStartup;
    final savedLang = _prefs?.getString(_prefLanguage);
    _languageChosen = savedLang != null;
    _applyLanguage(switch (savedLang) {
      'en' => AppLanguage.english,
      'ur' => AppLanguage.urdu,
      _ => AppLanguage.arabic,
    });
    final savedScript = _prefs?.getString(_prefMushafScript);
    if (savedScript != null) {
      _mushafScript = savedScript == 'indopak'
          ? MushafScript.indoPak
          : MushafScript.uthmani;
    } else if (savedLang == 'ur') {
      _mushafScript = MushafScript.indoPak;
    }
    _savedHighlightIndex = (_prefs?.getInt(_prefSavedHighlightIndex) ?? 0)
        .clamp(0, savedHighlightPalette.length - 1);
    _selectedReciter = QuranReciter.values[savedReciterIdx];
    final savedScrollModeIdx = _prefs?.getInt(_prefScrollMode);
    if (savedScrollModeIdx != null) {
      _scrollMode =
          MushafScrollMode.values[savedScrollModeIdx.clamp(
            0,
            MushafScrollMode.values.length - 1,
          )];
    } else if (_prefs?.getBool(_prefVerticalScroll) ?? false) {
      _scrollMode = MushafScrollMode.verticalSnap;
    } else {
      _scrollMode = MushafScrollMode.sideFlip;
    }
    _allowLandscape = _prefs?.getBool(_prefAllowLandscape) ?? true;
    _snapHapticEnabled = _prefs?.getBool(_prefSnapHaptic) ?? true;
    _boldQuranFont = _prefs?.getBool(_prefBoldQuranFont) ?? false;
    _tajweedColorsEnabled = _prefs?.getBool(_prefTajweedColorsEnabled) ?? false;
    _showPageBorder = _prefs?.getBool(_prefShowPageBorder) ?? false;
    _hasCompletedOnboarding =
        _prefs?.getBool(_prefHasCompletedOnboarding) ?? false;
    _ratePromptCompleted = _prefs?.getBool(_prefRatePromptCompleted) ?? false;
    _ratePromptTargetCount = _prefs?.getInt(_prefRatePromptTargetCount) ?? 10;
    _certificateUserName = _prefs?.getString(_prefCertificateUserName) ?? '';
    _lastSearchQuery = _prefs?.getString(_prefLastSearchQuery) ?? '';
    _alMulkReminderEnabled =
        _prefs?.getBool(_prefAlMulkReminderEnabled) ?? false;
    _alMulkReminderHour = (_prefs?.getInt(_prefAlMulkReminderHour) ?? 22).clamp(
      0,
      23,
    );
    _alMulkReminderMinute = (_prefs?.getInt(_prefAlMulkReminderMinute) ?? 0)
        .clamp(0, 59);
    _alKahfReminderEnabled =
        _prefs?.getBool(_prefAlKahfReminderEnabled) ?? false;
    _alKahfReminderHour = (_prefs?.getInt(_prefAlKahfReminderHour) ?? 7).clamp(
      0,
      23,
    );
    _alKahfReminderMinute = (_prefs?.getInt(_prefAlKahfReminderMinute) ?? 30)
        .clamp(0, 59);
    _twoPageSpreadOnLargeScreens =
        _prefs?.getBool(_prefTwoPageSpread) ?? true;
    _ornateTabletBorderEnabled =
        _prefs?.getBool(_prefOrnateTabletBorder) ?? true;
    _largeFontMode = _prefs?.getBool(_prefLargeFontMode) ?? false;
    final savedLargeSizeIdx =
        (_prefs?.getInt(_prefLargeFontSizeLevel) ??
                LargeFontSizeLevel.extraLarge.index)
            .clamp(0, LargeFontSizeLevel.values.length - 1);
    _largeFontSizeLevel = LargeFontSizeLevel.values[savedLargeSizeIdx];
    _selectedActiveKhatmaId = _prefs?.getInt(_prefSelectedActiveKhatmaId);
    _appLaunchCount = (_prefs?.getInt(_prefAppLaunchCount) ?? 0) + 1;
    unawaited(_prefs?.setInt(_prefAppLaunchCount, _appLaunchCount));

    final pendingNotif = await MushafSystemService.instance
        .consumePendingNotificationPage();
    if (pendingNotif != null) {
      _currentPage = pendingNotif.page.clamp(1, 604);
      _pendingDeepLinkSurah = pendingNotif;
    }

    _pageController = PageController(initialPage: _currentPage - 1);

    unawaited(_applyWakelock(_keepScreenAwake));
    unawaited(_applyOrientations(_allowLandscape));

    try {
      // Ensure the SQLite database is copied/migrated and opened strictly once
      // before firing parallel startup queries.
      await _dbService.database;

      // Load index tables, bookmarks, khatmas, letter counts, and initial page data + QPC font in parallel
      final results = await Future.wait<Object?>([
        _dbService.getAllSurahs(),
        _dbService.getAllJuzs(),
        _dbService.getBookmarks(),
        _khatmaService.getAllKhatmas(),
        _dbService.preloadPages(_currentPage, radius: 1),
        _fontLoader.preloadWindow(_currentPage, radius: 1),
        if (tajweedColorsEnabled)
          TajweedService.instance.getTajweedForPage(_currentPage),
        _dbService.ensureLetterCountsLoaded(),
      ]);

      _surahs = results[0] as List<SurahInfo>;
      _juzs = results[1] as List<JuzInfo>;
      _updateBookmarksCache(results[2] as List<BookmarkItem>);
      _khatmas = results[3] as List<KhatmaRecord>;
    } catch (e) {
      debugPrint('MushafController.initialize recovery: $e');
    } finally {
      _isInitialized = true;
      notifyListeners();
    }

    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    unawaited(syncSurahReminders());

    // Preload slightly wider window and smart search index in background
    unawaited(_dbService.preloadPages(_currentPage, radius: 2));
    unawaited(_fontLoader.preloadWindow(_currentPage, radius: 2));
    unawaited(SmartSearchService.instance.ensureIndexed());
  }

  Future<void> _applyWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore wakelock errors in headless/test environments
    }
  }

  Future<void> _applyOrientations(bool allowLandscape) async {
    try {
      await SystemChrome.setPreferredOrientations(
        allowLandscape
            ? const [
                DeviceOrientation.portraitUp,
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const [
                DeviceOrientation.portraitUp,
                DeviceOrientation.portraitDown,
              ],
      );
    } catch (_) {
      // Ignore in headless/test environments
    }
  }

  void setScrollMode(MushafScrollMode mode) {
    if (_scrollMode == mode) return;
    _scrollMode = mode;
    _prefs?.setInt(_prefScrollMode, mode.index);
    _prefs?.setBool(_prefVerticalScroll, mode != MushafScrollMode.sideFlip);
    if (mode == MushafScrollMode.sideFlip) {
      // The PageView will be rebuilt: recreate its controller so it opens
      // at the page the user reached while scrolling vertically.
      final old = _pageController;
      _pageController = PageController(initialPage: _currentPage - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    }
    notifyListeners();
  }

  void setVerticalScroll(bool value) {
    setScrollMode(
      value ? MushafScrollMode.verticalSnap : MushafScrollMode.sideFlip,
    );
  }

  /// Opens the Help YouTube video matching the active app language
  /// in the external browser or YouTube app.
  Future<bool> openHelpVideo() {
    return MushafSystemService.instance.openExternalUrl(
      MushafSystemService.helpYoutubeUrlForLanguage(language),
    );
  }

  /// Shares the app download links via the native OS Share Sheet.
  Future<bool> shareApp() {
    return MushafSystemService.instance.shareAppLink();
  }

  /// Marks the automatic rate prompt as checked for the current session.
  void markRatePromptCheckedThisSession() {
    _hasCheckedRatePromptThisSession = true;
  }

  /// Counts a new foreground reading session when the app surfaces back to the
  /// top after being backgrounded, and returns true if the native in-app review
  /// prompt should be requested for this session.
  bool recordForegroundReadingSession() {
    _appLaunchCount += 1;
    unawaited(_prefs?.setInt(_prefAppLaunchCount, _appLaunchCount));
    _hasCheckedRatePromptThisSession = false;
    return shouldShowRateAppDialog;
  }

  /// Triggers the OS-native in-app review popup (StoreKit / Google Play In-App
  /// Review) and schedules the next check 10 reading sessions later.
  Future<bool> triggerAutoInAppReview() async {
    _hasCheckedRatePromptThisSession = true;
    _ratePromptTargetCount = _appLaunchCount + 10;
    unawaited(_prefs?.setInt(_prefRatePromptTargetCount, _ratePromptTargetCount));
    return MushafSystemService.instance.requestInAppReview();
  }

  /// Snoozes the "Rate this app" prompt for another 10 reading sessions.
  void snoozeRateAppPrompt() {
    _hasCheckedRatePromptThisSession = true;
    _ratePromptTargetCount = _appLaunchCount + 10;
    _prefs?.setInt(_prefRatePromptTargetCount, _ratePromptTargetCount);
  }

  /// Permanently dismisses the automatic "Rate this app" prompt.
  void dismissRateAppPromptPermanently() {
    _hasCheckedRatePromptThisSession = true;
    _ratePromptCompleted = true;
    _prefs?.setBool(_prefRatePromptCompleted, true);
  }

  /// Opens the App Store / Google Play rating page and marks the prompt completed.
  Future<bool> rateAppNow() {
    dismissRateAppPromptPermanently();
    return MushafSystemService.instance.openStoreForRating();
  }

  /// Saves the user's preferred name for Khatma Completion Certificates.
  void setCertificateUserName(String name) {
    _certificateUserName = name.trim();
    _prefs?.setString(_prefCertificateUserName, _certificateUserName);
    notifyListeners();
  }

  void setAllowLandscape(bool value) {
    if (_allowLandscape == value) return;
    _allowLandscape = value;
    _prefs?.setBool(_prefAllowLandscape, value);
    unawaited(_applyOrientations(value));
    notifyListeners();
  }

  void setBoldQuranFont(bool value) {
    if (_boldQuranFont == value) return;
    _boldQuranFont = value;
    _prefs?.setBool(_prefBoldQuranFont, value);
    notifyListeners();
  }

  void setShowPageBorder(bool value) {
    if (_showPageBorder == value) return;
    _showPageBorder = value;
    _prefs?.setBool(_prefShowPageBorder, value);
    notifyListeners();
  }

  void setTwoPageSpreadOnLargeScreens(bool value) {
    if (_twoPageSpreadOnLargeScreens == value) return;
    _twoPageSpreadOnLargeScreens = value;
    _prefs?.setBool(_prefTwoPageSpread, value);
    notifyListeners();
  }

  void setOrnateTabletBorderEnabled(bool value) {
    if (_ornateTabletBorderEnabled == value) return;
    _ornateTabletBorderEnabled = value;
    _prefs?.setBool(_prefOrnateTabletBorder, value);
    notifyListeners();
  }

  /// Toggles Large-Font Accessibility Mode (very big 3–4 word/line view with
  /// light-blue shaded ayah blocks and clean double-line page dividers).
  void setLargeFontMode(bool value) {
    if (_largeFontMode == value) return;
    _largeFontMode = value;
    _prefs?.setBool(_prefLargeFontMode, value);
    if (!value) {
      // Recreate PageController at the current page so normal view opens seamlessly.
      final old = _pageController;
      _pageController = PageController(initialPage: _currentPage - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    }
    notifyListeners();
  }

  void setLargeFontSizeLevel(LargeFontSizeLevel level) {
    if (_largeFontSizeLevel == level) return;
    _largeFontSizeLevel = level;
    _prefs?.setInt(_prefLargeFontSizeLevel, level.index);
    notifyListeners();
  }

  void markOnboardingCompleted() {
    if (_hasCompletedOnboarding) return;
    _hasCompletedOnboarding = true;
    _prefs?.setBool(_prefHasCompletedOnboarding, true);
    notifyListeners();
  }

  void setSnapHapticEnabled(bool value) {
    if (_snapHapticEnabled == value) return;
    _snapHapticEnabled = value;
    _prefs?.setBool(_prefSnapHaptic, value);
    if (value) {
      unawaited(HapticFeedback.selectionClick());
    }
    notifyListeners();
  }

  /// Fires a very gentle haptic tick (selectionClick) when a page snaps into
  /// place (always enabled).
  void triggerSnapHaptic() {
    final now = DateTime.now();
    if (_lastSnapHapticAt != null &&
        now.difference(_lastSnapHapticAt!).inMilliseconds < 250) {
      return;
    }
    _lastSnapHapticAt = now;
    unawaited(HapticFeedback.selectionClick());
  }

  void _updateBookmarksCache(List<BookmarkItem> items) {
    _bookmarks = items;
    _bookmarkedPages
      ..clear()
      ..addAll(items.where((b) => b.isPageBookmark).map((b) => b.pageNumber));
    _bookmarkedVerseColors.clear();
    for (final b in items) {
      if (b.isAyahBookmark && b.verseKey != null) {
        _bookmarkedVerseColors[b.verseKey!] = b.highlightColorValue;
      }
    }
  }

  /// Returns cached [MushafPageData] for any recently preloaded [pageNumber]
  /// so page-turn animations render synchronously without skeleton flicker.
  MushafPageData? getCachedPageData(int pageNumber) =>
      _dbService.getCachedPageData(pageNumber);

  /// Loads page data and ensures its QPC V1 glyph font is registered in Flutter.
  Future<MushafPageData> loadPageAndFont(int pageNumber) async {
    final results = await Future.wait<Object?>([
      _dbService.getPageData(pageNumber),
      _fontLoader.ensurePageFontLoaded(pageNumber),
      if (tajweedColorsEnabled)
        TajweedService.instance.getTajweedForPage(pageNumber),
    ]);
    return results[0] as MushafPageData;
  }

  void _onAudioServiceChanged() {
    notifyListeners();
  }

  /// Called by [PageView.onPageChanged] when the user swipes between pages.
  void onPageChanged(int index) {
    final newPage = (index + 1).clamp(1, 604);
    if (_currentPage == newPage) return;

    _currentPage = newPage;
    _selectedVerseKey = null;
    if (audioService.hasActivePanel) {
      unawaited(audioService.stop(clearSelection: true));
    }
    _prefs?.setInt(_prefLastReadPage, _currentPage);
    notifyListeners();

    unawaited(_preloadAround(_currentPage));
  }

  Future<void> _preloadAround(int page) async {
    final futures = <Future<Object?>>[
      _dbService.preloadPages(page, radius: 4),
      _fontLoader.preloadWindow(page, radius: 4),
    ];
    if (tajweedColorsEnabled) {
      for (int p = (page - 3).clamp(1, 604); p <= (page + 3).clamp(1, 604); p++) {
        futures.add(TajweedService.instance.getTajweedForPage(p));
      }
    }
    await Future.wait(futures);
    notifyListeners();
  }

  /// Jumps directly to [targetPage] (1..604) and optionally highlights [highlightVerseKey].
  Future<void> goToPage(
    int targetPage, {
    String? highlightVerseKey,
    bool hideHud = true,
  }) async {
    final clamped = targetPage.clamp(1, 604);
    await loadPageAndFont(clamped);

    _currentPage = clamped;
    _selectedVerseKey = highlightVerseKey;
    if (audioService.hasActivePanel) {
      unawaited(audioService.stop(clearSelection: true));
    }
    if (hideHud) {
      _isHudVisible = false;
    }
    _prefs?.setInt(_prefLastReadPage, _currentPage);

    if (_largeFontMode && largeFontJumpHandler != null) {
      largeFontJumpHandler!.call(clamped);
    } else if (spreadJumpHandler != null) {
      final companion = clamped.isOdd ? clamped + 1 : clamped - 1;
      if (companion >= 1 && companion <= 604) {
        unawaited(loadPageAndFont(companion));
      }
      spreadJumpHandler!.call(clamped);
    } else if (verticalScroll) {
      verticalJumpHandler?.call(clamped);
    } else if (singlePageJumpHandler != null) {
      singlePageJumpHandler!.call(clamped);
    } else if (_pageController != null && _pageController!.hasClients) {
      _pageController!.jumpToPage(clamped - 1);
    }
    notifyListeners();

    unawaited(_preloadAround(clamped));
  }

  void toggleHud() {
    if (audioService.hasActivePanel) {
      unawaited(audioService.stop(clearSelection: true));
      _selectedVerseKey = null;
      notifyListeners();
      return;
    }
    if (_selectedVerseKey != null) {
      _selectedVerseKey = null;
      notifyListeners();
      return;
    }
    _isHudVisible = !_isHudVisible;
    notifyListeners();
  }

  void setHudVisible(bool visible) {
    if (_isHudVisible == visible) return;
    _isHudVisible = visible;
    notifyListeners();
  }

  void selectVerse(String? verseKey) {
    if (_selectedVerseKey == verseKey) return;
    _selectedVerseKey = verseKey;
    notifyListeners();
  }

  void setTheme(MushafThemeType newTheme) {
    if (_themeType == newTheme) return;
    _themeType = newTheme;
    _prefs?.setInt(_prefThemeIndex, newTheme.index);
    notifyListeners();
  }

  void setFontScaleMode(MushafFontScaleMode mode) {
    if (_fontScaleMode == mode) return;
    _fontScaleMode = mode;
    _prefs?.setInt(_prefFontScaleModeIndex, mode.index);
    notifyListeners();
  }

  void setKeepScreenAwake(bool value) {
    if (_keepScreenAwake == value) return;
    _keepScreenAwake = value;
    _prefs?.setBool(_prefKeepScreenAwake, value);
    unawaited(_applyWakelock(value));
    notifyListeners();
  }

  void setShowLastPageKhatmaButton(bool value) {
    if (_showLastPageKhatmaButton == value) return;
    _showLastPageKhatmaButton = value;
    _prefs?.setBool(_prefShowLastPageKhatmaButton, value);
    notifyListeners();
  }

  void setEnableSingleTapWordPronunciation(bool value) {
    if (_enableSingleTapWordPronunciation == value) return;
    _enableSingleTapWordPronunciation = value;
    _prefs?.setBool(_prefSingleTapWordPronunciation, value);
    notifyListeners();
  }

  void markSingleTapIntroShown() {
    if (_hasShownSingleTapIntroDialog) return;
    _hasShownSingleTapIntroDialog = true;
    _prefs?.setBool(_prefShownSingleTapWordIntro, true);
    notifyListeners();
  }

  void setAutoPlayAyahAfterWord(bool value) {
    if (_autoPlayAyahAfterWord == value) return;
    _autoPlayAyahAfterWord = value;
    _prefs?.setBool(_prefAutoPlayAyahAfterWord, value);
    notifyListeners();
  }

  void _applyLanguage(AppLanguage lang) {
    L10n.language = lang;
    ArabicUtils.useWesternDigits = lang == AppLanguage.english;
  }

  /// Changes the app language, persists it, and rebuilds the whole UI.
  /// Automatically enables Indo-Pak script when Urdu is selected.
  void setLanguage(AppLanguage lang) {
    _languageChosen = true;
    _applyLanguage(lang);
    IrabService.instance.clearCache();
    final code = switch (lang) {
      AppLanguage.arabic => 'ar',
      AppLanguage.english => 'en',
      AppLanguage.urdu => 'ur',
    };
    _prefs?.setString(_prefLanguage, code);
    if (lang == AppLanguage.urdu && _mushafScript != MushafScript.indoPak) {
      _mushafScript = MushafScript.indoPak;
      _prefs?.setString(_prefMushafScript, 'indopak');
    }
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    unawaited(syncSurahReminders());
    notifyListeners();
  }

  /// Resyncs scheduled Nightly Surah Al-Mulk and Friday Surah Al-Kahf reminders.
  Future<void> syncSurahReminders() async {
    if (_alMulkReminderEnabled) {
      await MushafSystemService.instance.syncAlMulkReminder(
        enabled: true,
        hour: _alMulkReminderHour,
        minute: _alMulkReminderMinute,
      );
    }
    if (_alKahfReminderEnabled) {
      await MushafSystemService.instance.syncAlKahfReminder(
        enabled: true,
        hour: _alKahfReminderHour,
        minute: _alKahfReminderMinute,
      );
    }
  }

  Future<bool> setAlMulkReminder({bool? enabled, int? hour, int? minute}) async {
    if (enabled != null) {
      _alMulkReminderEnabled = enabled;
      unawaited(_prefs?.setBool(_prefAlMulkReminderEnabled, enabled));
    }
    if (hour != null) {
      _alMulkReminderHour = hour.clamp(0, 23);
      unawaited(_prefs?.setInt(_prefAlMulkReminderHour, _alMulkReminderHour));
    }
    if (minute != null) {
      _alMulkReminderMinute = minute.clamp(0, 59);
      unawaited(
        _prefs?.setInt(_prefAlMulkReminderMinute, _alMulkReminderMinute),
      );
    }
    notifyListeners();
    return MushafSystemService.instance.syncAlMulkReminder(
      enabled: _alMulkReminderEnabled,
      hour: _alMulkReminderHour,
      minute: _alMulkReminderMinute,
    );
  }

  Future<bool> setAlKahfReminder({bool? enabled, int? hour, int? minute}) async {
    if (enabled != null) {
      _alKahfReminderEnabled = enabled;
      unawaited(_prefs?.setBool(_prefAlKahfReminderEnabled, enabled));
    }
    if (hour != null) {
      _alKahfReminderHour = hour.clamp(0, 23);
      unawaited(_prefs?.setInt(_prefAlKahfReminderHour, _alKahfReminderHour));
    }
    if (minute != null) {
      _alKahfReminderMinute = minute.clamp(0, 59);
      unawaited(
        _prefs?.setInt(_prefAlKahfReminderMinute, _alKahfReminderMinute),
      );
    }
    notifyListeners();
    return MushafSystemService.instance.syncAlKahfReminder(
      enabled: _alKahfReminderEnabled,
      hour: _alKahfReminderHour,
      minute: _alKahfReminderMinute,
    );
  }

  Future<bool> snoozeSurahReminder(int surahId, {int delayMinutes = 30}) {
    return MushafSystemService.instance.snoozeSurahReminder(
      surahId: surahId,
      delayMinutes: delayMinutes,
    );
  }

  void setMushafScript(MushafScript script) {
    if (_mushafScript == script) return;
    _mushafScript = script;
    _prefs?.setString(
      _prefMushafScript,
      script == MushafScript.indoPak ? 'indopak' : 'uthmani',
    );
    if (script == MushafScript.uthmani && _tajweedColorsEnabled) {
      unawaited(
        TajweedService.instance.getTajweedForPage(_currentPage).then((_) {
          notifyListeners();
        }),
      );
    }
    notifyListeners();
  }

  /// Toggles Full-Page Color-Coded Tajweed Mode (مصحف التجويد الملون).
  /// Switches to Madinah Uthmani script automatically if Indo-Pak was active.
  void setTajweedColorsEnabled(bool value) {
    if (_tajweedColorsEnabled == value &&
        (!value || _mushafScript == MushafScript.uthmani)) {
      return;
    }
    _tajweedColorsEnabled = value;
    _prefs?.setBool(_prefTajweedColorsEnabled, value);
    if (value && _mushafScript != MushafScript.uthmani) {
      _mushafScript = MushafScript.uthmani;
      _prefs?.setString(_prefMushafScript, 'uthmani');
    }
    notifyListeners();
    if (value) {
      unawaited(
        TajweedService.instance.getTajweedForPage(_currentPage).then((_) {
          notifyListeners();
          unawaited(_preloadAround(_currentPage));
        }),
      );
    }
  }

  void setSavedHighlightIndex(int index) {
    final i = index.clamp(0, savedHighlightPalette.length - 1);
    if (_savedHighlightIndex == i) return;
    // Lock any legacy saved ayahs (saved before per-ayah colors existed) to
    // the previous color BEFORE switching, so previously saved ayahs NEVER change.
    final previousArgb = savedAyahHighlightColor.toARGB32();
    bool hadLegacyNulls = false;
    for (final key in _bookmarkedVerseColors.keys.toList(growable: false)) {
      if (_bookmarkedVerseColors[key] == null) {
        _bookmarkedVerseColors[key] = previousArgb;
        hadLegacyNulls = true;
      }
    }
    if (hadLegacyNulls) {
      unawaited(
        _dbService.backfillMissingBookmarkColors(previousArgb).then((_) async {
          final refreshed = await _dbService.getBookmarks();
          _updateBookmarksCache(refreshed);
          notifyListeners();
        }),
      );
    }
    _savedHighlightIndex = i;
    _prefs?.setInt(_prefSavedHighlightIndex, i);
    notifyListeners();
  }

  void setAskKhatmaOnStartup(bool value) {
    if (_askKhatmaOnStartup == value) return;
    _askKhatmaOnStartup = value;
    _prefs?.setBool(_prefAskKhatmaOnStartup, value);
    notifyListeners();
  }

  void markStartupSessionPromptShown() {
    _hasShownStartupSessionPrompt = true;
  }

  void setSelectedReciter(QuranReciter reciter) {
    if (_selectedReciter == reciter) return;
    _selectedReciter = reciter;
    _prefs?.setInt(_prefReciterIndex, reciter.index);
    notifyListeners();
  }

  /// Plays the pronunciation of [word], optionally followed by the full Ayah
  /// when [_autoPlayAyahAfterWord] is enabled.
  Future<void> pronounceWord(LineWord word) async {
    if (_isHudVisible) {
      _isHudVisible = false;
    }
    final ayahRecord = await _dbService.getAyahByVerseKey(word.verseKey);
    await audioService.playWord(
      word,
      autoPlayAyahAfter: _autoPlayAyahAfterWord,
      reciter: _selectedReciter,
      ayahFallbackText: ayahRecord?.textUthmani,
    );
  }

  /// Plays the full Ayah recitation for [surahId] : [ayahNumber].
  Future<void> playAyahAudio(
    int surahId,
    int ayahNumber, {
    bool keepActiveWord = false,
  }) async {
    if (_isHudVisible) {
      _isHudVisible = false;
    }
    final verseKey = '$surahId:$ayahNumber';
    final ayahRecord = await _dbService.getAyahByVerseKey(verseKey);
    await audioService.playFullAyah(
      surahId: surahId,
      ayahNumber: ayahNumber,
      reciter: _selectedReciter,
      fallbackTextUthmani: ayahRecord?.textUthmani,
      keepActiveWord: keepActiveWord,
    );
  }

  Future<void> stopAudio({bool clearSelection = true}) async {
    await audioService.stop(clearSelection: clearSelection);
  }

  void cycleTheme() {
    final nextIndex = (_themeType.index + 1) % MushafThemeType.values.length;
    setTheme(MushafThemeType.values[nextIndex]);
  }

  Future<bool> toggleCurrentPageBookmark() async {
    final pageData = await _dbService.getPageData(_currentPage);
    final added = await _dbService.togglePageBookmark(pageData.info);
    final updated = await _dbService.getBookmarks();
    _updateBookmarksCache(updated);
    notifyListeners();
    return added;
  }

  Future<bool> toggleAyahBookmark(
    AyahRecord ayah, {
    Color? highlightColor,
  }) async {
    final effectiveColor = highlightColor ?? savedAyahHighlightColor;
    final added = await _dbService.toggleAyahBookmark(
      ayah,
      highlightColorValue: effectiveColor.toARGB32(),
    );
    final updated = await _dbService.getBookmarks();
    _updateBookmarksCache(updated);
    if (!added && _selectedVerseKey == ayah.verseKey) {
      _selectedVerseKey = null;
    }
    notifyListeners();
    return added;
  }

  /// Saves [ayah] with [highlightColor] (or updates its highlight color if already
  /// saved) and remembers the selected palette color as the default for new saves.
  Future<bool> saveOrUpdateAyahHighlight(
    AyahRecord ayah,
    Color highlightColor,
  ) async {
    final paletteIdx = savedHighlightPalette.indexWhere(
      (item) => item.color.toARGB32() == highlightColor.toARGB32(),
    );
    if (paletteIdx >= 0 && paletteIdx != _savedHighlightIndex) {
      setSavedHighlightIndex(paletteIdx);
    }
    final inserted = await _dbService.saveOrUpdateAyahBookmark(
      ayah,
      highlightColorValue: highlightColor.toARGB32(),
    );
    final updated = await _dbService.getBookmarks();
    _updateBookmarksCache(updated);
    notifyListeners();
    return inserted;
  }

  Future<void> deleteBookmark(int id) async {
    await _dbService.deleteBookmark(id);
    final updated = await _dbService.getBookmarks();
    _updateBookmarksCache(updated);
    notifyListeners();
  }

  // -------------------- Khatma Operations --------------------

  void _syncSelectedActiveKhatmaFallback() {
    final open = activeKhatmas;
    if (open.isEmpty) {
      _selectedActiveKhatmaId = null;
      unawaited(_prefs?.remove(_prefSelectedActiveKhatmaId));
      return;
    }
    final stillValid =
        _selectedActiveKhatmaId != null &&
        open.any((k) => k.id == _selectedActiveKhatmaId);
    if (!stillValid) {
      _selectedActiveKhatmaId = open.first.id;
      unawaited(
        _prefs?.setInt(_prefSelectedActiveKhatmaId, _selectedActiveKhatmaId!),
      );
    }
  }

  /// Switches the currently focused open Khatma, optionally jumping to its
  /// current marked ayah/page.
  Future<void> selectActiveKhatma(
    int khatmaId, {
    bool jumpToMark = false,
  }) async {
    KhatmaRecord? target;
    for (final k in activeKhatmas) {
      if (k.id == khatmaId) {
        target = k;
        break;
      }
    }
    if (target == null) return;
    _selectedActiveKhatmaId = target.id;
    unawaited(_prefs?.setInt(_prefSelectedActiveKhatmaId, target.id));
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    if (jumpToMark) {
      final mark = target.currentMark;
      await goToPage(
        mark?.pageNumber ?? 1,
        highlightVerseKey: mark?.verseKey,
      );
    }
  }

  /// Renames any Khatma (active or completed) and persists the new title.
  Future<KhatmaRecord?> renameKhatma(int khatmaId, String newTitle) async {
    final updated = await _khatmaService.renameKhatma(khatmaId, newTitle);
    _khatmas = await _khatmaService.getAllKhatmas();
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    return updated;
  }

  /// Starts a new Khatma (with sequential serial number, optional custom title,
  /// optional past/custom [startedAt], and optional [initialAyah] starting verse)
  /// and makes it the focused open Khatma.
  Future<KhatmaRecord> startNewKhatma({
    String? customTitle,
    AyahRecord? initialAyah,
    DateTime? startedAt,
  }) async {
    final created = await _khatmaService.startNewKhatma(
      customTitle: customTitle,
      initialAyah: initialAyah,
      startedAt: startedAt,
    );
    _khatmas = await _khatmaService.getAllKhatmas();
    _selectedActiveKhatmaId = created.id;
    unawaited(_prefs?.setInt(_prefSelectedActiveKhatmaId, created.id));
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    return created;
  }

  /// Marks [ayah] as the current location reached in [khatmaId] (or the focused
  /// active Khatma if omitted, starting a new Khatma if none is active).
  /// Returns `(khatma, justCompleted)`.
  Future<({KhatmaRecord khatma, bool justCompleted})> markKhatmaAyah(
    AyahRecord ayah, {
    int? khatmaId,
    String? notes,
  }) async {
    KhatmaRecord? target;
    if (khatmaId != null) {
      for (final k in activeKhatmas) {
        if (k.id == khatmaId) {
          target = k;
          break;
        }
      }
    }
    target ??= activeKhatma;
    target ??= await _khatmaService.startNewKhatma();

    final result = await _khatmaService.markAyahProgress(
      target.id,
      ayah,
      notes: notes,
    );
    _khatmas = await _khatmaService.getAllKhatmas();
    if (result.justCompleted) {
      _syncSelectedActiveKhatmaFallback();
    } else {
      _selectedActiveKhatmaId = target.id;
      unawaited(_prefs?.setInt(_prefSelectedActiveKhatmaId, target.id));
    }
    _selectedVerseKey = null;
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    return result;
  }

  /// Deletes the current Khatma mark and rolls the mark back to the previous
  /// last known location.
  Future<KhatmaRecord?> deleteCurrentKhatmaMark([int? khatmaId]) async {
    final targetId = khatmaId ?? activeKhatma?.id;
    if (targetId == null) return null;

    final updated = await _khatmaService.deleteCurrentMark(targetId);
    _khatmas = await _khatmaService.getAllKhatmas();
    _syncSelectedActiveKhatmaFallback();
    _selectedVerseKey = null;
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    return updated;
  }

  /// Deletes a specific progress checkpoint from a Khatma.
  Future<void> deleteKhatmaLogEntry(int khatmaId, int logId) async {
    await _khatmaService.deleteLogEntry(khatmaId, logId);
    _khatmas = await _khatmaService.getAllKhatmas();
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
  }

  /// Completes [khatmaId] (or the focused active Khatma) at the end of the
  /// Quran (Surah An-Nas 114:6). By default returns `null` if no Khatma is
  /// active unless [createIfNone] is explicitly true.
  Future<KhatmaRecord?> completeActiveKhatma({
    int? khatmaId,
    bool createIfNone = false,
  }) async {
    KhatmaRecord? target;
    if (khatmaId != null) {
      for (final k in activeKhatmas) {
        if (k.id == khatmaId) {
          target = k;
          break;
        }
      }
    }
    target ??= activeKhatma;
    if (target == null) {
      if (!createIfNone) return null;
      target = await _khatmaService.startNewKhatma();
    }
    final completed = await _khatmaService.completeKhatmaAtEnd(target.id);
    _khatmas = await _khatmaService.getAllKhatmas();
    _syncSelectedActiveKhatmaFallback();
    _selectedVerseKey = null;
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
    return completed;
  }

  /// Deletes an entire Khatma record.
  Future<void> deleteKhatma(int khatmaId) async {
    await _khatmaService.deleteKhatma(khatmaId);
    _khatmas = await _khatmaService.getAllKhatmas();
    _syncSelectedActiveKhatmaFallback();
    unawaited(MushafSystemService.instance.syncKhatmaReminder(activeKhatma));
    notifyListeners();
  }

  /// Generates a full [KhatmaReport] for [khatma].
  KhatmaReport generateKhatmaReport(KhatmaRecord khatma) {
    return _khatmaService.generateReport(khatma);
  }

  Future<AyahRecord?> getAyahRecord(String verseKey) {
    return _dbService.getAyahByVerseKey(verseKey);
  }

  Future<List<AyahRecord>> getAyahRangeInSurah({
    required int surahId,
    required int startAyahNumber,
    required int count,
  }) {
    return _dbService.getAyahRangeInSurah(
      surahId: surahId,
      startAyahNumber: startAyahNumber,
      count: count,
    );
  }

  Future<List<AyahRecord>> searchAyahs(String query) {
    return _dbService.searchAyahs(query);
  }

  Future<SmartSearchResponse> smartSearchAyahs(String query) {
    return SmartSearchService.instance.search(query);
  }

  @override
  void dispose() {
    audioService.removeListener(_onAudioServiceChanged);
    _pageController?.dispose();
    super.dispose();
  }
}
