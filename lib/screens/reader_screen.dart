import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/khatma_models.dart';
import '../models/mushaf_models.dart';
import '../services/mushaf_system_service.dart';
import '../services/quran_audio_service.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/mushaf_layout_utils.dart';
import '../widgets/large_font_mushaf_reader.dart';
import '../widgets/mushaf_page_widget.dart';
import '../widgets/reader_hud_overlay.dart';
import '../widgets/surah_header_banner.dart';
import '../widgets/tablet_mushaf_frame.dart';
import 'ayah_explanation_sheet.dart';
import 'bookmarks_sheet.dart';
import 'index_sheet.dart';
import 'khatma_sheet.dart';
import 'onboarding_screen.dart';
import 'search_sheet.dart';
import 'settings_sheet.dart';
import 'share_ayah_sheet.dart';

class ReaderScreen extends StatefulWidget {
  final MushafController controller;

  const ReaderScreen({super.key, required this.controller});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with WidgetsBindingObserver {
  static const Duration _minBackgroundGapForNewSession = Duration(seconds: 10);

  bool _isCurrentPageZoomed = false;
  bool _showIstiadhahBanner = false;
  Timer? _istiadhahTimer;
  Timer? _resumeReviewTimer;
  bool _wasBackgrounded = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MushafSystemService.instance.onNotificationPageTap =
        _handleNotificationSurahTap;
  }

  @override
  void dispose() {
    if (MushafSystemService.instance.onNotificationPageTap ==
        _handleNotificationSurahTap) {
      MushafSystemService.instance.onNotificationPageTap = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _istiadhahTimer?.cancel();
    _resumeReviewTimer?.cancel();
    super.dispose();
  }

  void _handleNotificationSurahTap(int page, int surahId) {
    if (!mounted) return;
    _istiadhahTimer?.cancel();
    if (_showIstiadhahBanner) {
      setState(() => _showIstiadhahBanner = false);
    }
    widget.controller.goToPage(page);
    _showSurahReminderOpenedSnackBar(surahId);
  }

  void _showSurahReminderOpenedSnackBar(int surahId) {
    if (!mounted) return;
    final theme = widget.controller.theme;
    final isKahf = surahId == MushafSystemService.surahKahfId;
    final surahLabel = isKahf
        ? tr('سورة الكهف', 'Surah Al-Kahf', 'سورۃ الکہف')
        : tr('سورة الملك', 'Surah Al-Mulk', 'سورۃ الملک');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          backgroundColor: theme.hudSurface,
          content: Directionality(
            textDirection: L10n.dir,
            child: Text(
              tr(
                'تم فتح $surahLabel مباشرة',
                'Opened $surahLabel directly',
                '$surahLabel براہِ راست کھولی گئی',
              ),
              style: TextStyle(color: theme.hudText, fontWeight: FontWeight.w700),
            ),
          ),
          action: SnackBarAction(
            label: tr('غفوة ٣٠ د', 'Snooze 30m', '٣٠ منٹ مؤخر'),
            textColor: theme.ornamentPrimary,
            onPressed: () async {
              await widget.controller.snoozeSurahReminder(
                surahId > 0 ? surahId : MushafSystemService.surahMulkId,
                delayMinutes: 30,
              );
            },
          ),
        ),
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasBackgrounded = true;
      _backgroundedAt ??= DateTime.now();
      _resumeReviewTimer?.cancel();
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      final elapsed = _backgroundedAt != null
          ? DateTime.now().difference(_backgroundedAt!)
          : Duration.zero;
      _wasBackgrounded = false;
      _backgroundedAt = null;

      if (elapsed >= _minBackgroundGapForNewSession &&
          widget.controller.isInitialized &&
          widget.controller.languageChosen &&
          widget.controller.hasCompletedOnboarding) {
        final shouldPrompt = widget.controller.recordForegroundReadingSession();
        if (shouldPrompt) {
          _resumeReviewTimer?.cancel();
          _resumeReviewTimer = Timer(const Duration(milliseconds: 700), () {
            if (!mounted || _showIstiadhahBanner) return;
            final route = ModalRoute.of(context);
            if (route != null && !route.isCurrent) return;
            unawaited(widget.controller.triggerAutoInAppReview());
          });
        }
      }
    }
  }

  Future<void> _startStartupSequence() async {
    if (!mounted) return;
    if (!widget.controller.languageChosen) {
      await _showLanguageChoiceDialog();
      if (!mounted) return;
    }
    if (!widget.controller.hasCompletedOnboarding) {
      await showOnboardingIntro(context, controller: widget.controller);
      if (!mounted) return;
    }
    final deepLink = widget.controller.consumePendingDeepLinkSurah();
    if (deepLink != null) {
      widget.controller.goToPage(deepLink.page);
      _showSurahReminderOpenedSnackBar(deepLink.surahId);
      return;
    }
    setState(() {
      _showIstiadhahBanner = true;
    });
    _istiadhahTimer?.cancel();
    _istiadhahTimer = Timer(const Duration(seconds: 3), () {
      _dismissIstiadhahAndShowKhatmaPrompt();
    });
  }

  Future<void> _showLanguageChoiceDialog() async {
    final theme = widget.controller.theme;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        Widget langButton(String label, AppLanguage lang, IconData icon) {
          return SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.ornamentPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                widget.controller.setLanguage(lang);
                Navigator.of(dialogCtx).pop();
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return PopScope(
          canPop: false,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AlertDialog(
              backgroundColor: theme.pageBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: theme.pageOuterBorder, width: 1.5),
              ),
              title: Column(
                children: [
                  Icon(
                    Icons.language_rounded,
                    color: theme.ornamentPrimary,
                    size: 36,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'اختر اللغة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Choose your language',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'زبان منتخب کریں',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  langButton(
                    'العربية',
                    AppLanguage.arabic,
                    Icons.translate_rounded,
                  ),
                  const SizedBox(height: 12),
                  langButton('English', AppLanguage.english, Icons.abc_rounded),
                  const SizedBox(height: 12),
                  langButton('اردو', AppLanguage.urdu, Icons.translate_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _dismissIstiadhahAndShowKhatmaPrompt() {
    _istiadhahTimer?.cancel();
    _istiadhahTimer = null;
    if (!mounted) return;
    if (_showIstiadhahBanner) {
      setState(() {
        _showIstiadhahBanner = false;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.controller.askKhatmaOnStartup) {
        await showStartupKhatmaPromptDialog(
          context,
          controller: widget.controller,
        );
        if (!mounted) return;
      }
      if (widget.controller.shouldShowRateAppDialog) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        final route = ModalRoute.of(context);
        if (route != null && !route.isCurrent) return;
        await widget.controller.triggerAutoInAppReview();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final theme = widget.controller.theme;

        if (!widget.controller.isInitialized) {
          return Scaffold(
            backgroundColor: const Color(0xFF0B2C35),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 280,
                          maxHeight: 280,
                        ),
                        child: Image.asset(
                          'assets/images/intro_cover.jpg',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const CircularProgressIndicator(color: Color(0xFFD4AF37)),
                    const SizedBox(height: 16),
                    Text(
                      tr(
                        tr(
                          'جاري فتح المصحف الشريف...',
                          'Opening the Holy Quran...',
                        ),
                        'Opening the Holy Quran...',
                      ),
                      textDirection: L10n.dir,
                      style: const TextStyle(
                        color: Color(0xFFF3E5AB),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (!widget.controller.hasShownStartupSessionPrompt) {
          widget.controller.markStartupSessionPromptShown();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _startStartupSequence();
          });
        }

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: theme.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Scaffold(
            backgroundColor: theme.scaffoldBackground,
            body: Stack(
              children: [
                // 604-page navigation:
                // - Two-page open-book spread on landscape tablets, Android Fold, and iPhone Duo
                // - Continuous vertical scroll or RTL side-flipping PageView on phones & portrait tablets
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, viewportConstraints) {
                      if (widget.controller.largeFontMode) {
                        return LargeFontMushafReader(
                          controller: widget.controller,
                          onCenterTap: widget.controller.toggleHud,
                          onWordTap: (word) =>
                              _handleWordSingleTap(context, word),
                          onVerseMarkerTap: (word) =>
                              _handleVerseMarkerTap(word),
                          onKhatmaBadgeTap: (matches) =>
                              _handleKhatmaBadgeTap(context, matches),
                          onAyahLongPress: (verseKey, tappedWord) =>
                              _showAyahActionSheet(
                                context,
                                verseKey,
                                tappedWord: tappedWord,
                              ),
                          onCompleteKhatmaTap: () =>
                              _handleCompleteKhatmaFromLastPage(context),
                        );
                      }

                      final layout = MushafViewportLayout.resolve(
                        context,
                        viewportConstraints,
                        allowTwoPageSpread:
                            widget.controller.twoPageSpreadOnLargeScreens,
                        allowOrnateBorder:
                            widget.controller.ornateTabletBorderEnabled,
                      );

                      if (layout.useTwoPageSpread) {
                        return _SpreadMushafPager(
                          controller: widget.controller,
                          layout: layout,
                          locked: _isCurrentPageZoomed,
                          pageBuilder: (context, pageNum, side) =>
                              _buildMushafPage(
                                context,
                                pageNum,
                                ornateTabletFrame: layout.useOrnateTabletBorder,
                                spreadSide: side,
                              ),
                        );
                      }

                      if (widget.controller.verticalScroll) {
                        return _VerticalMushafScroller(
                          controller: widget.controller,
                          locked: _isCurrentPageZoomed,
                          pageBuilder: (context, pageNum) => _buildMushafPage(
                            context,
                            pageNum,
                            embedded: true,
                            ornateTabletFrame: layout.useOrnateTabletBorder,
                          ),
                        );
                      }

                      return _SingleMushafPager(
                        controller: widget.controller,
                        locked: _isCurrentPageZoomed,
                        isLandscape:
                            (layout.isTablet || layout.isFoldableUnfolded) &&
                            viewportConstraints.maxWidth >
                                viewportConstraints.maxHeight,
                        onResetZoom: () {
                          if (_isCurrentPageZoomed) {
                            setState(() => _isCurrentPageZoomed = false);
                          }
                        },
                        pageBuilder: (context, pageNum) => _buildMushafPage(
                          context,
                          pageNum,
                          ornateTabletFrame: layout.useOrnateTabletBorder,
                        ),
                      );
                    },
                  ),
                ),

                // Floating Word Pronunciation & Full Ayah Audio Bar
                if (widget.controller.audioService.hasActivePanel)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 16,
                    child: SafeArea(
                      top: false,
                      child: _buildFloatingPronunciationBar(context),
                    ),
                  ),

                // Minimal translucent HUD (top & bottom bars)
                ReaderHudOverlay(
                  controller: widget.controller,
                  onOpenIndex: () => _openModalSheet(
                    context,
                    IndexSheet(controller: widget.controller),
                  ),
                  onOpenSearch: () => _openModalSheet(
                    context,
                    SearchSheet(controller: widget.controller),
                  ),
                  onOpenBookmarks: () => _openModalSheet(
                    context,
                    BookmarksSheet(controller: widget.controller),
                  ),
                  onOpenKhatma: () => _openModalSheet(
                    context,
                    KhatmaSheet(controller: widget.controller),
                  ),
                  onOpenKhatmaSwitcher: () => _showQuickKhatmaSwitcher(context),
                  onOpenSettings: () => _openModalSheet(
                    context,
                    SettingsSheet(controller: widget.controller),
                  ),
                ),

                // Decorative Startup "أعوذ بالله من الشيطان الرجيم" Artwork (2 seconds or until touched)
                if (_showIstiadhahBanner)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _dismissIstiadhahAndShowKhatmaPrompt,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.50),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 32,
                        ),
                        child: SafeArea(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.90, end: 1.0),
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            builder: (context, scale, child) {
                              return Transform.scale(
                                scale: scale,
                                child: child,
                              );
                            },
                            child: IstiadhahStartupBanner(
                              theme: theme,
                              onTap: _dismissIstiadhahAndShowKhatmaPrompt,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMushafPage(
    BuildContext context,
    int pageNum, {
    bool embedded = false,
    bool ornateTabletFrame = false,
    MushafSpreadSide spreadSide = MushafSpreadSide.single,
  }) {
    return MushafPageWidget(
      pageNumber: pageNum,
      controller: widget.controller,
      scrollEmbedded: embedded,
      ornateTabletFrame: ornateTabletFrame,
      spreadSide: spreadSide,
      onCenterTap: widget.controller.toggleHud,
      onWordTap: (word) => _handleWordSingleTap(context, word),
      onVerseMarkerTap: (word) => _handleVerseMarkerTap(word),
      onKhatmaBadgeTap: (matches) => _handleKhatmaBadgeTap(context, matches),
      onZoomChanged: (zoomed) {
        if (_isCurrentPageZoomed != zoomed) {
          setState(() => _isCurrentPageZoomed = zoomed);
        }
      },
      onAyahLongPress: (verseKey, tappedWord) =>
          _showAyahActionSheet(context, verseKey, tappedWord: tappedWord),
      onCompleteKhatmaTap: () => _handleCompleteKhatmaFromLastPage(context),
    );
  }

  void _openModalSheet(BuildContext context, Widget sheet) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
    );
  }

  String _enSurah(int id, String fallback) {
    final info = widget.controller.getSurahById(id);
    return info == null ? fallback : L10n.surahName(info);
  }

  Future<void> _handleWordSingleTap(BuildContext context, LineWord word) async {
    final isFirstTime = !widget.controller.hasShownSingleTapIntroDialog;
    unawaited(widget.controller.pronounceWord(word));

    if (isFirstTime && context.mounted) {
      widget.controller.markSingleTapIntroShown();
      await _showFirstTimeSingleTapDialog(context);
    }
  }

  Future<void> _handleVerseMarkerTap(LineWord word) async {
    await widget.controller.playAyahAudio(word.surahId, word.ayahNumber);
  }

  Future<void> _showFirstTimeSingleTapDialog(BuildContext context) async {
    final theme = widget.controller.theme;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: L10n.dir,
          child: AlertDialog(
            backgroundColor: theme.pageBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: theme.pageOuterBorder, width: 1.5),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.record_voice_over_rounded,
                  color: theme.ornamentPrimary,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(
                      'ميزة نطق الكلمات بالنقر المزدوج',
                      'Double-Tap Word Pronunciation',
                      'ڈبل ٹیپ پر لفظ کا تلفظ',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              tr(
                'عند النقر مرتين (نقر مزدوج) على أي كلمة في المصحف الشريف، سيقوم التطبيق بنطق الكلمة فوراً لمساعدتك على معرفة نطقها الصحيح أثناء القراءة.\n\n'
                    '• كما يمكنك لمس رقم الآية المزخرف ﴿١﴾ للاستماع إلى تلاوة الآية كاملة.\n'
                    '• يمكنك في أي وقت تعديل هذه الميزة أو إيقاف النقر المزدوج أو تفعيل تلاوة الآية تلقائياً بعد الكلمة من خلال «الإعدادات».',
                'Double-tap any word in the Holy Quran and the app will pronounce it right away, helping you learn the correct pronunciation as you read.\n\n'
                    '• You can also tap the decorated ayah number ﴿1﴾ to hear the whole ayah recited.\n'
                    '• At any time you can turn off double-tap pronunciation, or enable automatic ayah recitation after the word, from "Settings".',
                'قرآن کریم کے کسی بھی لفظ پر دو بار ٹیپ کرنے سے ایپ فوراً اس کا صحیح تلفظ سنائے گی۔\n\n'
                    '• پوری آیت کی تلاوت سننے کے لیے آیت کے مزین نمبر ﴿١﴾ پر ٹیپ کریں۔\n'
                    '• آپ کسی بھی وقت «ترتیبات» سے ڈبل ٹیپ تلفظ بند کر سکتے ہیں یا لفظ کے بعد خودکار تلاوت فعال کر سکتے ہیں۔',
              ),
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 14,
                height: 1.55,
                fontWeight: FontWeight.w600,
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  _openModalSheet(
                    context,
                    SettingsSheet(controller: widget.controller),
                  );
                },
                icon: Icon(
                  Icons.settings_rounded,
                  size: 18,
                  color: theme.ornamentPrimary,
                ),
                label: Text(
                  tr(tr('فتح الإعدادات', 'Open Settings'), 'Open settings'),
                  style: TextStyle(
                    color: theme.ornamentPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.ornamentPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(
                  tr(tr('حسناً، فهمت', 'Got it'), 'Got it'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showQuickReciterPicker(
    BuildContext context, {
    int? replaySurahId,
    int? replayAyahNumber,
    bool keepActiveWord = false,
  }) async {
    final theme = widget.controller.theme;
    final selected = await showModalBottomSheet<QuranReciter>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final current = widget.controller.selectedReciter;
        return Directionality(
          textDirection: L10n.dir,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: theme.pageBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border.all(color: theme.pageOuterBorder, width: 1.5),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.secondaryTextColor.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(
                        Icons.headphones_rounded,
                        color: theme.ornamentPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tr(
                          'اختر قارئ تلاوة الآية',
                          'Select Ayah Reciter',
                          'آیت کے قاری کا انتخاب کریں',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final reciter in QuranReciter.values) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(sheetCtx).pop(reciter),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: reciter == current
                              ? theme.ornamentPrimary.withValues(alpha: 0.14)
                              : theme.ornamentFill,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: reciter == current
                                ? theme.ornamentPrimary
                                : theme.pageInnerBorder,
                            width: reciter == current ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              reciter == current
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: reciter == current
                                  ? theme.ornamentPrimary
                                  : theme.secondaryTextColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                reciter.displayName,
                                style: TextStyle(
                                  color: theme.glyphColor,
                                  fontSize: 14,
                                  fontWeight: reciter == current
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (reciter != QuranReciter.values.last)
                      const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selected == null || selected == widget.controller.selectedReciter) {
      return;
    }
    _selectReciterAndReplay(
      selected,
      replaySurahId: replaySurahId,
      replayAyahNumber: replayAyahNumber,
      keepActiveWord: keepActiveWord,
      forceReplay: false,
    );
  }

  void _selectReciterAndReplay(
    QuranReciter reciter, {
    int? replaySurahId,
    int? replayAyahNumber,
    bool keepActiveWord = false,
    bool forceReplay = false,
  }) {
    final changed = reciter != widget.controller.selectedReciter;
    if (changed) {
      widget.controller.setSelectedReciter(reciter);
    }
    if (replaySurahId != null &&
        replayAyahNumber != null &&
        (forceReplay || widget.controller.audioService.isPlayingAyah)) {
      unawaited(
        widget.controller.playAyahAudio(
          replaySurahId,
          replayAyahNumber,
          keepActiveWord: keepActiveWord,
        ),
      );
    }
  }

  /// Clearly visible horizontal chip bar displaying all available reciters so
  /// users immediately discover multiple reciters without hunting for a dropdown.
  Widget _buildInlineReciterSelector(
    BuildContext context, {
    required int? replaySurahId,
    required int? replayAyahNumber,
    required bool keepActiveWord,
    required bool replayOnTap,
    bool compact = false,
  }) {
    final theme = widget.controller.theme;
    final current = widget.controller.selectedReciter;
    final reciterCount = QuranReciter.values.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.headphones_rounded,
                  size: compact ? 14 : 16,
                  color: theme.ornamentPrimary,
                ),
                const SizedBox(width: 5),
                Text(
                  tr(
                    'القارئ (${L10n.n(reciterCount)} قرّاء):',
                    'Reciter ($reciterCount reciters):',
                    'قاری (${L10n.n(reciterCount)} قراء):',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _showQuickReciterPicker(
                context,
                replaySurahId: replaySurahId,
                replayAyahNumber: replayAyahNumber,
                keepActiveWord: keepActiveWord,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('عرض الكل', 'All', 'سب'),
                      style: TextStyle(
                        color: theme.ornamentPrimary,
                        fontSize: compact ? 10.5 : 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: compact ? 15 : 16,
                      color: theme.ornamentPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 5 : 6),
        SizedBox(
          height: compact ? 30 : 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: QuranReciter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (ctx, idx) {
              final reciter = QuranReciter.values[idx];
              final isSelected = reciter == current;
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _selectReciterAndReplay(
                    reciter,
                    replaySurahId: replaySurahId,
                    replayAyahNumber: replayAyahNumber,
                    keepActiveWord: keepActiveWord,
                    forceReplay: replayOnTap,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 12,
                    vertical: compact ? 4 : 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.ornamentPrimary
                        : theme.pageBackground.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? theme.ornamentPrimary
                          : theme.ornamentPrimary.withValues(alpha: 0.45),
                      width: isSelected ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        reciter.shortDisplayName,
                        style: TextStyle(
                          color: isSelected ? Colors.white : theme.glyphColor,
                          fontSize: compact ? 11.5 : 12,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFloatingPronunciationBar(BuildContext context) {
    final theme = widget.controller.theme;
    final audio = widget.controller.audioService;
    final activeWord = audio.activeWord;
    final surahId = audio.activeSurahId ?? activeWord?.surahId ?? 1;
    final ayahNum = audio.activeAyahNumber ?? activeWord?.ayahNumber ?? 1;
    final surahInfo = widget.controller.getSurahById(surahId);
    final surahName = surahInfo == null ? '' : L10n.surahName(surahInfo);

    return Directionality(
      textDirection: L10n.dir,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: theme.pageBackground.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.ornamentPrimary, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.ornamentFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.pageInnerBorder),
                    ),
                    child: Text(
                      activeWord != null
                          ? activeWord.cleanWordUthmani
                          : tr(
                              'الآية ${L10n.n(ayahNum)}',
                              'Ayah ${L10n.n(ayahNum)}',
                            ),
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: activeWord != null ? 22 : 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          activeWord != null
                              ? tr(
                                  'سورة $surahName • آية ${L10n.n(ayahNum)} (كلمة ${L10n.n(activeWord.wordNumberInAyah)})',
                                  'Surah $surahName • Ayah ${L10n.n(ayahNum)} (word ${L10n.n(activeWord.wordNumberInAyah)})',
                                )
                              : tr(
                                  'سورة $surahName • تلاوة الآية ${L10n.n(ayahNum)}',
                                  'Surah $surahName • Reciting ayah ${L10n.n(ayahNum)}',
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (audio.isBusy) ...[
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: theme.ornamentPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ] else if (audio.isPlaying) ...[
                              const Icon(
                                Icons.volume_up_rounded,
                                size: 15,
                                color: Color(0xFF2B8A62),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                audio.statusMessage ??
                                    tr(
                                      'القارئ: ${widget.controller.selectedReciter.shortDisplayName}',
                                      'Reciter: ${widget.controller.selectedReciter.shortDisplayName}',
                                      'قاری: ${widget.controller.selectedReciter.shortDisplayName}',
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      color: theme.secondaryTextColor,
                      size: 20,
                    ),
                    onPressed: () =>
                        widget.controller.stopAudio(clearSelection: true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Always-visible horizontal reciter chip strip
              _buildInlineReciterSelector(
                context,
                replaySurahId: surahId,
                replayAyahNumber: ayahNum,
                keepActiveWord: activeWord != null,
                replayOnTap: true,
                compact: true,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (activeWord != null) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.glyphColor,
                          side: BorderSide(color: theme.ornamentPrimary),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () =>
                            widget.controller.pronounceWord(activeWord),
                        icon: Icon(
                          Icons.replay_rounded,
                          size: 17,
                          color: theme.ornamentPrimary,
                        ),
                        label: Text(
                          tr(tr('إعادة الكلمة', 'Replay Word'), 'Replay word'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: audio.isPlayingAyah
                            ? const Color(0xFFB54434)
                            : const Color(0xFF2B8A62),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        if (audio.isPlayingAyah) {
                          widget.controller.stopAudio(clearSelection: false);
                        } else {
                          widget.controller.playAyahAudio(
                            surahId,
                            ayahNum,
                            keepActiveWord: activeWord != null,
                          );
                        }
                      },
                      icon: Icon(
                        audio.isPlayingAyah
                            ? Icons.stop_rounded
                            : Icons.play_circle_fill_rounded,
                        size: 18,
                      ),
                      label: Text(
                        audio.isPlayingAyah
                            ? tr(tr('إيقاف التلاوة', 'Stop'), 'Stop recitation')
                            : tr(
                                tr('تلاوة الآية كاملة', 'Play Full Ayah'),
                                'Recite full ayah',
                              ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.ornamentPrimary,
                      side: BorderSide(color: theme.ornamentPrimary),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      showAyahExplanationSheet(
                        context,
                        controller: widget.controller,
                        verseKey: '$surahId:$ayahNum',
                        initialWord: activeWord,
                        initialTabIndex: activeWord != null ? 0 : 3,
                      );
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 17),
                    label: Text(
                      tr(
                        tr('المعنى والتفسير', 'Meaning & Tafsir'),
                        'Meaning & Tafsir',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => widget.controller.setAutoPlayAyahAfterWord(
                        !widget.controller.autoPlayAyahAfterWord,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: widget.controller.autoPlayAyahAfterWord
                              ? const Color(0xFF2B8A62).withValues(alpha: 0.15)
                              : theme.ornamentFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: widget.controller.autoPlayAyahAfterWord
                                ? const Color(0xFF2B8A62)
                                : theme.pageInnerBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.controller.autoPlayAyahAfterWord
                                  ? Icons.check_circle_rounded
                                  : Icons.playlist_play_rounded,
                              size: 15,
                              color: widget.controller.autoPlayAyahAfterWord
                                  ? const Color(0xFF2B8A62)
                                  : theme.secondaryTextColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              tr(
                                'تشغيل تلاوة الآية كاملة تلقائياً بعد نطق الكلمة (${widget.controller.selectedReciter.shortDisplayName})',
                                'Auto-play full ayah after the word (${widget.controller.selectedReciter.shortDisplayName})',
                              ),
                              style: TextStyle(
                                color: widget.controller.autoPlayAyahAfterWord
                                    ? const Color(0xFF2B8A62)
                                    : theme.secondaryTextColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleKhatmaBadgeTap(
    BuildContext context,
    List<({KhatmaRecord khatma, int slotNumber})> matches,
  ) {
    if (matches.isEmpty) return;
    final theme = widget.controller.theme;
    final currentActiveId = widget.controller.activeKhatma?.id;
    final labelText = matches
        .map((m) => '(${L10n.n(m.slotNumber)}) ${m.khatma.displayTitle}')
        .join('  •  ');
    final switchTarget = matches.firstWhere(
      (m) => m.khatma.id != currentActiveId,
      orElse: () => matches.first,
    );
    final canSwitch = switchTarget.khatma.id != currentActiveId;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          backgroundColor: theme.hudSurface,
          content: Directionality(
            textDirection: L10n.dir,
            child: Row(
              children: [
                const Icon(
                  Icons.flag_rounded,
                  color: Color(0xFF2B8A62),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(
                      'علامة الختمة: $labelText',
                      'Khatma mark: $labelText',
                      'ختمہ کا نشان: $labelText',
                    ),
                    style: TextStyle(
                      color: theme.hudText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          action: canSwitch
              ? SnackBarAction(
                  label: tr('تفعيل', 'Switch', 'منتخب کریں'),
                  textColor: const Color(0xFF6AE0A7),
                  onPressed: () {
                    widget.controller.selectActiveKhatma(
                      switchTarget.khatma.id,
                    );
                  },
                )
              : null,
        ),
      );
  }

  Future<void> _showQuickKhatmaSwitcher(BuildContext context) async {
    final openKhatmas = widget.controller.activeKhatmas;
    if (openKhatmas.isEmpty) {
      _openModalSheet(context, KhatmaSheet(controller: widget.controller));
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (ctx, _) {
            final theme = widget.controller.theme;
            final list = widget.controller.activeKhatmas;
            final focusedId = widget.controller.activeKhatma?.id;
            final showSlots = list.length >= 2;

            return Directionality(
              textDirection: L10n.dir,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                ),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                  border: Border.all(color: theme.pageOuterBorder, width: 1.4),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.secondaryTextColor.withValues(
                              alpha: 0.35,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.workspace_premium_rounded,
                                color: Color(0xFF2B8A62),
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                tr(
                                  'الختمات المفتوحة (${L10n.n(list.length)})',
                                  'Open Khatmas (${L10n.n(list.length)})',
                                  'جاری ختمے (${L10n.n(list.length)})',
                                ),
                                style: TextStyle(
                                  color: theme.glyphColor,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _openModalSheet(
                                context,
                                KhatmaSheet(controller: widget.controller),
                              );
                            },
                            icon: Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: theme.ornamentPrimary,
                            ),
                            label: Text(
                              tr('التفاصيل', 'Details', 'تفصیلات'),
                              style: TextStyle(
                                color: theme.ornamentPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: list.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final k = list[idx];
                            final slot = idx + 1;
                            final isFocused = k.id == focusedId;
                            final mark = k.currentMark;
                            final pct = (k.progressRatio * 100).clamp(
                              0.0,
                              100.0,
                            );
                            final surahLabel = mark != null
                                ? _enSurah(mark.surahId, mark.surahNameArabic)
                                : null;

                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.of(sheetCtx).pop();
                                widget.controller.selectActiveKhatma(
                                  k.id,
                                  jumpToMark: true,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: isFocused
                                      ? const Color(
                                          0xFF2B8A62,
                                        ).withValues(alpha: 0.12)
                                      : theme.ornamentFill,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isFocused
                                        ? const Color(0xFF2B8A62)
                                        : theme.pageInnerBorder,
                                    width: isFocused ? 1.6 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (showSlots) ...[
                                      Container(
                                        width: 28,
                                        height: 28,
                                        alignment: Alignment.center,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF1F7A53),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          L10n.n(slot),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                    ] else ...[
                                      Container(
                                        width: 28,
                                        height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF2B8A62,
                                          ).withValues(alpha: 0.16),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.flag_rounded,
                                          size: 16,
                                          color: Color(0xFF1F7A53),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  k.displayTitle,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: theme.glyphColor,
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              if (isFocused) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF2B8A62,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    tr(
                                                      'النشطة',
                                                      'Active',
                                                      'فعال',
                                                    ),
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            mark != null
                                                ? tr(
                                                    'سورة ${mark.surahNameArabic} • آية ${L10n.n(mark.ayahNumber)} • ص ${L10n.n(mark.pageNumber)} (${L10n.n(pct.toStringAsFixed(0))}٪)',
                                                    'Surah $surahLabel • Ayah ${mark.ayahNumber} • p. ${mark.pageNumber} (${pct.toStringAsFixed(0)}%)',
                                                    'سورۃ ${mark.surahNameArabic} • آیت ${L10n.n(mark.ayahNumber)} • ص ${L10n.n(mark.pageNumber)} (${L10n.n(pct.toStringAsFixed(0))}٪)',
                                                  )
                                                : tr(
                                                    'البداية • سورة الفاتحة (ص ١)',
                                                    'Start • Surah Al-Fatihah (p. 1)',
                                                    'آغاز • سورۃ الفاتحہ (ص ١)',
                                                  ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: theme.secondaryTextColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: tr(
                                        'إعادة تسمية',
                                        'Rename',
                                        'نام تبدیل کریں',
                                      ),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: theme.ornamentPrimary,
                                      ),
                                      onPressed: () async {
                                        await showRenameKhatmaDialog(
                                          ctx,
                                          controller: widget.controller,
                                          khatma: k,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2B8A62),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              onPressed: () async {
                                Navigator.of(sheetCtx).pop();
                                await showStartNewKhatmaDialog(
                                  context,
                                  controller: widget.controller,
                                );
                              },
                              icon: const Icon(Icons.add_rounded, size: 19),
                              label: Text(
                                tr(
                                  'بدء ختمة جديدة',
                                  'New Khatma',
                                  'نیا ختمہ شروع کریں',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: theme.glyphColor,
                              side: BorderSide(color: theme.pageInnerBorder),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _openModalSheet(
                                context,
                                KhatmaSheet(controller: widget.controller),
                              );
                            },
                            icon: const Icon(
                              Icons.workspace_premium_outlined,
                              size: 18,
                            ),
                            label: Text(
                              tr('كل الختمات', 'All Khatmas', 'تمام ختمے'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleCompleteKhatmaFromLastPage(BuildContext context) async {
    final openKhatmas = widget.controller.activeKhatmas;
    if (openKhatmas.isEmpty) {
      final confirmed = await _showNoActiveKhatmaConfirmationDialog(context);
      if (!context.mounted || !confirmed) return;
      final completed = await widget.controller.completeActiveKhatma(
        createIfNone: true,
      );
      if (!context.mounted || completed == null) return;
      await showKhatmaReportModal(
        context,
        controller: widget.controller,
        khatma: completed,
        isJustCompletedCelebration: true,
      );
      return;
    }

    int? targetId = widget.controller.activeKhatma?.id;
    if (openKhatmas.length >= 2) {
      final theme = widget.controller.theme;
      targetId = await showDialog<int>(
        context: context,
        builder: (dialogCtx) {
          return Directionality(
            textDirection: L10n.dir,
            child: AlertDialog(
              backgroundColor: theme.pageBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: theme.pageOuterBorder, width: 1.5),
              ),
              title: Text(
                tr(
                  'اختر الختمة المراد إتمامها',
                  'Choose Khatma to Complete',
                  'مکمل کرنے کے لیے ختمہ منتخب کریں',
                ),
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < openKhatmas.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color:
                              openKhatmas[i].id ==
                                  widget.controller.activeKhatma?.id
                              ? const Color(0xFF2B8A62)
                              : theme.pageInnerBorder,
                        ),
                      ),
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: const Color(0xFF1F7A53),
                        child: Text(
                          L10n.n(i + 1),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      title: Text(
                        openKhatmas[i].displayTitle,
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      onTap: () => Navigator.of(dialogCtx).pop(openKhatmas[i].id),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(tr('إلغاء', 'Cancel', 'منسوخ')),
                ),
              ],
            ),
          );
        },
      );
      if (!context.mounted || targetId == null) return;
    }

    final completed = await widget.controller.completeActiveKhatma(
      khatmaId: targetId,
      createIfNone: false,
    );
    if (!context.mounted || completed == null) return;
    await showKhatmaReportModal(
      context,
      controller: widget.controller,
      khatma: completed,
      isJustCompletedCelebration: true,
    );
  }

  Future<bool> _showNoActiveKhatmaConfirmationDialog(
    BuildContext context,
  ) async {
    final theme = widget.controller.theme;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: L10n.dir,
          child: AlertDialog(
            backgroundColor: theme.pageBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: theme.pageOuterBorder, width: 1.5),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: theme.ornamentPrimary,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(
                      tr('لم يتم بدء ختمة جديدة', 'No Active Khatma'),
                      'No khatma started',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              tr(
                tr(
                  'لا توجد ختمة جارية حالياً، ولا يمكن إتمام ختمة لم يتم بدؤها مسبقاً.\n\nهل تؤكد إضافة ختمة جديدة الآن وإتمامها فوراً؟',
                  'There is no active Khatma. Do you want to create a new Khatma and mark it completed now?',
                ),
                'There is no active khatma, and a khatma cannot be completed before it is started.\n\nDo you want to add a new khatma now and complete it immediately?',
              ),
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 14.5,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: Text(
                  tr(tr('إلغاء', 'Cancel'), 'Cancel'),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2B8A62),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  tr(
                    tr('إضافة ختمة وإتمامها الآن', 'Add & Complete Now'),
                    'Add khatma & complete now',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        );
      },
    );
    return result ?? false;
  }

  Future<void> _showAyahActionSheet(
    BuildContext context,
    String verseKey, {
    LineWord? tappedWord,
  }) async {
    final ayah = await widget.controller.getAyahRecord(verseKey);
    if (!context.mounted || ayah == null) return;

    Color selectedHighlightColor =
        widget.controller.isAyahBookmarked(ayah.verseKey)
        ? widget.controller.highlightColorForAyah(ayah.verseKey)
        : widget.controller.savedAyahHighlightColor;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
            final theme = widget.controller.theme;
            final audio = widget.controller.audioService;
            final isBookmarked = widget.controller.isAyahBookmarked(
              ayah.verseKey,
            );
            final activeKhatma = widget.controller.activeKhatma;
            final openKhatmas = widget.controller.activeKhatmas;
            final hasMultiKhatmas = openKhatmas.length >= 2;
            final activeSlot = activeKhatma != null
                ? widget.controller.openSlotNumberFor(activeKhatma.id)
                : null;
            final isFocusedKhatmaMark =
                activeKhatma != null &&
                activeKhatma.currentMark?.verseKey == ayah.verseKey;
            final otherOpenKhatmas = activeKhatma != null
                ? openKhatmas
                      .where((k) => k.id != activeKhatma.id)
                      .toList(growable: false)
                : const <KhatmaRecord>[];

            final surahInfo = widget.controller.getSurahById(ayah.surahId);
            final ayahSurahName = surahInfo != null
                ? L10n.surahName(surahInfo)
                : ayah.surahNameArabic;
            return Directionality(
              textDirection: L10n.dir,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.90,
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  decoration: BoxDecoration(
                    color: theme.pageBackground,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    border: Border.all(color: theme.pageOuterBorder, width: 1.5),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.secondaryTextColor.withValues(
                              alpha: 0.35,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            tr(
                              'سورة $ayahSurahName • الآية ${L10n.n(ayah.ayahNumber)}',
                              'Surah $ayahSurahName • Ayah ${L10n.n(ayah.ayahNumber)}',
                            ),
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.ornamentFill,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: theme.pageInnerBorder),
                            ),
                            child: Text(
                              tr(
                                'ص ${L10n.n(ayah.pageNumber)} • جزء ${L10n.n(ayah.juzNumber)}',
                                'p. ${L10n.n(ayah.pageNumber)} • Juz ${L10n.n(ayah.juzNumber)}',
                              ),
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 1. Khatma Progress Mark Button at the TOP of the pop-up menu
                      if (isFocusedKhatmaMark)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.bookmarkRibbon,
                            side: BorderSide(
                              color: theme.bookmarkRibbon,
                              width: 1.4,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () async {
                            final updated = await widget.controller
                                .deleteCurrentKhatmaMark(activeKhatma.id);
                            if (!sheetCtx.mounted) return;
                            Navigator.of(sheetCtx).pop();
                            if (!context.mounted) return;
                            final prev = updated?.currentMark;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  duration: const Duration(milliseconds: 1800),
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: theme.hudSurface,
                                  content: Directionality(
                                    textDirection: L10n.dir,
                                    child: Text(
                                      prev != null
                                          ? tr(
                                              'تم حذف علامة ${activeKhatma.displayTitle} والعودة للموضع السابق: سورة ${prev.surahNameArabic} آية ${L10n.n(prev.ayahNumber)}',
                                              '${activeKhatma.displayTitle} mark removed; returned to Surah ${_enSurah(prev.surahId, prev.surahNameArabic)} ayah ${L10n.n(prev.ayahNumber)}',
                                              '${activeKhatma.displayTitle} کا نشان ہٹا کر پچھلے مقام پر واپس آ گئے: سورۃ ${prev.surahNameArabic} آیت ${L10n.n(prev.ayahNumber)}',
                                            )
                                          : tr(
                                              'تم حذف علامة ${activeKhatma.displayTitle}',
                                              '${activeKhatma.displayTitle} mark removed',
                                              '${activeKhatma.displayTitle} کا نشان ہٹا دیا گیا',
                                            ),
                                      style: TextStyle(color: theme.hudText),
                                    ),
                                  ),
                                ),
                              );
                          },
                          icon: const Icon(Icons.undo_rounded, size: 20),
                          label: Text(
                            hasMultiKhatmas && activeSlot != null
                                ? tr(
                                    'حذف علامة (${L10n.n(activeSlot)}) ${activeKhatma.displayTitle}',
                                    'Remove mark for (${L10n.n(activeSlot)}) ${activeKhatma.displayTitle}',
                                    '(${L10n.n(activeSlot)}) ${activeKhatma.displayTitle} کا نشان ہٹائیں',
                                  )
                                : tr(
                                    'حذف علامة الختمة (العودة للموضع السابق)',
                                    'Remove khatma mark (return to previous)',
                                    'ختمہ کا نشان ہٹائیں (پچھلے مقام پر واپس)',
                                  ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2B8A62),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () async {
                            final isLastAyah =
                                ayah.id >= 6236 ||
                                (ayah.surahId == 114 && ayah.ayahNumber == 6);
                            if (activeKhatma == null && isLastAyah) {
                              Navigator.of(sheetCtx).pop();
                              if (!context.mounted) return;
                              final confirmed =
                                  await _showNoActiveKhatmaConfirmationDialog(
                                    context,
                                  );
                              if (!context.mounted || !confirmed) return;
                              final completed = await widget.controller
                                  .completeActiveKhatma(createIfNone: true);
                              if (!context.mounted || completed == null) return;
                              await showKhatmaReportModal(
                                context,
                                controller: widget.controller,
                                khatma: completed,
                                isJustCompletedCelebration: true,
                              );
                              return;
                            }

                            final res = await widget.controller.markKhatmaAyah(
                              ayah,
                              khatmaId: activeKhatma?.id,
                            );
                            if (!sheetCtx.mounted) return;
                            Navigator.of(sheetCtx).pop();
                            if (!context.mounted) return;

                            if (res.justCompleted) {
                              await showKhatmaReportModal(
                                context,
                                controller: widget.controller,
                                khatma: res.khatma,
                                isJustCompletedCelebration: true,
                              );
                            } else {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    duration: const Duration(
                                      milliseconds: 1600,
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                    backgroundColor: theme.hudSurface,
                                    content: Directionality(
                                      textDirection: L10n.dir,
                                      child: Text(
                                        tr(
                                          'تم تحديث علامة ${res.khatma.displayTitle} عند سورة ${ayah.surahNameArabic} آية ${L10n.n(ayah.ayahNumber)}',
                                          '${res.khatma.displayTitle} mark updated at Surah $ayahSurahName ayah ${L10n.n(ayah.ayahNumber)}',
                                          '${res.khatma.displayTitle} کا نشان سورۃ ${ayah.surahNameArabic} آیت ${L10n.n(ayah.ayahNumber)} پر اپ ڈیٹ ہو گیا',
                                        ),
                                        style: TextStyle(color: theme.hudText),
                                      ),
                                    ),
                                  ),
                                );
                            }
                          },
                          icon: hasMultiKhatmas && activeSlot != null
                              ? Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    L10n.n(activeSlot),
                                    style: const TextStyle(
                                      color: Color(0xFF1F7A53),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      height: 1.0,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.flag_rounded, size: 22),
                          label: Text(
                            activeKhatma != null
                                ? (hasMultiKhatmas
                                      ? tr(
                                          'تحديد علامة: ${activeKhatma.displayTitle}',
                                          'Set mark for: ${activeKhatma.displayTitle}',
                                          'نشان لگائیں: ${activeKhatma.displayTitle}',
                                        )
                                      : tr(
                                          'تحديد كعلامة ${activeKhatma.displayTitle}',
                                          'Set as ${activeKhatma.displayTitle} mark',
                                          '${activeKhatma.displayTitle} کا نشان مقرر کریں',
                                        ))
                                : tr(
                                    'بدء ختمة جديدة وتحديد هذه الآية كعلامة',
                                    'Start a new khatma and mark this ayah',
                                    'نیا ختمہ شروع کریں اور اس آیت پر نشان لگائیں',
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      if (otherOpenKhatmas.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.ornamentFill,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.pageInnerBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(
                                  'أو تحديث علامة ختمة أخرى مفتوحة:',
                                  'Or update another open Khatma:',
                                  'یا کسی اور جاری ختمہ کا نشان اپ ڈیٹ کریں:',
                                ),
                                style: TextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final other in otherOpenKhatmas)
                                    Builder(
                                      builder: (_) {
                                        final slot =
                                            widget.controller.openSlotNumberFor(
                                              other.id,
                                            ) ??
                                            1;
                                        final isMarkedHere =
                                            other.currentMark?.verseKey ==
                                            ayah.verseKey;
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          onTap: () async {
                                            if (isMarkedHere) {
                                              await widget.controller
                                                  .deleteCurrentKhatmaMark(
                                                    other.id,
                                                  );
                                              if (!sheetCtx.mounted) return;
                                              Navigator.of(sheetCtx).pop();
                                              if (!context.mounted) return;
                                              ScaffoldMessenger.of(context)
                                                ..hideCurrentSnackBar()
                                                ..showSnackBar(
                                                  SnackBar(
                                                    duration: const Duration(
                                                      milliseconds: 1600,
                                                    ),
                                                    behavior: SnackBarBehavior
                                                        .floating,
                                                    backgroundColor:
                                                        theme.hudSurface,
                                                    content: Directionality(
                                                      textDirection: L10n.dir,
                                                      child: Text(
                                                        tr(
                                                          'تم حذف علامة ${other.displayTitle}',
                                                          '${other.displayTitle} mark removed',
                                                          '${other.displayTitle} کا نشان ہٹا دیا گیا',
                                                        ),
                                                        style: TextStyle(
                                                          color: theme.hudText,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              return;
                                            }
                                            final res = await widget.controller
                                                .markKhatmaAyah(
                                                  ayah,
                                                  khatmaId: other.id,
                                                );
                                            if (!sheetCtx.mounted) return;
                                            Navigator.of(sheetCtx).pop();
                                            if (!context.mounted) return;
                                            if (res.justCompleted) {
                                              await showKhatmaReportModal(
                                                context,
                                                controller: widget.controller,
                                                khatma: res.khatma,
                                                isJustCompletedCelebration:
                                                    true,
                                              );
                                            } else {
                                              ScaffoldMessenger.of(context)
                                                ..hideCurrentSnackBar()
                                                ..showSnackBar(
                                                  SnackBar(
                                                    duration: const Duration(
                                                      milliseconds: 1600,
                                                    ),
                                                    behavior: SnackBarBehavior
                                                        .floating,
                                                    backgroundColor:
                                                        theme.hudSurface,
                                                    content: Directionality(
                                                      textDirection: L10n.dir,
                                                      child: Text(
                                                        tr(
                                                          'تم تحديث علامة (${L10n.n(slot)}) ${res.khatma.displayTitle}',
                                                          'Updated mark for (${L10n.n(slot)}) ${res.khatma.displayTitle}',
                                                          '(${L10n.n(slot)}) ${res.khatma.displayTitle} کا نشان اپ ڈیٹ ہو گیا',
                                                        ),
                                                        style: TextStyle(
                                                          color: theme.hudText,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isMarkedHere
                                                  ? theme.bookmarkRibbon
                                                        .withValues(alpha: 0.12)
                                                  : const Color(
                                                      0xFF2B8A62,
                                                    ).withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: isMarkedHere
                                                    ? theme.bookmarkRibbon
                                                    : const Color(0xFF2B8A62),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 19,
                                                  height: 19,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: isMarkedHere
                                                        ? theme.bookmarkRibbon
                                                        : const Color(
                                                            0xFF1F7A53,
                                                          ),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Text(
                                                    L10n.n(slot),
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      height: 1.0,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                ConstrainedBox(
                                                  constraints:
                                                      const BoxConstraints(
                                                        maxWidth: 160,
                                                      ),
                                                  child: Text(
                                                    isMarkedHere
                                                        ? tr(
                                                            'حذف: ${other.displayTitle}',
                                                            'Remove: ${other.displayTitle}',
                                                            'ہٹائیں: ${other.displayTitle}',
                                                          )
                                                        : other.displayTitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: isMarkedHere
                                                          ? theme.bookmarkRibbon
                                                          : const Color(
                                                              0xFF1F7A53,
                                                            ),
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),

                      // 2. Word Pronunciation & Full Ayah Recitation Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.ornamentFill,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.ornamentPrimary.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (tappedWord != null &&
                                !tappedWord.isStandaloneVerseMarker) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.record_voice_over_rounded,
                                        color: theme.ornamentPrimary,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        tr(
                                          'الكلمة المحددة (رقم ${L10n.n(tappedWord.wordNumberInAyah)}):',
                                          'Selected word (#${L10n.n(tappedWord.wordNumberInAyah)}):',
                                        ),
                                        style: TextStyle(
                                          color: theme.secondaryTextColor,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.pageBackground,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: theme.ornamentPrimary,
                                      ),
                                    ),
                                    child: Text(
                                      tappedWord.cleanWordUthmani,
                                      style: TextStyle(
                                        color: theme.glyphColor,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            Row(
                              children: [
                                if (tappedWord != null &&
                                    !tappedWord.isStandaloneVerseMarker) ...[
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: theme.ornamentPrimary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: () {
                                        widget.controller.pronounceWord(
                                          tappedWord,
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.volume_up_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        tr(
                                          tr('نطق الكلمة', 'Pronounce Word'),
                                          'Pronounce word',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          audio.isPlayingAyah &&
                                              audio.activeVerseKey ==
                                                  ayah.verseKey
                                          ? const Color(0xFFB54434)
                                          : const Color(0xFF2B8A62),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () {
                                      if (audio.isPlayingAyah &&
                                          audio.activeVerseKey ==
                                              ayah.verseKey) {
                                        widget.controller.stopAudio(
                                          clearSelection: false,
                                        );
                                      } else {
                                        widget.controller.playAyahAudio(
                                          ayah.surahId,
                                          ayah.ayahNumber,
                                          keepActiveWord: tappedWord != null,
                                        );
                                      }
                                    },
                                    icon: Icon(
                                      audio.isPlayingAyah &&
                                              audio.activeVerseKey ==
                                                  ayah.verseKey
                                          ? Icons.stop_rounded
                                          : Icons.play_circle_fill_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      audio.isPlayingAyah &&
                                              audio.activeVerseKey ==
                                                  ayah.verseKey
                                          ? tr('إيقاف الآية', 'Stop ayah')
                                          : tr(
                                              tr(
                                                'تلاوة الآية كاملة',
                                                'Play Full Ayah',
                                              ),
                                              'Recite full ayah',
                                            ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Always-visible horizontal reciter switcher right inside the Ayah menu
                            _buildInlineReciterSelector(
                              sheetCtx,
                              replaySurahId: ayah.surahId,
                              replayAyahNumber: ayah.ayahNumber,
                              keepActiveWord: tappedWord != null,
                              replayOnTap: false,
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  widget.controller.setAutoPlayAyahAfterWord(
                                    !widget.controller.autoPlayAyahAfterWord,
                                  ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      widget.controller.autoPlayAyahAfterWord
                                          ? Icons.check_box_rounded
                                          : Icons
                                                .check_box_outline_blank_rounded,
                                      size: 18,
                                      color:
                                          widget
                                              .controller
                                              .autoPlayAyahAfterWord
                                          ? const Color(0xFF2B8A62)
                                          : theme.secondaryTextColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        tr(
                                          'تشغيل تلاوة الآية كاملة تلقائياً بعد انتهاء نطق الكلمة (${widget.controller.selectedReciter.shortDisplayName})',
                                          'Auto-play the full ayah after the word finishes (${widget.controller.selectedReciter.shortDisplayName})',
                                        ),
                                        style: TextStyle(
                                          color: theme.secondaryTextColor,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 130),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.ornamentFill,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.pageInnerBorder),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            '${ayah.textUthmani} ﴿${L10n.n(ayah.ayahNumber)}﴾',
                            textDirection: L10n.dir,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 18,
                              height: 1.7,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Ayah Explanation Button (Word Meanings + Summary + Detailed Tafsir)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.ornamentPrimary,
                          backgroundColor: theme.ornamentPrimary.withValues(
                            alpha: 0.08,
                          ),
                          side: BorderSide(
                            color: theme.ornamentPrimary,
                            width: 1.4,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          showAyahExplanationSheet(
                            context,
                            controller: widget.controller,
                            verseKey: ayah.verseKey,
                            initialWord: tappedWord,
                            initialTabIndex:
                                tappedWord != null &&
                                    !tappedWord.isStandaloneVerseMarker
                                ? 0
                                : 3,
                          );
                        },
                        icon: const Icon(Icons.menu_book_rounded, size: 20),
                        label: Text(
                          tr(
                            'معاني الكلمات وتفسير الآية (المختصر والتفصيلي)',
                            'Word meanings & ayah tafsir (brief and detailed)',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Quick Direct Buttons: Word I'rab (إعراب) + Tajweed Rules (التجويد)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.glyphColor,
                                backgroundColor: theme.ornamentFill,
                                side: BorderSide(
                                  color: theme.ornamentPrimary,
                                  width: 1.3,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(sheetCtx).pop();
                                showAyahExplanationSheet(
                                  context,
                                  controller: widget.controller,
                                  verseKey: ayah.verseKey,
                                  initialWord: tappedWord,
                                  initialTabIndex: 1,
                                );
                              },
                              icon: Icon(
                                Icons.account_tree_rounded,
                                size: 18,
                                color: theme.ornamentPrimary,
                              ),
                              label: Text(
                                tappedWord != null &&
                                        !tappedWord.isStandaloneVerseMarker
                                    ? tr(
                                        'إعراب الكلمة',
                                        "Word I'rab",
                                        'لفظ کا اعراب',
                                      )
                                    : tr(
                                        'إعراب الآية',
                                        "Ayah I'rab",
                                        'آیت کا اعراب',
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.glyphColor,
                                backgroundColor: theme.ornamentFill,
                                side: BorderSide(
                                  color: theme.ornamentPrimary,
                                  width: 1.3,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(sheetCtx).pop();
                                showAyahExplanationSheet(
                                  context,
                                  controller: widget.controller,
                                  verseKey: ayah.verseKey,
                                  initialWord: tappedWord,
                                  initialTabIndex: 2,
                                );
                              },
                              icon: Icon(
                                Icons.palette_rounded,
                                size: 18,
                                color: theme.ornamentPrimary,
                              ),
                              label: Text(
                                tr(
                                  'أحكام التجويد',
                                  'Tajweed Rules',
                                  'احکامِ تجوید',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Share Ayah / Ayat Button (Decorated Image or Text with/without Tashkeel)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.ornamentPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          showShareAyahsSheet(
                            context,
                            controller: widget.controller,
                            initialAyah: ayah,
                          );
                        },
                        icon: const Icon(Icons.ios_share_rounded, size: 20),
                        label: Text(
                          tr(
                            'مشاركة الآية أو عدة آيات (صورة مزخرفة أو نص)',
                            'Share Ayah / Ayat (Decorated Image or Text)',
                            'آیت یا آیات شیئر کریں (خوبصورت تصویر یا متن)',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Ayah Highlight Color Picker (select color, then press Save Ayah to apply)
                      Builder(
                        builder: (context) {
                          final activeHighlightColor = selectedHighlightColor;
                          return Container(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(
                              color: theme.ornamentFill,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: activeHighlightColor.withValues(
                                  alpha: isBookmarked ? 0.70 : 0.45,
                                ),
                                width: isBookmarked ? 1.4 : 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.border_color_rounded,
                                          size: 16,
                                          color: activeHighlightColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          tr(
                                            'لون تمييز الآية',
                                            'Highlight Color',
                                            'آیت کا نمایاں رنگ',
                                          ),
                                          style: TextStyle(
                                            color: theme.glyphColor,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isBookmarked)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: activeHighlightColor
                                              .withValues(alpha: 0.18),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: activeHighlightColor
                                                .withValues(alpha: 0.65),
                                          ),
                                        ),
                                        child: Text(
                                          tr(
                                            'مميزة',
                                            'Highlighted',
                                            'نمایاں',
                                          ),
                                          style: TextStyle(
                                            color: activeHighlightColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: List.generate(
                                    MushafController
                                        .savedHighlightPalette
                                        .length,
                                    (idx) {
                                      final item = MushafController
                                          .savedHighlightPalette[idx];
                                      final isSel =
                                          activeHighlightColor.toARGB32() ==
                                          item.color.toARGB32();
                                      return Tooltip(
                                        message: tr(item.ar, item.en),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setSheetState(() {
                                              selectedHighlightColor =
                                                  item.color;
                                            });
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 140,
                                            ),
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: item.color,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSel
                                                    ? theme.glyphColor
                                                    : Colors.white.withValues(
                                                        alpha: 0.55,
                                                      ),
                                                width: isSel ? 2.6 : 1.4,
                                              ),
                                              boxShadow: isSel
                                                  ? [
                                                      BoxShadow(
                                                        color: item.color
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                        blurRadius: 6,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: isSel
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    color: Colors.white,
                                                    size: 18,
                                                  )
                                                : null,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final savedColor = isBookmarked
                                    ? widget.controller.highlightColorForAyah(
                                        ayah.verseKey,
                                      )
                                    : null;
                                final hasNewColor =
                                    isBookmarked &&
                                    savedColor != null &&
                                    savedColor.toARGB32() !=
                                        selectedHighlightColor.toARGB32();
                                final shouldSaveOrUpdate =
                                    !isBookmarked || hasNewColor;
                                return OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: shouldSaveOrUpdate
                                        ? selectedHighlightColor
                                        : theme.bookmarkRibbon,
                                    backgroundColor: shouldSaveOrUpdate
                                        ? selectedHighlightColor.withValues(
                                            alpha: 0.10,
                                          )
                                        : null,
                                    side: BorderSide(
                                      color: shouldSaveOrUpdate
                                          ? selectedHighlightColor
                                          : theme.bookmarkRibbon,
                                      width: 1.4,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () async {
                                    if (shouldSaveOrUpdate) {
                                      await widget.controller
                                          .saveOrUpdateAyahHighlight(
                                            ayah,
                                            selectedHighlightColor,
                                          );
                                      if (!sheetCtx.mounted) return;
                                      Navigator.of(sheetCtx).pop();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            duration: const Duration(
                                              milliseconds: 1400,
                                            ),
                                            behavior: SnackBarBehavior.floating,
                                            backgroundColor: theme.hudSurface,
                                            content: Directionality(
                                              textDirection: L10n.dir,
                                              child: Text(
                                                hasNewColor
                                                    ? tr(
                                                        'تم تحديث لون الآية وحفظها',
                                                        'Ayah highlight color updated',
                                                        'آیت کا رنگ اپ ڈیٹ اور محفوظ ہو گیا',
                                                      )
                                                    : tr(
                                                        'تم تلوين الآية وحفظها في العلامات المرجعية',
                                                        'Ayah highlighted and saved to bookmarks',
                                                        'آیت کو رنگ دے کر بک مارکس میں محفوظ کر دیا گیا',
                                                      ),
                                                style: TextStyle(
                                                  color: theme.hudText,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                    } else {
                                      await widget.controller
                                          .toggleAyahBookmark(ayah);
                                      if (!sheetCtx.mounted) return;
                                      Navigator.of(sheetCtx).pop();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            duration: const Duration(
                                              milliseconds: 1400,
                                            ),
                                            behavior: SnackBarBehavior.floating,
                                            backgroundColor: theme.hudSurface,
                                            content: Directionality(
                                              textDirection: L10n.dir,
                                              child: Text(
                                                tr(
                                                  'تم إزالة الآية من العلامات المرجعية',
                                                  'Ayah removed from bookmarks',
                                                  'آیت بک مارکس سے ہٹا دی گئی',
                                                ),
                                                style: TextStyle(
                                                  color: theme.hudText,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                    }
                                  },
                                  icon: Icon(
                                    hasNewColor
                                        ? Icons.check_circle_outline_rounded
                                        : isBookmarked
                                        ? Icons.bookmark_remove_outlined
                                        : Icons.bookmark_add_outlined,
                                    size: 20,
                                  ),
                                  label: Text(
                                    hasNewColor
                                        ? tr(
                                            'حفظ اللون',
                                            'Save Color',
                                            'رنگ محفوظ کریں',
                                          )
                                        : isBookmarked
                                        ? tr(
                                            'إزالة الحفظ',
                                            'Remove Save',
                                            'محفوظ ہٹائیں',
                                          )
                                        : tr(
                                            'حفظ الآية',
                                            'Save Ayah',
                                            'آیت محفوظ کریں',
                                          ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.ornamentPrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () async {
                                final formatted = tr(
                                  '﴿ ${ayah.textUthmani} ﴾ [سورة ${ayah.surahNameArabic}: ${L10n.n(ayah.ayahNumber)}]',
                                  '﴿ ${ayah.textUthmani} ﴾ [Surah $ayahSurahName: ${L10n.n(ayah.ayahNumber)}]',
                                );
                                await Clipboard.setData(
                                  ClipboardData(text: formatted),
                                );
                                if (!sheetCtx.mounted) return;
                                Navigator.of(sheetCtx).pop();
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      duration: const Duration(
                                        milliseconds: 1500,
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: theme.hudSurface,
                                      content: Directionality(
                                        textDirection: L10n.dir,
                                        child: Text(
                                          tr(
                                            'تم نسخ الآية الكريمة إلى الحافظة',
                                            'Ayah copied to clipboard',
                                          ),
                                          style: TextStyle(
                                            color: theme.hudText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 19),
                              label: Text(
                                tr('نسخ الآية', 'Copy ayah'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            );
          },
        );
          },
        );
      },
    );

    if (mounted && widget.controller.selectedVerseKey == verseKey) {
      widget.controller.selectVerse(null);
    }
  }
}

/// Rotation-safe single-page RTL pager.
/// Always initializes to [MushafController.currentPage] when mounted (preventing
/// resets to Page 1 when rotating between Portrait and Landscape Two-Page Spread),
/// and renders a realistic 3D page-turn animation when swiping in Landscape.
class _SingleMushafPager extends StatefulWidget {
  final MushafController controller;
  final bool locked;
  final bool isLandscape;
  final VoidCallback onResetZoom;
  final Widget Function(BuildContext context, int pageNumber) pageBuilder;

  const _SingleMushafPager({
    required this.controller,
    required this.locked,
    required this.isLandscape,
    required this.onResetZoom,
    required this.pageBuilder,
  });

  @override
  State<_SingleMushafPager> createState() => _SingleMushafPagerState();
}

class _SingleMushafPagerState extends State<_SingleMushafPager> {
  late final PageController _pageController;
  double _currentPageOffset = 0.0;

  @override
  void initState() {
    super.initState();
    final initialIdx = (widget.controller.currentPage - 1).clamp(0, 603);
    _currentPageOffset = initialIdx.toDouble();
    _pageController = PageController(initialPage: initialIdx)
      ..addListener(_onScrollTick);
    widget.controller.singlePageJumpHandler = _jumpToPage;
  }

  @override
  void dispose() {
    if (widget.controller.singlePageJumpHandler == _jumpToPage) {
      widget.controller.singlePageJumpHandler = null;
    }
    _pageController.removeListener(_onScrollTick);
    _pageController.dispose();
    super.dispose();
  }

  void _onScrollTick() {
    if (!_pageController.hasClients) return;
    final p = _pageController.page;
    if (p != null && (p - _currentPageOffset).abs() > 0.0005) {
      setState(() => _currentPageOffset = p);
    }
  }

  void _jumpToPage(int page) {
    if (!_pageController.hasClients) return;
    final targetIdx = (page - 1).clamp(0, 603);
    _pageController.jumpToPage(targetIdx);
    setState(() => _currentPageOffset = targetIdx.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final floorIdx = _currentPageOffset.floor().clamp(0, 603);
    final t = (_currentPageOffset - floorIdx).clamp(0.0, 1.0);
    final bool isTurningLandscape =
        widget.isLandscape &&
        floorIdx < 603 &&
        t > 0.002 &&
        t < 0.998;

    final pageView = Directionality(
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _pageController,
        physics: widget.locked
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        itemCount: 604,
        onPageChanged: (idx) {
          widget.onResetZoom();
          widget.controller.onPageChanged(idx);
        },
        itemBuilder: (context, index) => widget.pageBuilder(context, index + 1),
      ),
    );

    // Always keep the PageView at index 0 of a constant Stack structure so
    // Flutter never unmounts/recreates the PageView mid-drag when the 3D
    // page-turn overlay activates on the first pixel of a swipe.
    final int currentPageNum = floorIdx + 1;
    final int nextPageNum = (floorIdx + 2).clamp(1, 604);
    final double turnAngle = -t * (math.pi * 0.56);
    final double leafFade = t > 0.80 ? (1.0 - (t - 0.80) / 0.20) : 1.0;
    final double underShadowAlpha = (0.30 * (1.0 - t)).clamp(0.0, 0.30);
    final double leafShadeAlpha = (0.20 * math.sin(t * math.pi)).clamp(
      0.0,
      0.20,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: isTurningLandscape ? 0.0 : 1.0, child: pageView),
        if (isTurningLandscape) ...[
          // Underlying revealed next page with soft receding shadow
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.pageBuilder(context, nextPageNum),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        Colors.black.withValues(alpha: underShadowAlpha),
                        Colors.black.withValues(alpha: underShadowAlpha * 0.30),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.32, 0.75],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 3D turning leaf pivoting smoothly along the right spine edge
          IgnorePointer(
            child: Opacity(
              opacity: leafFade.clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.00065)
                  ..rotateY(turnAngle),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.pageBuilder(context, currentPageNum),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: leafShadeAlpha),
                            Colors.transparent,
                            Colors.white.withValues(
                              alpha: leafShadeAlpha * 0.25,
                            ),
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Authentic two-page open-book RTL pager for landscape tablets, Android Fold,
/// and iPhone Duo. Displays odd pages on the right and even pages on the left
/// separated by a hinge-aware central book spine gutter, with a realistic
/// 3D center-spine book page-turning animation as the user swipes.
class _SpreadMushafPager extends StatefulWidget {
  final MushafController controller;
  final MushafViewportLayout layout;
  final bool locked;
  final Widget Function(
    BuildContext context,
    int pageNumber,
    MushafSpreadSide side,
  )
  pageBuilder;

  const _SpreadMushafPager({
    required this.controller,
    required this.layout,
    required this.locked,
    required this.pageBuilder,
  });

  @override
  State<_SpreadMushafPager> createState() => _SpreadMushafPagerState();
}

class _SpreadMushafPagerState extends State<_SpreadMushafPager> {
  late final PageController _spreadController;
  double _spreadOffset = 0.0;

  @override
  void initState() {
    super.initState();
    final initialSpread = ((widget.controller.currentPage - 1) ~/ 2).clamp(
      0,
      301,
    );
    _spreadOffset = initialSpread.toDouble();
    _spreadController = PageController(initialPage: initialSpread)
      ..addListener(_onScrollTick);
    widget.controller.spreadJumpHandler = _jumpToPage;
  }

  @override
  void dispose() {
    if (widget.controller.spreadJumpHandler == _jumpToPage) {
      widget.controller.spreadJumpHandler = null;
    }
    _spreadController.removeListener(_onScrollTick);
    _spreadController.dispose();
    super.dispose();
  }

  void _onScrollTick() {
    if (!_spreadController.hasClients) return;
    final p = _spreadController.page;
    if (p != null && (p - _spreadOffset).abs() > 0.0005) {
      setState(() => _spreadOffset = p);
    }
  }

  void _jumpToPage(int page) {
    if (!_spreadController.hasClients) return;
    final targetSpread = ((page - 1) ~/ 2).clamp(0, 301);
    _spreadController.jumpToPage(targetSpread);
    setState(() => _spreadOffset = targetSpread.toDouble());
  }

  Widget _buildSpreadRow(int spreadIdx, MushafThemeData theme) {
    final layout = widget.layout;
    final int rightPage = spreadIdx * 2 + 1; // Odd page (right in RTL)
    final int leftPage = spreadIdx * 2 + 2; // Even page (left in RTL)
    return Row(
      textDirection: TextDirection.rtl,
      children: [
        SizedBox(
          width: layout.rightPaneWidth,
          height: layout.height,
          child: widget.pageBuilder(context, rightPage, MushafSpreadSide.right),
        ),
        MushafBookSpineGutter(width: layout.spineWidth, theme: theme),
        SizedBox(
          width: layout.leftPaneWidth,
          height: layout.height,
          child: widget.pageBuilder(context, leftPage, MushafSpreadSide.left),
        ),
      ],
    );
  }

  Widget _build3DBookTurnOverlay(
    MushafThemeData theme,
    int floorIdx,
    double t,
  ) {
    final layout = widget.layout;
    final int rightA = floorIdx * 2 + 1;
    final int leftA = floorIdx * 2 + 2;
    final int rightB = (floorIdx + 1) * 2 + 1;
    final int leftB = (floorIdx + 1) * 2 + 2;

    final bool firstHalf = t < 0.5;
    final double leafAngle = firstHalf
        ? (-t * math.pi)
        : ((1.0 - t) * math.pi);
    final double curlShade = (0.20 * math.sin(t * math.pi)).clamp(0.0, 0.20);

    // Soft receding shadow cast on the revealed page underneath the turning leaf
    final double leftUnderShadow = firstHalf
        ? (0.34 * (1.0 - t * 2.0)).clamp(0.0, 0.34)
        : 0.0;
    final double rightUnderShadow = firstHalf
        ? 0.0
        : (0.34 * ((t - 0.5) * 2.0)).clamp(0.0, 0.34);

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Static underlying open-book spread:
          //    Right side = rightA (covered in 2nd half), Left side = leftB (revealed in 1st half)
          Positioned(
            left: layout.leftPaneWidth + layout.spineWidth,
            top: 0,
            width: layout.rightPaneWidth,
            height: layout.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.pageBuilder(context, rightA, MushafSpreadSide.right),
                if (rightUnderShadow > 0.005)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: rightUnderShadow),
                          Colors.black.withValues(
                            alpha: rightUnderShadow * 0.28,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.38, 0.82],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            width: layout.leftPaneWidth,
            height: layout.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.pageBuilder(context, leftB, MushafSpreadSide.left),
                if (leftUnderShadow > 0.005)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerRight,
                        end: Alignment.centerLeft,
                        colors: [
                          Colors.black.withValues(alpha: leftUnderShadow),
                          Colors.black.withValues(
                            alpha: leftUnderShadow * 0.28,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.38, 0.82],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // 2. Central book spine gutter
          Positioned(
            left: layout.leftPaneWidth,
            top: 0,
            width: layout.spineWidth,
            height: layout.height,
            child: MushafBookSpineGutter(
              width: layout.spineWidth,
              theme: theme,
            ),
          ),
          // 3. 3D rotating physical paper leaf pivoting around the central spine
          if (firstHalf)
            Positioned(
              left: 0,
              top: 0,
              width: layout.leftPaneWidth,
              height: layout.height,
              child: Transform(
                alignment: Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.00085)
                  ..rotateY(leafAngle),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.pageBuilder(context, leftA, MushafSpreadSide.left),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: curlShade * 0.55),
                            Colors.transparent,
                            Colors.black.withValues(alpha: curlShade),
                          ],
                          stops: const [0.0, 0.65, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Positioned(
              left: layout.leftPaneWidth + layout.spineWidth,
              top: 0,
              width: layout.rightPaneWidth,
              height: layout.height,
              child: Transform(
                alignment: Alignment.centerLeft,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.00085)
                  ..rotateY(leafAngle),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.pageBuilder(context, rightB, MushafSpreadSide.right),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: curlShade),
                            Colors.transparent,
                            Colors.black.withValues(alpha: curlShade * 0.55),
                          ],
                          stops: const [0.0, 0.35, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final floorIdx = _spreadOffset.floor().clamp(0, 301);
    final t = (_spreadOffset - floorIdx).clamp(0.0, 1.0);
    final bool isTurning = floorIdx < 301 && t > 0.002 && t < 0.998;

    final pageView = Directionality(
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _spreadController,
        physics: widget.locked
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        itemCount: 302,
        onPageChanged: (spreadIdx) {
          final rightPageIdx = (spreadIdx * 2).clamp(0, 603);
          widget.controller.onPageChanged(rightPageIdx);
        },
        itemBuilder: (context, spreadIdx) => _buildSpreadRow(spreadIdx, theme),
      ),
    );

    // Always keep the PageView at index 0 of a constant Stack structure so
    // Flutter preserves the active swipe gesture seamlessly across the 3D turn.
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(opacity: isTurning ? 0.0 : 1.0, child: pageView),
        if (isTurning) _build3DBookTurnOverlay(theme, floorIdx, t),
      ],
    );
  }
}

/// Continuous, smooth vertical scrolling through all 604 Mushaf pages.
/// Every page keeps its full 15-line layout; pages flow one after another.
class _VerticalMushafScroller extends StatefulWidget {
  final MushafController controller;
  final bool locked;
  final Widget Function(BuildContext context, int pageNumber) pageBuilder;

  const _VerticalMushafScroller({
    required this.controller,
    required this.locked,
    required this.pageBuilder,
  });

  @override
  State<_VerticalMushafScroller> createState() =>
      _VerticalMushafScrollerState();
}

class _VerticalMushafScrollerState extends State<_VerticalMushafScroller> {
  ScrollController? _scroll;
  double _extent = 0;
  bool _syncing = false;
  bool _showSnapGlow = false;
  Timer? _snapGlowTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.verticalJumpHandler = _jumpToPage;
  }

  @override
  void dispose() {
    _snapGlowTimer?.cancel();
    if (widget.controller.verticalJumpHandler == _jumpToPage) {
      widget.controller.verticalJumpHandler = null;
    }
    _scroll?.removeListener(_onScroll);
    _scroll?.dispose();
    super.dispose();
  }

  void _onSnapTriggered() {
    widget.controller.triggerSnapHaptic();
    if (!mounted) return;
    _snapGlowTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _showSnapGlow = true);
      _snapGlowTimer = Timer(const Duration(milliseconds: 260), () {
        if (mounted) {
          setState(() => _showSnapGlow = false);
        }
      });
    });
  }

  void _jumpToPage(int page) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients || _extent <= 0) return;
    _syncing = true;
    scroll.jumpTo((page - 1) * _extent);
    _syncing = false;
  }

  void _onScroll() {
    if (_syncing || _extent <= 0) return;
    final scroll = _scroll!;
    final idx = ((scroll.offset + _extent * 0.5) / _extent).floor().clamp(
      0,
      603,
    );
    widget.controller.onPageChanged(idx);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final isLandscape =
            w > h ||
            MediaQuery.of(context).orientation == Orientation.landscape;
        final mode = widget.controller.fontScaleMode;
        final heightFactor = mode == MushafFontScaleMode.pinchToZoom
            ? 1.0
            : mode.heightMultiplier;
        final extent = w > h
            ? w * MushafPageWidget.landscapePageAspect * heightFactor
            : h * heightFactor;

        final page = widget.controller.currentPage;
        if (_scroll == null) {
          _scroll = ScrollController(initialScrollOffset: (page - 1) * extent)
            ..addListener(_onScroll);
        } else if ((extent - _extent).abs() > 0.5) {
          // Rotation or zoom change: keep the same page in view.
          _syncing = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_scroll!.hasClients) _scroll!.jumpTo((page - 1) * extent);
            _syncing = false;
          });
        }
        _extent = extent;

        final ScrollPhysics activePhysics = widget.locked
            ? const NeverScrollableScrollPhysics()
            : (widget.controller.verticalSnap && !isLandscape)
            ? _MushafEdgeSnapScrollPhysics(
                pageExtent: extent,
                onSnapTriggered: _onSnapTriggered,
                parent: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
              )
            : const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              );

        final theme = widget.controller.theme;
        return Stack(
          children: [
            ListView.builder(
              controller: _scroll,
              itemExtent: extent,
              itemCount: 604,
              physics: activePhysics,
              itemBuilder: (context, index) =>
                  widget.pageBuilder(context, index + 1),
            ),
            // Lightweight top-edge alignment glow pulse when a page snaps into place
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _showSnapGlow ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    height: 3.0,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: LinearGradient(
                        colors: [
                          theme.ornamentPrimary.withValues(alpha: 0.0),
                          theme.ornamentPrimary.withValues(alpha: 0.85),
                          theme.ornamentPrimary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Custom [ScrollPhysics] for "Vertical Scroll with snap to edge":
///
/// 1. Preserves 100% natural [BouncingScrollPhysics] friction when the user
///    scrolls or flings fast across pages.
/// 2. Allows the user to deliberately stop anywhere in the middle of a page
///    (lines 2–14) without any forced snap.
/// 3. When the scroll stops (either right when the finger lifts at low/zero
///    velocity, or right when a fast friction glide finishes decelerating)
///    with less than ~1 line remaining from the top page edge, smoothly glides
///    the page edge flush to the top of the screen with a lightweight ease-out
///    animation and triggers [onSnapTriggered] (subtle haptic + edge glow).
class _MushafEdgeSnapScrollPhysics extends ScrollPhysics {
  final double pageExtent;
  final VoidCallback? onSnapTriggered;

  const _MushafEdgeSnapScrollPhysics({
    required this.pageExtent,
    this.onSnapTriggered,
    super.parent,
  });

  @override
  _MushafEdgeSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _MushafEdgeSnapScrollPhysics(
      pageExtent: pageExtent,
      onSnapTriggered: onSnapTriggered,
      parent: buildParent(ancestor),
    );
  }

  /// Distance threshold from a page top boundary (`k * pageExtent`) within
  /// which the edge snap activates: equals the page header/footer frame
  /// margin (~42 px) plus ~1.45 Quran line slots (so as soon as Line 14 scrolls
  /// off and only 1 line + footer remains at the top edge, the snap kicks in).
  double get _snapZone {
    final double oneLineHeight = ((pageExtent - 70.0) / 15.0).clamp(
      28.0,
      110.0,
    );
    return 42.0 + (oneLineHeight * 1.45);
  }

  /// Finds the duration (in seconds) until [sim] comes to a stop.
  double _findStopTime(Simulation sim) {
    if (sim.isDone(0.0)) return 0.0;
    double low = 0.0;
    double high = 0.5;
    while (!sim.isDone(high) && high < 12.0) {
      low = high;
      high *= 2.0;
    }
    for (int i = 0; i < 20; i++) {
      final mid = (low + high) * 0.5;
      if (sim.isDone(mid)) {
        high = mid;
      } else {
        low = mid;
      }
    }
    return high;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (pageExtent <= 0 || position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }

    final Tolerance tolerance = toleranceFor(position);
    final double zone = _snapZone;

    final double currentNearestEdge =
        ((position.pixels / pageExtent).roundToDouble() * pageExtent).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    final double currentDist = (currentNearestEdge - position.pixels).abs();

    // Case 1: Finger lifted after stopping or slow dragging (velocity <= 420 px/s).
    // On a real touchscreen, lifting a stationary finger often reports 50-350 px/s.
    // If the page is already within the 1-line snap zone of the top edge, snap immediately.
    if (velocity.abs() <= 420.0) {
      if (currentDist > tolerance.distance && currentDist <= zone) {
        return _SmoothEdgeSnapSimulation(
          start: position.pixels,
          end: currentNearestEdge,
          durationSeconds: 0.26,
          onSnapStart: onSnapTriggered,
          tolerance: tolerance,
        );
      }
      if (velocity.abs() <= tolerance.velocity) {
        return null;
      }
    }

    // Case 2: Fast scroll / fling — run natural BouncingScrollPhysics friction first.
    final Simulation? frictionSim = super.createBallisticSimulation(
      position,
      velocity,
    );
    if (frictionSim == null) return null;

    final double stopTime = _findStopTime(frictionSim);
    final double stopPixels = frictionSim.x(stopTime);

    // If the fling overshoots Page 1 or Page 604, let BouncingScrollPhysics handle the bounce.
    if (stopPixels <= position.minScrollExtent ||
        stopPixels >= position.maxScrollExtent) {
      return frictionSim;
    }

    final double nearestTopEdge =
        ((stopPixels / pageExtent).roundToDouble() * pageExtent).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    final double dist = (nearestTopEdge - stopPixels).abs();

    // If the friction glide stops in the middle of a page, do not snap.
    if (dist <= tolerance.distance || dist > zone) {
      return frictionSim;
    }

    // The friction glide stops within ~1 line of a page top edge: let the full
    // friction deceleration play out until [stopTime], then smoothly ease to [nearestTopEdge].
    final Simulation snapSim = _SmoothEdgeSnapSimulation(
      start: stopPixels,
      end: nearestTopEdge,
      durationSeconds: 0.26,
      onSnapStart: onSnapTriggered,
      tolerance: tolerance,
    );
    return _FrictionThenEdgeSnapSimulation(
      frictionSim: frictionSim,
      frictionEndTime: stopTime,
      snapSim: snapSim,
    );
  }
}

/// Lightweight cubic ease-out simulation that smoothly glides from [start]
/// to [end] over [durationSeconds] and fires [onSnapStart] once when started.
class _SmoothEdgeSnapSimulation extends Simulation {
  final double start;
  final double end;
  final double durationSeconds;
  final VoidCallback? onSnapStart;
  bool _notified = false;

  _SmoothEdgeSnapSimulation({
    required this.start,
    required this.end,
    this.durationSeconds = 0.26,
    this.onSnapStart,
    super.tolerance,
  });

  void _ensureNotified() {
    if (!_notified) {
      _notified = true;
      onSnapStart?.call();
    }
  }

  @override
  double x(double time) {
    _ensureNotified();
    if (time <= 0.0) return start;
    if (time >= durationSeconds) return end;
    final double t = (time / durationSeconds).clamp(0.0, 1.0);
    final double eased = Curves.easeOutCubic.transform(t);
    return start + (end - start) * eased;
  }

  @override
  double dx(double time) {
    if (time <= 0.0 || time >= durationSeconds) return 0.0;
    final double t = (time / durationSeconds).clamp(0.0, 1.0);
    final double oneMinusT = 1.0 - t;
    // Derivative of easeOutCubic (1 - (1 - t)^3) is 3 * (1 - t)^2
    return (end - start) * (3.0 * oneMinusT * oneMinusT) / durationSeconds;
  }

  @override
  bool isDone(double time) {
    return time >= durationSeconds;
  }
}

/// Plays [frictionSim] until it naturally stops at [frictionEndTime], and then
/// seamlessly plays [snapSim] to align the nearby page edge.
class _FrictionThenEdgeSnapSimulation extends Simulation {
  final Simulation frictionSim;
  final double frictionEndTime;
  final Simulation snapSim;

  _FrictionThenEdgeSnapSimulation({
    required this.frictionSim,
    required this.frictionEndTime,
    required this.snapSim,
  });

  @override
  double x(double time) {
    if (time <= frictionEndTime) {
      return frictionSim.x(time);
    }
    return snapSim.x(time - frictionEndTime);
  }

  @override
  double dx(double time) {
    if (time <= frictionEndTime) {
      return frictionSim.dx(time);
    }
    return snapSim.dx(time - frictionEndTime);
  }

  @override
  bool isDone(double time) {
    if (time <= frictionEndTime) {
      return false;
    }
    return snapSim.isDone(time - frictionEndTime);
  }
}
