import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import '../models/mushaf_models.dart';
import '../services/font_loader_service.dart';
import '../services/mushaf_system_service.dart';
import '../services/quran_audio_service.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';
import '../widgets/surah_header_banner.dart';

/// Sharing format chosen by the user.
enum AyahShareFormat {
  decoratedImage,
  videoWithRecitation,
  textWithTashkeel,
  plainTextNoTashkeel,
}

/// Visual burn / dimming style applied over photo backgrounds to guarantee razor-sharp text.
enum ShareCardBurnMode { deepBurn, warmAmber, softFrosted }

/// Optional canvas aspect ratio for shared images & videos.
enum ShareCardAspectRatio { auto, square, story }

/// Text ink tone when rendering Quranic verses over a photo background.
enum SharePhotoTextTone { ivoryWhite, warmGold }

class _BuiltInWallpaper {
  final String assetPath;
  final String arLabel;
  final String enLabel;
  final String urLabel;

  const _BuiltInWallpaper({
    required this.assetPath,
    required this.arLabel,
    required this.enLabel,
    required this.urLabel,
  });

  String get label => tr(arLabel, enLabel, urLabel);
}

const List<_BuiltInWallpaper> _curatedWallpapers = <_BuiltInWallpaper>[
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_makkah_night.jpg',
    arLabel: 'مكة',
    enLabel: 'Makkah',
    urLabel: 'مکہ',
  ),
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_madinah_dusk.jpg',
    arLabel: 'المدينة',
    enLabel: 'Madinah',
    urLabel: 'مدینہ',
  ),
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_starry_desert.jpg',
    arLabel: 'ليلي',
    enLabel: 'Starry',
    urLabel: 'تاروں بھری رات',
  ),
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_golden_clouds.jpg',
    arLabel: 'غروب',
    enLabel: 'Sunset',
    urLabel: 'غروب',
  ),
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_misty_mountains.jpg',
    arLabel: 'فجر',
    enLabel: 'Dawn',
    urLabel: 'فجر',
  ),
  _BuiltInWallpaper(
    assetPath: 'assets/images/share_bg/bg_emerald_arabesque.jpg',
    arLabel: 'زمردي',
    enLabel: 'Emerald',
    urLabel: 'زمرد',
  ),
];

/// Opens the modal sheet allowing the user to select how many ayahs to share
/// starting from [initialAyah] and choose between:
/// 1. Decorated Image card (PNG)
/// 2. Decorated Video with Recitation (lightweight MP4 with reciter voice & ambient light effect)
/// 3. Plain Text with Tashkeel
/// 4. Plain Text without Tashkeel
Future<void> showShareAyahsSheet(
  BuildContext context, {
  required MushafController controller,
  required AyahRecord initialAyah,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        _ShareAyahsSheet(controller: controller, initialAyah: initialAyah),
  );
}

class _ShareAyahsSheet extends StatefulWidget {
  final MushafController controller;
  final AyahRecord initialAyah;

  const _ShareAyahsSheet({required this.controller, required this.initialAyah});

  @override
  State<_ShareAyahsSheet> createState() => _ShareAyahsSheetState();
}

class _ShareAyahsSheetState extends State<_ShareAyahsSheet>
    with SingleTickerProviderStateMixin {
  static const int _maxTextOrImageAyahs = 15;
  static const int _maxVideoRecitationAyahs = 7;
  static const String _prefHideAppReference = 'mushaf_share_hide_app_ref';
  static const String _prefMinimalCardLayout = 'mushaf_share_minimal_layout';
  static const String _prefAttachLinkCaption = 'mushaf_share_attach_link';

  final GlobalKey _cardBoundaryKey = GlobalKey();
  late final AnimationController _ambientLightController;

  late int _remainingInSurah;
  int _selectedCount = 1;
  AyahShareFormat _format = AyahShareFormat.decoratedImage;
  late MushafThemeType _cardThemeType;
  late QuranReciter _selectedReciter;

  String? _selectedWallpaperAsset;
  String? _customImagePath;
  ShareCardBurnMode _burnMode = ShareCardBurnMode.deepBurn;
  double _burnIntensity = 0.56;
  ShareCardAspectRatio _aspectRatio = ShareCardAspectRatio.auto;
  SharePhotoTextTone _photoTextTone = SharePhotoTextTone.ivoryWhite;
  bool _hideAppReference = false;
  bool _minimalCardLayout = false;
  bool _attachAppLink = true;
  bool _pickingImage = false;

  List<AyahRecord> _ayahs = const <AyahRecord>[];
  bool _loadingAyahs = true;
  bool _sharing = false;
  bool _cancelRequested = false;
  double _shareProgress = 0.0;
  String? _shareProgressStatus;

  bool get _hasPhotoBackground =>
      _customImagePath != null || _selectedWallpaperAsset != null;

  int get _effectiveMaxCount {
    final cap = _format == AyahShareFormat.videoWithRecitation
        ? _maxVideoRecitationAyahs
        : _maxTextOrImageAyahs;
    return math.min(_remainingInSurah, cap);
  }

  bool get _isVisualCardFormat =>
      _format == AyahShareFormat.decoratedImage ||
      _format == AyahShareFormat.videoWithRecitation;

  @override
  void initState() {
    super.initState();
    _cardThemeType = widget.controller.themeType;
    _selectedReciter = widget.controller.selectedReciter;
    _ambientLightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    final surahInfo = widget.controller.getSurahById(
      widget.initialAyah.surahId,
    );
    final totalInSurah = surahInfo?.ayahCount ?? widget.initialAyah.ayahNumber;
    _remainingInSurah = math.max(
      1,
      totalInSurah - widget.initialAyah.ayahNumber + 1,
    );
    _ayahs = <AyahRecord>[widget.initialAyah];
    _loadSelectedRange(1);
    _loadSharePreferences();
  }

  Future<void> _loadSharePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hideRef = prefs.getBool(_prefHideAppReference) ?? false;
      final minimal = prefs.getBool(_prefMinimalCardLayout) ?? false;
      final attachLink = prefs.getBool(_prefAttachLinkCaption) ?? true;
      if (mounted &&
          (hideRef != _hideAppReference ||
              minimal != _minimalCardLayout ||
              attachLink != _attachAppLink)) {
        setState(() {
          _hideAppReference = hideRef;
          _minimalCardLayout = minimal;
          _attachAppLink = attachLink;
        });
      }
    } catch (_) {}
  }

  Future<void> _setHideAppReference(bool value) async {
    setState(() => _hideAppReference = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHideAppReference, value);
    } catch (_) {}
  }

  Future<void> _setMinimalCardLayout(bool value) async {
    setState(() => _minimalCardLayout = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefMinimalCardLayout, value);
    } catch (_) {}
  }

  Future<void> _setAttachAppLink(bool value) async {
    setState(() => _attachAppLink = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAttachLinkCaption, value);
    } catch (_) {}
  }

  /// Estimates average perceptual luminance of [bytes] (0.0 dark .. 1.0 bright)
  /// and maps it to a natural starting burn intensity so bright photos dim more
  /// while dark atmospheric photos preserve their glow.
  Future<double> _estimateAutoBurnIntensity(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 32);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final rgba = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      img.dispose();
      codec.dispose();
      if (rgba == null) return 0.56;
      final data = rgba.buffer.asUint8List();
      double lumSum = 0.0;
      int pixels = 0;
      for (int i = 0; i + 3 < data.length; i += 4) {
        final r = data[i];
        final g = data[i + 1];
        final b = data[i + 2];
        lumSum += (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
        pixels++;
      }
      if (pixels == 0) return 0.56;
      final avgLum = (lumSum / pixels).clamp(0.0, 1.0);
      return (0.38 + avgLum * 0.40).clamp(0.38, 0.78);
    } catch (_) {
      return 0.56;
    }
  }

  Future<void> _selectBuiltInWallpaper(String assetPath) async {
    setState(() {
      _selectedWallpaperAsset = assetPath;
      _customImagePath = null;
    });
    try {
      final bd = await rootBundle.load(assetPath);
      final autoBurn = await _estimateAutoBurnIntensity(
        bd.buffer.asUint8List(),
      );
      if (mounted && _selectedWallpaperAsset == assetPath) {
        setState(() => _burnIntensity = autoBurn);
      }
    } catch (_) {}
  }

  Future<void> _pickPhotoFromGallery() async {
    if (_pickingImage || _sharing) return;
    setState(() => _pickingImage = true);
    try {
      final pickedPath = await MushafSystemService.instance
          .pickBackgroundImage();
      if (!mounted || pickedPath == null || pickedPath.isEmpty) return;
      final file = File(pickedPath);
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      final autoBurn = await _estimateAutoBurnIntensity(bytes);
      if (!mounted) return;
      setState(() {
        _customImagePath = pickedPath;
        _selectedWallpaperAsset = null;
        _burnIntensity = autoBurn;
      });
    } finally {
      if (mounted) {
        setState(() => _pickingImage = false);
      }
    }
  }

  @override
  void dispose() {
    if (_sharing) {
      _cancelRequested = true;
      MushafSystemService.instance.cancelRecitationVideo();
    }
    _ambientLightController.dispose();
    super.dispose();
  }

  Future<void> _handleCancelSharing() async {
    if (!_sharing) return;
    setState(() {
      _cancelRequested = true;
      _shareProgressStatus = tr(
        'جاري إلغاء تجهيز الفيديو...',
        'Canceling video preparation...',
        'ویڈیو کی تیاری منسوخ کی جا رہی ہے...',
      );
    });
    await MushafSystemService.instance.cancelRecitationVideo();
  }

  void _selectFormat(AyahShareFormat newFormat) {
    if (_format == newFormat) return;
    setState(() {
      _format = newFormat;
    });
    if (_selectedCount > _effectiveMaxCount) {
      _loadSelectedRange(_effectiveMaxCount);
    }
  }

  Future<void> _loadSelectedRange(int count) async {
    final clamped = count.clamp(1, _effectiveMaxCount);
    setState(() {
      _selectedCount = clamped;
      _loadingAyahs = true;
    });
    final fetched = await widget.controller.getAyahRangeInSurah(
      surahId: widget.initialAyah.surahId,
      startAyahNumber: widget.initialAyah.ayahNumber,
      count: clamped,
    );
    final list = fetched.isNotEmpty
        ? fetched
        : <AyahRecord>[widget.initialAyah];
    // Ensure QPC page fonts are loaded for all pages spanned by the selected ayahs
    final pages = list.map((a) => a.pageNumber).toSet();
    await Future.wait(
      pages.map((p) => QpcFontLoaderService.instance.ensurePageFontLoaded(p)),
    );
    if (!mounted) return;
    setState(() {
      _ayahs = list;
      _loadingAyahs = false;
    });
  }

  SurahInfo? get _surahInfo =>
      widget.controller.getSurahById(widget.initialAyah.surahId);

  String get _surahDisplayName {
    final info = _surahInfo;
    if (info != null) return L10n.surahName(info);
    return widget.initialAyah.surahNameArabic;
  }

  String get _ayahRangeLabel {
    final first = _ayahs.first.ayahNumber;
    final last = _ayahs.last.ayahNumber;
    if (first == last) {
      return tr(
        'الآية ${L10n.n(first)}',
        'Ayah ${L10n.n(first)}',
        'آیت ${L10n.n(first)}',
      );
    }
    return tr(
      'الآيات ${L10n.n(first)} - ${L10n.n(last)}',
      'Ayahs ${L10n.n(first)}–${L10n.n(last)}',
      'آیات ${L10n.n(first)} تا ${L10n.n(last)}',
    );
  }

  String get _juzAndPageLabel {
    final firstJuz = _ayahs.first.juzNumber;
    final lastJuz = _ayahs.last.juzNumber;
    final firstPage = _ayahs.first.pageNumber;
    final lastPage = _ayahs.last.pageNumber;

    final juzPart = firstJuz == lastJuz
        ? tr(
            'الجزء ${L10n.n(firstJuz)}',
            'Juz ${L10n.n(firstJuz)}',
            'پارہ ${L10n.n(firstJuz)}',
          )
        : tr(
            'الأجزاء ${L10n.n(firstJuz)}-${L10n.n(lastJuz)}',
            'Juz ${L10n.n(firstJuz)}–${L10n.n(lastJuz)}',
            'پارہ ${L10n.n(firstJuz)}-${L10n.n(lastJuz)}',
          );

    final pagePart = firstPage == lastPage
        ? tr(
            'صفحة ${L10n.n(firstPage)}',
            'Page ${L10n.n(firstPage)}',
            'صفحہ ${L10n.n(firstPage)}',
          )
        : tr(
            'ص ${L10n.n(firstPage)}-${L10n.n(lastPage)}',
            'pp. ${L10n.n(firstPage)}–${L10n.n(lastPage)}',
            'صفحہ ${L10n.n(firstPage)}-${L10n.n(lastPage)}',
          );

    return '$juzPart • $pagePart';
  }

  String get _metadataFooterLine {
    final surahTitle = tr(
      'سورة $_surahDisplayName',
      'Surah $_surahDisplayName',
      'سورۃ $_surahDisplayName',
    );
    return '[$surahTitle | $_ayahRangeLabel | $_juzAndPageLabel]';
  }

  String get _mediaShareCaption => MushafSystemService.landingPageUrl;

  String _buildFormattedShareText({required bool withTashkeel}) {
    final buf = StringBuffer();
    for (int i = 0; i < _ayahs.length; i++) {
      final a = _ayahs[i];
      final verseText = withTashkeel
          ? a.textUthmani.trim()
          : ArabicUtils.stripTashkeelForSharing(
              a.textUthmani,
              textClean: a.textClean,
            );
      if (i > 0) buf.write(' ');
      buf.write('$verseText ﴿${ArabicUtils.toArabicDigits(a.ayahNumber)}﴾');
    }
    return '﴿ ${buf.toString()} ﴾\n\n$_metadataFooterLine';
  }

  Future<Uint8List?> _captureCardPngBytes() async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final boundary =
        _cardBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final ui.Image img = await boundary.toImage(pixelRatio: 3.0);
    final ByteData? byteData = await img.toByteData(
      format: ui.ImageByteFormat.png,
    );
    return byteData?.buffer.asUint8List();
  }

  Future<void> _handleShareNow() async {
    if (_sharing || _loadingAyahs) return;
    setState(() {
      _sharing = true;
      _cancelRequested = false;
      _shareProgress = 0.05;
      _shareProgressStatus = null;
    });

    try {
      if (_format == AyahShareFormat.textWithTashkeel) {
        final text = _buildFormattedShareText(withTashkeel: true);
        await MushafSystemService.instance.shareText(text);
      } else if (_format == AyahShareFormat.plainTextNoTashkeel) {
        final text = _buildFormattedShareText(withTashkeel: false);
        await MushafSystemService.instance.shareText(text);
      } else if (_format == AyahShareFormat.decoratedImage) {
        final pngBytes = await _captureCardPngBytes();
        if (pngBytes == null) return;
        await MushafSystemService.instance.shareImageBytes(
          pngBytes,
          caption: _attachAppLink ? _mediaShareCaption : null,
        );
      } else if (_format == AyahShareFormat.videoWithRecitation) {
        // Step 1: Capture the decorated card (which includes the Reciter badge)
        setState(() {
          _shareProgress = 0.10;
          _shareProgressStatus = tr(
            'جاري تجهيز بطاقة الآيات المزخرفة...',
            'Preparing decorated ayah card...',
            'آیات کا کارڈ تیار کیا جا رہا ہے...',
          );
        });
        final pngBytes = await _captureCardPngBytes();
        if (pngBytes == null || _cancelRequested) return;

        // Step 2: Download/verify MP3 recitation files for the selected ayahs
        final totalAyahs = _ayahs.length;
        final audioPaths = await QuranAudioService.instance.ensureAyahRangeAudioFiles(
          ayahs: _ayahs,
          reciter: _selectedReciter,
          isCancelled: () => _cancelRequested || !mounted,
          onProgress: (completed, total) {
            if (!mounted || _cancelRequested) return;
            final frac = total > 0 ? (completed / total) : 1.0;
            setState(() {
              _shareProgress = 0.12 + (frac * 0.58);
              _shareProgressStatus = tr(
                'جاري تحميل التلاوة الصوتية (${L10n.n(completed)} / ${L10n.n(totalAyahs)})...',
                'Loading audio recitation ($completed / $totalAyahs)...',
                'تلاوت ڈاؤن لوڈ ہو رہی ہے (${L10n.n(completed)} / ${L10n.n(totalAyahs)})...',
              );
            });
          },
        );

        if (_cancelRequested) return;

        if (audioPaths == null || audioPaths.isEmpty) {
          if (!mounted) return;
          final theme = widget.controller.theme;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                backgroundColor: theme.hudSurface,
                content: Directionality(
                  textDirection: L10n.dir,
                  child: Text(
                    tr(
                      'تعذر تحميل تلاوة الآيات. يرجى التحقق من الاتصال بالإنترنت.',
                      'Unable to download ayah recitation. Please check your internet connection.',
                      'تلاوت ڈاؤن لوڈ نہیں ہو سکی۔ براہ کرم انٹرنیٹ کنکشن چیک کریں۔',
                    ),
                    style: TextStyle(color: theme.hudText),
                  ),
                ),
              ),
            );
          return;
        }

        // Step 3: Mux the card image + ambient light effect + audio into a lightweight MP4
        if (!mounted || _cancelRequested) return;
        setState(() {
          _shareProgress = 0.72;
          _shareProgressStatus = tr(
            'جاري دمج الصورة مع التلاوة وإنشاء فيديو MP4 خفيف...',
            'Creating lightweight MP4 video with recitation...',
            'تلاوت کے ساتھ ہلکی MP4 ویڈیو بنائی جا رہی ہے...',
          );
        });

        final ok = await MushafSystemService.instance
            .createAndShareRecitationVideo(
              pngBytes: pngBytes,
              audioFilePaths: audioPaths,
              caption: _attachAppLink ? _mediaShareCaption : null,
              onProgress: (progress) {
                if (!mounted || _cancelRequested) return;
                setState(() {
                  _shareProgress = progress.clamp(0.72, 1.0);
                });
              },
            );

        if (!ok && !_cancelRequested && mounted) {
          final theme = widget.controller.theme;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                backgroundColor: theme.hudSurface,
                content: Directionality(
                  textDirection: L10n.dir,
                  child: Text(
                    tr(
                      'تعذر إنشاء فيديو التلاوة.',
                      'Could not create recitation video.',
                      'تلاوت کی ویڈیو نہیں بن سکی۔',
                    ),
                    style: TextStyle(color: theme.hudText),
                  ),
                ),
              ),
            );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _sharing = false;
          _cancelRequested = false;
          _shareProgress = 0.0;
          _shareProgressStatus = null;
        });
      }
    }
  }

  Future<void> _handleCopyText() async {
    final withTashkeel = _format != AyahShareFormat.plainTextNoTashkeel;
    final text = _buildFormattedShareText(withTashkeel: withTashkeel);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final theme = widget.controller.theme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1600),
          behavior: SnackBarBehavior.floating,
          backgroundColor: theme.hudSurface,
          content: Directionality(
            textDirection: L10n.dir,
            child: Text(
              tr(
                'تم نسخ الآيات مع بيانات السورة والجزء إلى الحافظة',
                'Ayahs and Surah/Juz details copied to clipboard',
                'آیات اور سورۃ/پارہ کی تفصیلات کاپی ہو گئیں',
              ),
              style: TextStyle(color: theme.hudText),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final cardTheme = MushafThemeData.fromType(_cardThemeType);
    final maxCount = _effectiveMaxCount;
    final presetCounts = <int>{
      1,
      2,
      3,
      5,
      7,
      10,
      maxCount,
    }.where((c) => c >= 1 && c <= maxCount).toList()..sort();

    return Directionality(
      textDirection: L10n.dir,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.91,
        ),
        decoration: BoxDecoration(
          color: theme.pageBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: theme.pageOuterBorder, width: 1.5),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.secondaryTextColor.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.ios_share_rounded,
                            color: theme.ornamentPrimary,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'مشاركة آية أو آيات من المصحف',
                                    'Share Ayah / Ayat',
                                    'قرآن کی آیت یا آیات شیئر کریں',
                                  ),
                                  style: TextStyle(
                                    color: theme.glyphColor,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${tr('سورة $_surahDisplayName', 'Surah $_surahDisplayName', 'سورۃ $_surahDisplayName')} • $_ayahRangeLabel • $_juzAndPageLabel',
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
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: theme.glyphColor),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: theme.pageInnerBorder.withValues(alpha: 0.5),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Number of Ayahs selector
                      Container(
                        padding: const EdgeInsets.all(12),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr(
                                          'عدد الآيات للمشاركة (بداية من الآية ${L10n.n(widget.initialAyah.ayahNumber)})',
                                          'Number of Ayahs (from Ayah ${L10n.n(widget.initialAyah.ayahNumber)})',
                                          'آیات کی تعداد (آیت ${L10n.n(widget.initialAyah.ayahNumber)} سے)',
                                        ),
                                        style: TextStyle(
                                          color: theme.glyphColor,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$_ayahRangeLabel • $_juzAndPageLabel',
                                        style: TextStyle(
                                          color: theme.ornamentPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    _StepperIconButton(
                                      icon: Icons.remove_rounded,
                                      enabled: _selectedCount > 1 && !_sharing,
                                      theme: theme,
                                      onTap: () => _loadSelectedRange(
                                        _selectedCount - 1,
                                      ),
                                    ),
                                    Container(
                                      constraints: const BoxConstraints(
                                        minWidth: 42,
                                      ),
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text(
                                        L10n.n(_selectedCount),
                                        style: TextStyle(
                                          color: theme.glyphColor,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    _StepperIconButton(
                                      icon: Icons.add_rounded,
                                      enabled:
                                          _selectedCount < maxCount &&
                                          !_sharing,
                                      theme: theme,
                                      onTap: () => _loadSelectedRange(
                                        _selectedCount + 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (presetCounts.length > 1) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: presetCounts.map((count) {
                                  final isSel = _selectedCount == count;
                                  final label = count == 1
                                      ? tr('آية واحدة', '1 Ayah', '١ آیت')
                                      : count == 2
                                      ? tr('آيتان', '2 Ayahs', '٢ آیات')
                                      : tr(
                                          '${L10n.n(count)} آيات',
                                          '$count Ayahs',
                                          '${L10n.n(count)} آیات',
                                        );
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: _sharing
                                        ? null
                                        : () => _loadSelectedRange(count),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? theme.ornamentPrimary
                                            : theme.pageBackground,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSel
                                              ? theme.ornamentPrimary
                                              : theme.pageInnerBorder,
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          color: isSel
                                              ? Colors.white
                                              : theme.glyphColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                            if (_format ==
                                AyahShareFormat.videoWithRecitation) ...[
                              const SizedBox(height: 6),
                              Text(
                                tr(
                                  '• الحد الأقصى للفيديو بالتلاوة ${L10n.n(_maxVideoRecitationAyahs)} آيات للحفاظ على خفة وسرعة ملف الفيديو (MP4).',
                                  '• Video recitation is capped at $_maxVideoRecitationAyahs ayahs to keep the MP4 lightweight and fast.',
                                  '• ویڈیو تلاوت کے لیے زیادہ سے زیادہ ${L10n.n(_maxVideoRecitationAyahs)} آیات منتخب کی جا سکتی ہیں تاکہ ویڈیو ہلکی رہے۔',
                                ),
                                style: TextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 2. 4-Way Share Format Selector (2x2 Grid)
                      Text(
                        tr(
                          'صيغة المشاركة',
                          'Share Format',
                          'شیئر کرنے کا انداز',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _FormatOptionButton(
                            icon: Icons.image_rounded,
                            label: tr(
                              'صورة مزخرفة',
                              'Decorated Image',
                              'خوبصورت تصویر',
                            ),
                            isSelected:
                                _format == AyahShareFormat.decoratedImage,
                            theme: theme,
                            onTap: _sharing
                                ? () {}
                                : () => _selectFormat(
                                    AyahShareFormat.decoratedImage,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          _FormatOptionButton(
                            icon: Icons.videocam_rounded,
                            label: tr(
                              'فيديو بالتلاوة',
                              'Video Recitation',
                              'تلاوت والی ویڈیو',
                            ),
                            isSelected:
                                _format == AyahShareFormat.videoWithRecitation,
                            theme: theme,
                            onTap: _sharing
                                ? () {}
                                : () => _selectFormat(
                                    AyahShareFormat.videoWithRecitation,
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _FormatOptionButton(
                            icon: Icons.text_fields_rounded,
                            label: tr(
                              'نص بالتشكيل',
                              'Text (Tashkeel)',
                              'اعراب کے ساتھ متن',
                            ),
                            isSelected:
                                _format == AyahShareFormat.textWithTashkeel,
                            theme: theme,
                            onTap: _sharing
                                ? () {}
                                : () => _selectFormat(
                                    AyahShareFormat.textWithTashkeel,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          _FormatOptionButton(
                            icon: Icons.notes_rounded,
                            label: tr(
                              'نص بدون تشكيل',
                              'Plain Text',
                              'سادہ متن',
                            ),
                            isSelected:
                                _format == AyahShareFormat.plainTextNoTashkeel,
                            theme: theme,
                            onTap: _sharing
                                ? () {}
                                : () => _selectFormat(
                                    AyahShareFormat.plainTextNoTashkeel,
                                  ),
                          ),
                        ],
                      ),

                      // Reciter selector when Video with Recitation is selected
                      if (_format == AyahShareFormat.videoWithRecitation) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.ornamentFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.pageInnerBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.mic_rounded,
                                    size: 17,
                                    color: theme.ornamentPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tr(
                                      'القارئ في الفيديو:',
                                      'Video Reciter:',
                                      'ویڈیو کے قاری:',
                                    ),
                                    style: TextStyle(
                                      color: theme.glyphColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: QuranReciter.values.map((reciter) {
                                    final isSel = _selectedReciter == reciter;
                                    return Padding(
                                      padding: const EdgeInsets.only(left: 6),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: _sharing
                                            ? null
                                            : () {
                                                setState(
                                                  () => _selectedReciter =
                                                      reciter,
                                                );
                                                widget.controller
                                                    .setSelectedReciter(
                                                      reciter,
                                                    );
                                              },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSel
                                                ? const Color(0xFF2B8A62)
                                                : theme.pageBackground,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: isSel
                                                  ? const Color(0xFF2B8A62)
                                                  : theme.pageInnerBorder,
                                            ),
                                          ),
                                          child: Text(
                                            reciter.shortDisplayName,
                                            style: TextStyle(
                                              color: isSel
                                                  ? Colors.white
                                                  : theme.glyphColor,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (_isVisualCardFormat) ...[
                        const SizedBox(height: 10),
                        // Background Style: Classic Mushaf Themes + Photo Gallery + Curated Wallpapers
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: theme.ornamentFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: theme.pageInnerBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.wallpaper_rounded,
                                    size: 17,
                                    color: theme.ornamentPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tr(
                                      'خلفية البطاقة (ألوان المصحف أو صورة)',
                                      'Card Background (Mushaf or Photo)',
                                      'کارڈ کا پس منظر (مصحف یا تصویر)',
                                    ),
                                    style: TextStyle(
                                      color: theme.glyphColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Row A: Classic 3 Mushaf Themes
                              Row(
                                children: MushafThemeData.all.map((t) {
                                  final isSel =
                                      !_hasPhotoBackground &&
                                      t.type == _cardThemeType;
                                  final label = switch (t.type) {
                                    MushafThemeType.warmPaper => tr(
                                      'ورق المصحف',
                                      'Warm Paper',
                                      'مصحف پیپر',
                                    ),
                                    MushafThemeType.crispWhite => tr(
                                      'أبيض ناصع',
                                      'Crisp White',
                                      'سفید',
                                    ),
                                    MushafThemeType.amoledDark => tr(
                                      'داكن فخم',
                                      'Royal Dark',
                                      'ڈارک',
                                    ),
                                  };
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: _sharing
                                            ? null
                                            : () => setState(() {
                                                _cardThemeType = t.type;
                                                _selectedWallpaperAsset = null;
                                                _customImagePath = null;
                                              }),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: t.pageBackground,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: isSel
                                                  ? theme.ornamentPrimary
                                                  : theme.pageInnerBorder,
                                              width: isSel ? 2.0 : 1.0,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (isSel) ...[
                                                Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 13,
                                                  color: t.ornamentPrimary,
                                                ),
                                                const SizedBox(width: 3),
                                              ],
                                              Flexible(
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: t.glyphColor,
                                                    fontSize: 11,
                                                    fontWeight: isSel
                                                        ? FontWeight.w800
                                                        : FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 9),
                              // Row B: Pick Photo from Device + 6 Curated Offline Wallpapers
                              SizedBox(
                                height: 74,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    // Pick from device gallery button
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 8,
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: _sharing
                                            ? null
                                            : _pickPhotoFromGallery,
                                        child: Container(
                                          width: 68,
                                          decoration: BoxDecoration(
                                            color: _customImagePath != null
                                                ? Colors.black
                                                : theme.pageBackground,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: _customImagePath != null
                                                  ? theme.ornamentPrimary
                                                  : theme.ornamentPrimary
                                                        .withValues(
                                                          alpha: 0.65,
                                                        ),
                                              width: _customImagePath != null
                                                  ? 2.2
                                                  : 1.3,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              if (_customImagePath != null)
                                                Image.file(
                                                  File(_customImagePath!),
                                                  fit: BoxFit.cover,
                                                ),
                                              Container(
                                                color: _customImagePath != null
                                                    ? Colors.black.withValues(
                                                        alpha: 0.45,
                                                      )
                                                    : Colors.transparent,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                    ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    if (_pickingImage)
                                                      SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color: theme
                                                                  .ornamentPrimary,
                                                            ),
                                                      )
                                                    else
                                                      Icon(
                                                        Icons
                                                            .add_photo_alternate_rounded,
                                                        size: 22,
                                                        color:
                                                            _customImagePath !=
                                                                null
                                                            ? Colors.white
                                                            : theme
                                                                  .ornamentPrimary,
                                                      ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      _customImagePath != null
                                                          ? tr(
                                                              'تغيير',
                                                              'Change',
                                                              'بدلیں',
                                                            )
                                                          : tr(
                                                              'من جهازي',
                                                              'My Photo',
                                                              'میری تصویر',
                                                            ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        color:
                                                            _customImagePath !=
                                                                null
                                                            ? Colors.white
                                                            : theme.glyphColor,
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (_customImagePath != null)
                                                Positioned(
                                                  top: 4,
                                                  right: 4,
                                                  child: Container(
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: Color(
                                                            0xFF2B8A62,
                                                          ),
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    padding:
                                                        const EdgeInsets.all(2),
                                                    child: const Icon(
                                                      Icons.check_rounded,
                                                      size: 10,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 6 Curated Offline Wallpapers
                                    for (final wp in _curatedWallpapers)
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              end: 8,
                                            ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          onTap: _sharing
                                              ? null
                                              : () => _selectBuiltInWallpaper(
                                                  wp.assetPath,
                                                ),
                                          child: Container(
                                            width: 64,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color:
                                                    _selectedWallpaperAsset ==
                                                        wp.assetPath
                                                    ? theme.ornamentPrimary
                                                    : theme.pageInnerBorder,
                                                width:
                                                    _selectedWallpaperAsset ==
                                                        wp.assetPath
                                                    ? 2.2
                                                    : 1.0,
                                              ),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Image.asset(
                                                  wp.assetPath,
                                                  fit: BoxFit.cover,
                                                ),
                                                Align(
                                                  alignment:
                                                      Alignment.bottomCenter,
                                                  child: Container(
                                                    width: double.infinity,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 3,
                                                          vertical: 3,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                        colors: [
                                                          Colors.transparent,
                                                          Colors.black
                                                              .withValues(
                                                                alpha: 0.78,
                                                              ),
                                                        ],
                                                      ),
                                                    ),
                                                    child: Text(
                                                      wp.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (_selectedWallpaperAsset ==
                                                    wp.assetPath)
                                                  Positioned(
                                                    top: 4,
                                                    right: 4,
                                                    child: Container(
                                                      decoration:
                                                          const BoxDecoration(
                                                            color: Color(
                                                              0xFF2B8A62,
                                                            ),
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.all(
                                                            2,
                                                          ),
                                                      child: const Icon(
                                                        Icons.check_rounded,
                                                        size: 10,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              // Burn Mode & Text Clarity Controls (when photo background active)
                              if (_hasPhotoBackground) ...[
                                const SizedBox(height: 10),
                                Divider(
                                  height: 1,
                                  color: theme.pageInnerBorder.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // 3 Burn Presets
                                Row(
                                  children: [
                                    for (final entry in [
                                      (
                                        mode: ShareCardBurnMode.deepBurn,
                                        icon: Icons.contrast_rounded,
                                        label: tr(
                                          'حرق داكن',
                                          'Deep Burn',
                                          'گہرا برن',
                                        ),
                                      ),
                                      (
                                        mode: ShareCardBurnMode.warmAmber,
                                        icon: Icons.wb_twilight_rounded,
                                        label: tr(
                                          'دفء تراثي',
                                          'Warm Burn',
                                          'سنہری برن',
                                        ),
                                      ),
                                      (
                                        mode: ShareCardBurnMode.softFrosted,
                                        icon: Icons.blur_on_rounded,
                                        label: tr(
                                          'ضبابي ناعم',
                                          'Frosted',
                                          'ہلکا دھندلا',
                                        ),
                                      ),
                                    ])
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            onTap: _sharing
                                                ? null
                                                : () => setState(
                                                    () =>
                                                        _burnMode = entry.mode,
                                                  ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 6,
                                                    horizontal: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: _burnMode == entry.mode
                                                    ? theme.ornamentPrimary
                                                    : theme.pageBackground,
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                                border: Border.all(
                                                  color: _burnMode == entry.mode
                                                      ? theme.ornamentPrimary
                                                      : theme.pageInnerBorder,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    entry.icon,
                                                    size: 13,
                                                    color:
                                                        _burnMode == entry.mode
                                                        ? Colors.white
                                                        : theme.ornamentPrimary,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: Text(
                                                      entry.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color:
                                                            _burnMode ==
                                                                entry.mode
                                                            ? Colors.white
                                                            : theme.glyphColor,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Burn Intensity Slider
                                Row(
                                  children: [
                                    Icon(
                                      Icons.brightness_medium_rounded,
                                      size: 16,
                                      color: theme.ornamentPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tr(
                                        'إعتام الخلفية',
                                        'Burn / Dim',
                                        'پس منظر کی گہرائی',
                                      ),
                                      style: TextStyle(
                                        color: theme.glyphColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3.5,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                enabledThumbRadius: 7,
                                              ),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                overlayRadius: 14,
                                              ),
                                        ),
                                        child: Slider(
                                          value: _burnIntensity,
                                          min: 0.25,
                                          max: 0.85,
                                          activeColor: theme.ornamentPrimary,
                                          inactiveColor: theme.pageInnerBorder,
                                          onChanged: _sharing
                                              ? null
                                              : (v) => setState(
                                                  () => _burnIntensity = v,
                                                ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        '${L10n.n((_burnIntensity * 100).round())}%',
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          color: theme.ornamentPrimary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // Text Color Tone Toggle (Ivory White vs Warm Gold)
                                Row(
                                  children: [
                                    Icon(
                                      Icons.format_color_text_rounded,
                                      size: 16,
                                      color: theme.ornamentPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tr(
                                        'لون الآيات:',
                                        'Text Tone:',
                                        'متن کا رنگ:',
                                      ),
                                      style: TextStyle(
                                        color: theme.glyphColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    for (final tone in [
                                      (
                                        val: SharePhotoTextTone.ivoryWhite,
                                        dot: const Color(0xFFFFFDF7),
                                        label: tr(
                                          'أبيض عاجي',
                                          'Ivory White',
                                          'سفید',
                                        ),
                                      ),
                                      (
                                        val: SharePhotoTextTone.warmGold,
                                        dot: const Color(0xFFFCE5B4),
                                        label: tr(
                                          'ذهبي دافئ',
                                          'Warm Gold',
                                          'سنہری',
                                        ),
                                      ),
                                    ])
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              end: 6,
                                            ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          onTap: _sharing
                                              ? null
                                              : () => setState(
                                                  () =>
                                                      _photoTextTone = tone.val,
                                                ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _photoTextTone == tone.val
                                                  ? theme.ornamentPrimary
                                                        .withValues(alpha: 0.18)
                                                  : theme.pageBackground,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color:
                                                    _photoTextTone == tone.val
                                                    ? theme.ornamentPrimary
                                                    : theme.pageInnerBorder,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 10,
                                                  height: 10,
                                                  decoration: BoxDecoration(
                                                    color: tone.dot,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Colors.black38,
                                                      width: 0.8,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  tone.label,
                                                  style: TextStyle(
                                                    color: theme.glyphColor,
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

                              const SizedBox(height: 8),
                              Divider(
                                height: 1,
                                color: theme.pageInnerBorder.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Aspect Ratio Selector (Auto / 1:1 Square / 9:16 Story)
                              Row(
                                children: [
                                  Icon(
                                    Icons.aspect_ratio_rounded,
                                    size: 16,
                                    color: theme.ornamentPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tr('الأبعاد:', 'Size:', 'سائز:'),
                                    style: TextStyle(
                                      color: theme.glyphColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  for (final ar in [
                                    (
                                      val: ShareCardAspectRatio.auto,
                                      label: tr('تلقائي', 'Auto', 'خودکار'),
                                    ),
                                    (
                                      val: ShareCardAspectRatio.square,
                                      label: tr('مربع ١:١', '1:1', '١:١'),
                                    ),
                                    (
                                      val: ShareCardAspectRatio.story,
                                      label: tr('قصة ٩:١٦', 'Story 9:16', '٩:١٦'),
                                    ),
                                  ])
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2.5,
                                        ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: _sharing
                                              ? null
                                              : () => setState(
                                                  () => _aspectRatio = ar.val,
                                                ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 5,
                                              horizontal: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _aspectRatio == ar.val
                                                  ? theme.ornamentPrimary
                                                  : theme.pageBackground,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: _aspectRatio == ar.val
                                                    ? theme.ornamentPrimary
                                                    : theme.pageInnerBorder,
                                              ),
                                            ),
                                            child: Text(
                                              ar.label,
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _aspectRatio == ar.val
                                                    ? Colors.white
                                                    : theme.glyphColor,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              // Clean Shareable Card Toggle (Remove App Reference)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _sharing
                                    ? null
                                    : () => _setHideAppReference(
                                        !_hideAppReference,
                                      ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 16,
                                        color: theme.ornamentPrimary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          tr(
                                            'إخفاء اسم التطبيق (تصميم نقي للمشاركة)',
                                            'Hide app reference (clean shareable card)',
                                            'ایپ کا حوالہ چھپائیں (صاف کارڈ)',
                                          ),
                                          style: TextStyle(
                                            color: theme.glyphColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Transform.scale(
                                        scale: 0.82,
                                        child: Switch.adaptive(
                                          activeThumbColor:
                                              theme.ornamentPrimary,
                                          value: _hideAppReference,
                                          onChanged: _sharing
                                              ? null
                                              : _setHideAppReference,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Minimal Card Layout Toggle (Remove Surah Header, Juz, Page — keep Ayahs + Surah name at bottom)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _sharing
                                    ? null
                                    : () => _setMinimalCardLayout(
                                        !_minimalCardLayout,
                                      ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.crop_free_rounded,
                                        size: 16,
                                        color: theme.ornamentPrimary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          tr(
                                            'إخفاء الترويسة (الآيات واسم السورة فقط)',
                                            'Minimal layout (ayahs & surah name only)',
                                            'سادہ ڈیزائن (صرف آیات اور سورۃ کا نام)',
                                          ),
                                          style: TextStyle(
                                            color: theme.glyphColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Transform.scale(
                                        scale: 0.82,
                                        child: Switch.adaptive(
                                          activeThumbColor:
                                              theme.ornamentPrimary,
                                          value: _minimalCardLayout,
                                          onChanged: _sharing
                                              ? null
                                              : _setMinimalCardLayout,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Attach Text & App Landing Page Link Toggle (for Image & Video shares)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _sharing
                                    ? null
                                    : () =>
                                        _setAttachAppLink(!_attachAppLink),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.link_rounded,
                                        size: 16,
                                        color: theme.ornamentPrimary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tr(
                                                'إرفاق رابط التطبيق مع الملف',
                                                'Attach app link with shared file',
                                                'فائل کے ساتھ ایپ کا لنک شامل کریں',
                                              ),
                                              style: TextStyle(
                                                color: theme.glyphColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (_attachAppLink)
                                              Text(
                                                MushafSystemService
                                                    .landingPageUrl,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: theme.ornamentPrimary,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Transform.scale(
                                        scale: 0.82,
                                        child: Switch.adaptive(
                                          activeThumbColor:
                                              theme.ornamentPrimary,
                                          value: _attachAppLink,
                                          onChanged: _sharing
                                              ? null
                                              : _setAttachAppLink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      // 3. Live Preview (Decorated Card or Plain Text Box)
                      if (_loadingAyahs)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_isVisualCardFormat)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(
                            children: [
                              RepaintBoundary(
                                key: _cardBoundaryKey,
                                child: _DecoratedAyahShareCard(
                                  ayahs: _ayahs,
                                  surahInfo: _surahInfo,
                                  surahDisplayName: _surahDisplayName,
                                  ayahRangeLabel: _ayahRangeLabel,
                                  juzAndPageLabel: _juzAndPageLabel,
                                  theme: cardTheme,
                                  isIndoPak: widget.controller.isIndoPakScript,
                                  reciter:
                                      _format ==
                                          AyahShareFormat.videoWithRecitation
                                      ? _selectedReciter
                                      : null,
                                  wallpaperAssetPath: _selectedWallpaperAsset,
                                  customImagePath: _customImagePath,
                                  burnMode: _burnMode,
                                  burnIntensity: _burnIntensity,
                                  aspectRatio: _aspectRatio,
                                  photoTextTone: _photoTextTone,
                                  hideAppReference: _hideAppReference,
                                  minimalLayout: _minimalCardLayout,
                                ),
                              ),
                              // Live preview of the gentle ambient golden light effect in Video mode
                              if (_format ==
                                  AyahShareFormat.videoWithRecitation)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: AnimatedBuilder(
                                      animation: _ambientLightController,
                                      builder: (context, _) {
                                        final v = _ambientLightController.value;
                                        return Container(
                                          decoration: BoxDecoration(
                                            gradient: RadialGradient(
                                              center: Alignment(
                                                0.45 * math.cos(v * math.pi),
                                                0.35 * math.sin(v * math.pi),
                                              ),
                                              radius: 0.85,
                                              colors: [
                                                const Color(
                                                  0xFFF5CC5C,
                                                ).withValues(
                                                  alpha: 0.06 + 0.06 * v,
                                                ),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.ornamentFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: theme.ornamentPrimary.withValues(
                                alpha: 0.6,
                              ),
                              width: 1.3,
                            ),
                          ),
                          child: SelectableText(
                            _buildFormattedShareText(
                              withTashkeel:
                                  _format == AyahShareFormat.textWithTashkeel,
                            ),
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 18,
                              height: 1.75,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                      // Progress indicator card during audio download & MP4 encoding
                      if (_sharing && _shareProgressStatus != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF2B8A62,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF2B8A62),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Color(0xFF2B8A62),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _shareProgressStatus!,
                                      style: TextStyle(
                                        color: theme.glyphColor,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${L10n.n((_shareProgress * 100).round())}%',
                                    style: const TextStyle(
                                      color: Color(0xFF2B8A62),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: _shareProgress.clamp(0.05, 1.0),
                                  minHeight: 6,
                                  backgroundColor: theme.pageBackground,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF2B8A62),
                                      ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.bookmarkRibbon,
                                    side: BorderSide(
                                      color: theme.bookmarkRibbon,
                                      width: 1.2,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: _cancelRequested
                                      ? null
                                      : _handleCancelSharing,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    tr('إلغاء', 'Cancel', 'منسوخ کریں'),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // 4. Primary Share & Copy Action Buttons
                      Row(
                        children: [
                          if (!_isVisualCardFormat) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: theme.glyphColor,
                                  side: BorderSide(
                                    color: theme.ornamentPrimary,
                                    width: 1.4,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: _sharing ? null : _handleCopyText,
                                icon: const Icon(Icons.copy_rounded, size: 19),
                                label: Text(
                                  tr('نسخ النص', 'Copy Text', 'متن کاپی کریں'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2B8A62),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _sharing ? null : _handleShareNow,
                              icon: _sharing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      _format ==
                                              AyahShareFormat
                                                  .videoWithRecitation
                                          ? Icons.movie_creation_rounded
                                          : Icons.ios_share_rounded,
                                      size: 20,
                                    ),
                              label: Text(
                                switch (_format) {
                                  AyahShareFormat.decoratedImage => tr(
                                    'مشاركة الصورة المزخرفة',
                                    'Share Decorated Image',
                                    'خوبصورت تصویر شیئر کریں',
                                  ),
                                  AyahShareFormat.videoWithRecitation => tr(
                                    'إنشاء ومشاركة الفيديو بالتلاوة',
                                    'Create & Share Recitation Video',
                                    'تلاوت والی ویڈیو بنائیں اور شیئر کریں',
                                  ),
                                  _ => tr(
                                    'مشاركة النص عبر التطبيقات',
                                    'Share Text via Apps',
                                    'متن شیئر کریں',
                                  ),
                                },
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final MushafThemeData theme;
  final VoidCallback onTap;

  const _StepperIconButton({
    required this.icon,
    required this.enabled,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: enabled ? onTap : null,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: enabled ? theme.ornamentPrimary : theme.pageBackground,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: enabled ? theme.ornamentPrimary : theme.pageInnerBorder,
          ),
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled
              ? Colors.white
              : theme.secondaryTextColor.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _FormatOptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final MushafThemeData theme;
  final VoidCallback onTap;

  const _FormatOptionButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.ornamentPrimary.withValues(alpha: 0.16)
                : theme.ornamentFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? theme.ornamentPrimary : theme.pageInnerBorder,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 19,
                color: isSelected
                    ? theme.ornamentPrimary
                    : theme.secondaryTextColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? theme.glyphColor
                        : theme.secondaryTextColor,
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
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

/// Illuminated Mushaf-style card rendered to a high-resolution PNG image
/// (or used as the visual frame of the recitation MP4 video).
/// Displays:
/// - Ornamental double-ruled Islamic frame with corner medallions
/// - Calligraphic Surah Header Banner
/// - Surah Name, Ayah number(s), and Juz & Page details
/// - Optional Basmala
/// - Authentic Quranic verses with ornamental verse markers
/// - Optional Reciter Badge (when sharing a video with recitation)
/// - Bottom metadata cartouche
class _DecoratedAyahShareCard extends StatelessWidget {
  final List<AyahRecord> ayahs;
  final SurahInfo? surahInfo;
  final String surahDisplayName;
  final String ayahRangeLabel;
  final String juzAndPageLabel;
  final MushafThemeData theme;
  final bool isIndoPak;
  final QuranReciter? reciter;
  final String? wallpaperAssetPath;
  final String? customImagePath;
  final ShareCardBurnMode burnMode;
  final double burnIntensity;
  final ShareCardAspectRatio aspectRatio;
  final SharePhotoTextTone photoTextTone;
  final bool hideAppReference;
  final bool minimalLayout;

  const _DecoratedAyahShareCard({
    required this.ayahs,
    required this.surahInfo,
    required this.surahDisplayName,
    required this.ayahRangeLabel,
    required this.juzAndPageLabel,
    required this.theme,
    required this.isIndoPak,
    this.reciter,
    this.wallpaperAssetPath,
    this.customImagePath,
    this.burnMode = ShareCardBurnMode.deepBurn,
    this.burnIntensity = 0.56,
    this.aspectRatio = ShareCardAspectRatio.auto,
    this.photoTextTone = SharePhotoTextTone.ivoryWhite,
    this.hideAppReference = false,
    this.minimalLayout = false,
  });

  bool get _hasPhotoBg => customImagePath != null || wallpaperAssetPath != null;

  MushafThemeData _effectiveTheme() {
    if (!_hasPhotoBg) return theme;
    final Color inkColor = photoTextTone == SharePhotoTextTone.warmGold
        ? const Color(0xFFFCE5B4)
        : const Color(0xFFFFFDF7);
    return MushafThemeData(
      type: MushafThemeType.amoledDark,
      name: 'Photo Burn',
      arabicLabel: 'خلفية صورة',
      icon: Icons.wallpaper_rounded,
      brightness: Brightness.dark,
      scaffoldBackground: Colors.transparent,
      pageBackground: Colors.transparent,
      pageOuterBorder: const Color(0xFFE0BC72).withValues(alpha: 0.72),
      pageInnerBorder: const Color(0xFFE0BC72).withValues(alpha: 0.36),
      glyphColor: inkColor,
      secondaryTextColor: const Color(0xFFEAE1CE).withValues(alpha: 0.88),
      ornamentPrimary: const Color(0xFFE6C378),
      ornamentSecondary: const Color(0xFFA88948),
      ornamentFill: Colors.black.withValues(alpha: 0.48),
      ayahHighlightFill: const Color(0x38D4AF37),
      ayahHighlightBorder: const Color(0xFFE6C378),
      hudBackground: const Color(0xEE121212),
      hudSurface: const Color(0xFF1E1E1E),
      hudText: const Color(0xFFEDE6D8),
      bookmarkRibbon: const Color(0xFFB8292F),
    );
  }

  Widget _buildPhotoBackgroundWithBurn() {
    Widget photoWidget = customImagePath != null
        ? Image.file(
            File(customImagePath!),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          )
        : Image.asset(
            wallpaperAssetPath!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );

    // 1. Apply genuine color-burn / multiply dimming to preserve rich deep colors
    //    while lowering highlights so white/gold Arabic calligraphy pops cleanly.
    final burnAlpha = burnIntensity.clamp(0.25, 0.85);
    if (burnMode == ShareCardBurnMode.deepBurn) {
      // Color-burn layer deepens bright areas without washing out to flat gray
      photoWidget = ColorFiltered(
        colorFilter: ColorFilter.mode(
          Color.fromRGBO(18, 22, 30, (burnAlpha * 0.65).clamp(0.15, 0.60)),
          BlendMode.colorBurn,
        ),
        child: photoWidget,
      );
    } else if (burnMode == ShareCardBurnMode.warmAmber) {
      photoWidget = ColorFiltered(
        colorFilter: ColorFilter.mode(
          Color.fromRGBO(54, 34, 12, (burnAlpha * 0.68).clamp(0.18, 0.62)),
          BlendMode.colorBurn,
        ),
        child: photoWidget,
      );
    } else {
      // Soft Frosted mode: gentle blur so busy photos never compete with Tashkeel
      photoWidget = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5),
        child: photoWidget,
      );
    }

    // 2. Smooth scrim + subtle radial vignette to anchor text contrast evenly
    final Color scrimBase = switch (burnMode) {
      ShareCardBurnMode.deepBurn => const Color(0xFF07090D),
      ShareCardBurnMode.warmAmber => const Color(0xFF1A1006),
      ShareCardBurnMode.softFrosted => const Color(0xFF090C11),
    };

    return Stack(
      fit: StackFit.expand,
      children: [
        // Solid opaque base guarantees zero transparent edge/corner pixels even when blurred
        ColoredBox(color: scrimBase),
        photoWidget,
        // Even burn dimming veil
        ColoredBox(
          color: scrimBase.withValues(alpha: (burnAlpha * 0.78).clamp(0.22, 0.76)),
        ),
        // Soft cinematic radial vignette (darker edges, gentle spotlight behind text)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 0.92,
              colors: [
                scrimBase.withValues(alpha: 0.06),
                scrimBase.withValues(alpha: (burnAlpha * 0.52).clamp(0.18, 0.50)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final effTheme = _effectiveTheme();
    final hasPhoto = _hasPhotoBg;
    final first = ayahs.first;
    final showBasmala =
        first.surahId != 9 && !(first.surahId == 1 && first.ayahNumber == 1);

    final List<Shadow>? textShadows = hasPhoto
        ? [
            // Crisp 8-directional black outline/border so Quranic calligraphy
            // stays razor-sharp even over bright photo backgrounds.
            Shadow(
              color: Colors.black.withValues(alpha: 0.96),
              blurRadius: 1.4,
              offset: const Offset(-1.25, 0),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.96),
              blurRadius: 1.4,
              offset: const Offset(1.25, 0),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.96),
              blurRadius: 1.4,
              offset: const Offset(0, -1.25),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.96),
              blurRadius: 1.4,
              offset: const Offset(0, 1.25),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.90),
              blurRadius: 1.6,
              offset: const Offset(-0.95, -0.95),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.90),
              blurRadius: 1.6,
              offset: const Offset(0.95, -0.95),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.90),
              blurRadius: 1.6,
              offset: const Offset(-0.95, 0.95),
            ),
            Shadow(
              color: Colors.black.withValues(alpha: 0.90),
              blurRadius: 1.6,
              offset: const Offset(0.95, 0.95),
            ),
            // Deep soft drop shadow for clean separation on bright areas
            Shadow(
              color: Colors.black.withValues(alpha: 0.90),
              blurRadius: 10,
              offset: const Offset(0, 2.0),
            ),
          ]
        : null;

    final double fontSize = ayahs.length <= 2
        ? 25.0
        : ayahs.length <= 5
        ? 22.0
        : ayahs.length <= 9
        ? 19.5
        : 17.5;

    final bool allUseQcf4 =
        !isIndoPak &&
        ayahs.every(
          (a) =>
              QpcFontLoaderService.instance.isPageFontLoaded(a.pageNumber) &&
              a.qpcV1Glyphs.trim().isNotEmpty,
        );

    final qcfGlyphWidgets = <Widget>[];
    final spans = <InlineSpan>[];

    if (allUseQcf4) {
      for (final a in ayahs) {
        final pageFont = QpcFontLoaderService.fontFamilyForPage(a.pageNumber);
        final glyphs = a.qpcV1Glyphs.trim().runes.toList(growable: false);
        for (int gIdx = 0; gIdx < glyphs.length; gIdx++) {
          final isEndMarker = gIdx == glyphs.length - 1;
          qcfGlyphWidgets.add(
            RichText(
              textDirection: TextDirection.ltr,
              maxLines: 1,
              softWrap: false,
              text: TextSpan(
                text: String.fromCharCode(glyphs[gIdx]),
                style: TextStyle(
                  fontFamily: pageFont,
                  fontSize: fontSize * 1.12,
                  fontWeight: FontWeight.w400,
                  height: 1.75,
                  leadingDistribution: TextLeadingDistribution.even,
                  color: isEndMarker
                      ? effTheme.ornamentPrimary
                      : effTheme.glyphColor,
                  shadows: textShadows,
                ),
              ),
            ),
          );
        }
      }
    } else {
      for (int i = 0; i < ayahs.length; i++) {
        final a = ayahs[i];
        if (isIndoPak) {
          spans.add(
            TextSpan(
              text: '${a.textUthmani.trim()} ',
              style: TextStyle(
                fontFamily: 'IndoPak',
                fontSize: fontSize,
                height: 1.95,
                color: effTheme.glyphColor,
                shadows: textShadows,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '﴿${ArabicUtils.toArabicDigits(a.ayahNumber)}﴾ ',
              style: TextStyle(
                fontFamily: 'IndoPak',
                fontSize: fontSize * 0.90,
                height: 1.95,
                color: effTheme.ornamentPrimary,
                fontWeight: FontWeight.w800,
                shadows: textShadows,
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(
              text:
                  '${a.textUthmani.trim()} ﴿${ArabicUtils.toArabicDigits(a.ayahNumber)}﴾ ',
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                fontSize: fontSize,
                height: 1.9,
                color: effTheme.glyphColor,
                shadows: textShadows,
              ),
            ),
          );
        }
      }
    }

    final innerContent = Padding(
      padding: minimalLayout
          ? const EdgeInsets.fromLTRB(24, 34, 24, 26)
          : const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!minimalLayout) ...[
            // 1. Top Metadata Bar (Juz & Page on one side, Ayah Range on the other)
            Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      juzAndPageLabel,
                      style: TextStyle(
                        color: effTheme.secondaryTextColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        shadows: textShadows,
                      ),
                    ),
                    Text(
                      ayahRangeLabel,
                      style: TextStyle(
                        color: effTheme.ornamentPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        shadows: textShadows,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),

            // 2. Authentic Ornamental Surah Header Banner
            SizedBox(
              height: 52,
              child: SurahHeaderBanner(
                surahId: first.surahId,
                headerText: first.surahNameArabic,
                surahInfo: surahInfo,
                theme: effTheme,
                openingSpreadStyle: true,
              ),
            ),

            // 3. Calligraphic Basmala
            if (showBasmala) ...[
              const SizedBox(height: 10),
              Center(
                child: Text(
                  '\uE000',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: 'QPC1BSML',
                    fontSize: 28,
                    height: 1.05,
                    color: effTheme.glyphColor,
                    shadows: textShadows,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),
          ],

          // 4. Illuminated Ayah(s) Text Body
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: minimalLayout ? 14 : 8,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: allUseQcf4
                  ? Wrap(
                      direction: Axis.horizontal,
                      textDirection: TextDirection.rtl,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 0.0,
                      runSpacing: 2.0,
                      children: qcfGlyphWidgets,
                    )
                  : RichText(
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      text: TextSpan(children: spans),
                    ),
            ),
          ),

          // 5. Ornamental Reciter Badge (shown when sharing Video with Recitation)
          if (reciter != null) ...[
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: hasPhoto
                      ? Colors.black.withValues(alpha: 0.44)
                      : const Color(0xFF2B8A62).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasPhoto
                        ? const Color(0xFF4ADE80).withValues(alpha: 0.78)
                        : const Color(0xFF2B8A62),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.graphic_eq_rounded,
                      size: 16,
                      color: hasPhoto
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF2B8A62),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tr(
                          'تلاوة: ${reciter!.arabicName}',
                          'Recitation: ${reciter!.displayName}',
                          'تلاوت: ${reciter!.arabicName}',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: effTheme.glyphColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          shadows: textShadows,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          SizedBox(height: minimalLayout ? 18 : 12),

          // 6. Bottom Footer: Minimal Surah Name OR Full Metadata Cartouche
          if (minimalLayout)
            Column(
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 1.4,
                    decoration: BoxDecoration(
                      color: effTheme.ornamentPrimary.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(
                    'سورة $surahDisplayName',
                    'Surah $surahDisplayName',
                    'سورۃ $surahDisplayName',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: effTheme.ornamentPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    shadows: textShadows,
                  ),
                ),
                if (!hideAppReference) ...[
                  const SizedBox(height: 4),
                  Text(
                    'مصحف الختمة • Khatma Mushaf',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: effTheme.secondaryTextColor.withValues(
                        alpha: 0.82,
                      ),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      shadows: textShadows,
                    ),
                  ),
                ],
              ],
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: effTheme.ornamentFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: effTheme.ornamentPrimary.withValues(alpha: 0.65),
                  width: 1.2,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    '${tr('سورة $surahDisplayName', 'Surah $surahDisplayName', 'سورۃ $surahDisplayName')} • $ayahRangeLabel • $juzAndPageLabel',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: effTheme.glyphColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      shadows: textShadows,
                    ),
                  ),
                  if (!hideAppReference) ...[
                    const SizedBox(height: 2),
                    Text(
                      'مصحف الختمة • Khatma Mushaf',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: effTheme.ornamentPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        shadows: textShadows,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );

    Widget buildLayeredCard(Widget childContent) {
      // Use rectangular ClipRect (not ClipRRect) inside the RepaintBoundary so the
      // exported PNG fills every pixel to all 4 corners with zero transparent/white corners.
      return ClipRect(
        child: Stack(
          children: [
            if (hasPhoto)
              Positioned.fill(child: _buildPhotoBackgroundWithBurn()),
            Positioned.fill(
              child: CustomPaint(
                painter: _DecoratedShareCardPainter(
                  pageBackground: effTheme.pageBackground,
                  outerBorder: effTheme.pageOuterBorder,
                  innerBorder: effTheme.pageInnerBorder,
                  ornamentPrimary: effTheme.ornamentPrimary,
                  ornamentSecondary: effTheme.ornamentSecondary,
                  ornamentFill: effTheme.ornamentFill,
                  transparentBackground: hasPhoto,
                ),
              ),
            ),
            childContent,
          ],
        ),
      );
    }

    if (aspectRatio == ShareCardAspectRatio.auto) {
      return buildLayeredCard(innerContent);
    }

    final double targetRatio = aspectRatio == ShareCardAspectRatio.square
        ? 1.0
        : (9.0 / 16.0);

    return AspectRatio(
      aspectRatio: targetRatio,
      child: buildLayeredCard(
        LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: innerContent,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DecoratedShareCardPainter extends CustomPainter {
  final Color pageBackground;
  final Color outerBorder;
  final Color innerBorder;
  final Color ornamentPrimary;
  final Color ornamentSecondary;
  final Color ornamentFill;
  final bool transparentBackground;

  const _DecoratedShareCardPainter({
    required this.pageBackground,
    required this.outerBorder,
    required this.innerBorder,
    required this.ornamentPrimary,
    required this.ornamentSecondary,
    required this.ornamentFill,
    this.transparentBackground = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;

    // Background fill covers the entire rectangular image (omitted over photo backgrounds)
    // so shared PNGs never exhibit white/transparent corner triangles.
    if (!transparentBackground) {
      final bgPaint = Paint()
        ..color = pageBackground
        ..style = PaintingStyle.fill;
      canvas.drawRect(fullRect, bgPaint);
    }

    // Outer gold border
    final outerRect = fullRect.deflate(5.0);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(14),
    );
    final outerPaint = Paint()
      ..color = outerBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawRRect(outerRRect, outerPaint);

    // Subtle frame band fill between outer and inner border
    final midRect = outerRect.deflate(4.0);
    final midRRect = RRect.fromRectAndRadius(
      midRect,
      const Radius.circular(11),
    );
    if (!transparentBackground) {
      final bandPath = Path()
        ..addRRect(outerRRect)
        ..addRRect(midRRect)
        ..fillType = PathFillType.evenOdd;
      canvas.drawPath(
        bandPath,
        Paint()
          ..color = ornamentFill
          ..style = PaintingStyle.fill,
      );
    }

    // Inner double-rule border
    final innerPaint = Paint()
      ..color = innerBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawRRect(midRRect, innerPaint);

    // 4 Corner floral rosettes
    final corners = <Offset>[
      Offset(outerRect.left + 8, outerRect.top + 8),
      Offset(outerRect.right - 8, outerRect.top + 8),
      Offset(outerRect.left + 8, outerRect.bottom - 8),
      Offset(outerRect.right - 8, outerRect.bottom - 8),
    ];
    final dotPaint = Paint()
      ..color = ornamentPrimary
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = ornamentSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final c in corners) {
      if (!transparentBackground) {
        canvas.drawCircle(c, 4.2, Paint()..color = pageBackground);
      }
      canvas.drawCircle(c, 4.2, ringPaint);
      canvas.drawCircle(c, 2.2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DecoratedShareCardPainter oldDelegate) {
    return oldDelegate.pageBackground != pageBackground ||
        oldDelegate.outerBorder != outerBorder ||
        oldDelegate.ornamentPrimary != ornamentPrimary ||
        oldDelegate.transparentBackground != transparentBackground;
  }
}
