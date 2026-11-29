import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n/l10n.dart';
import '../models/khatma_models.dart';
import '../services/mushaf_system_service.dart';
import '../state/mushaf_controller.dart';
import '../utils/arabic_utils.dart';
import '../utils/mushaf_date_utils.dart';

/// Shows the polite "Rate This App" dialog after 10 app sessions.
Future<void> showRateAppDialog(
  BuildContext context, {
  required MushafController controller,
}) async {
  final theme = controller.theme;
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) {
      return Directionality(
        textDirection: L10n.dir,
        child: AlertDialog(
          backgroundColor: theme.pageBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.ornamentPrimary, width: 1.6),
          ),
          contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: theme.ornamentPrimary, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (_) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      Icons.star_rounded,
                      color: Color(0xFFD9A441),
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'هل أعجبك تطبيق مصحف الختمة؟',
                  'Enjoying Khatma Mushaf?',
                  'کیا آپ کو مصحف الختمة پسند آئی؟',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  'تقييمك للتطبيق في المتجر ومشاركته مع غيرك يساهمان في نشر كتاب الله والدلالة على الخير — «الدَّالُّ عَلَى الْخَيْرِ كَفَاعِلِهِ».',
                  'Your rating on the store helps more Muslims discover the app and read the Holy Quran — "Whoever guides someone to goodness will have a reward like the one who did it."',
                  'اسٹور پر آپ کی درجہ بندی مزید مسلمانوں تک قرآنِ کریم پہنچانے میں مددگار ہوگی — «نیکی کی راہ دکھانے والا نیکی کرنے والے کی طرح ہے»۔',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.secondaryTextColor,
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.ornamentPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    controller.rateAppNow();
                  },
                  icon: const Icon(Icons.star_rounded, size: 20),
                  label: Text(
                    tr(
                      'تقييم التطبيق الآن',
                      'Rate This App Now',
                      'ابھی درجہ بندی کریں',
                    ),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.ornamentPrimary,
                    side: BorderSide(color: theme.ornamentPrimary),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    controller.shareApp();
                  },
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: Text(
                    tr(
                      'مشاركة التطبيق مع الأهل والأصدقاء',
                      'Share App with Family & Friends',
                      'دوستوں اور اہلِ خانہ کے ساتھ شیئر کریں',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      controller.snoozeRateAppPrompt();
                      Navigator.of(dialogCtx).pop();
                    },
                    child: Text(
                      tr('تذكيري لاحقاً', 'Remind Me Later', 'بعد میں یاد دلائیں'),
                      style: TextStyle(
                        color: theme.secondaryTextColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      controller.dismissRateAppPromptPermanently();
                      Navigator.of(dialogCtx).pop();
                    },
                    child: Text(
                      tr('لا، شكراً', 'No, Thanks', 'نہیں، شکریہ'),
                      style: TextStyle(
                        color: theme.secondaryTextColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens a preview & share modal for the Khatma Progress Report Image Card.
/// Contains ONLY the 4 progress fields:
/// 1. Started date
/// 2. Current location (Surah, Ayah, Page, Juz)
/// 3. Completion Percentage
/// 4. Duration in days
Future<void> showShareKhatmaProgressDialog(
  BuildContext context, {
  required MushafController controller,
  required KhatmaRecord khatma,
}) async {
  final report = controller.generateKhatmaReport(khatma);
  await showDialog<void>(
    context: context,
    builder: (_) => _KhatmaProgressImageDialog(
      controller: controller,
      khatma: khatma,
      report: report,
    ),
  );
}

/// Opens the interactive Khatma Completion Certificate dialog where the user
/// can enter their name, preview the stamped certificate with App Icon on top,
/// and share it as a high-resolution PNG image.
Future<void> showKhatmaCertificateDialog(
  BuildContext context, {
  required MushafController controller,
  required KhatmaRecord khatma,
}) async {
  final report = controller.generateKhatmaReport(khatma);
  await showDialog<void>(
    context: context,
    builder: (_) => _KhatmaCertificateDialog(
      controller: controller,
      khatma: khatma,
      report: report,
    ),
  );
}

class _KhatmaProgressImageDialog extends StatefulWidget {
  final MushafController controller;
  final KhatmaRecord khatma;
  final KhatmaReport report;

  const _KhatmaProgressImageDialog({
    required this.controller,
    required this.khatma,
    required this.report,
  });

  @override
  State<_KhatmaProgressImageDialog> createState() =>
      _KhatmaProgressImageDialogState();
}

class _KhatmaProgressImageDialogState
    extends State<_KhatmaProgressImageDialog> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _captureAndShare() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final uiImage = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final pngBytes = byteData.buffer.asUint8List();
      await MushafSystemService.instance.shareImageBytes(
        pngBytes,
        caption: tr(
          'تقدمي في ختمة القرآن الكريم عبر تطبيق مصحف الختمة 📖\n${MushafSystemService.landingPageUrl}',
          'My Quran Khatma progress on Khatma Mushaf 📖\n${MushafSystemService.landingPageUrl}',
          'مصحف الختمة ایپ پر میرے ختمِ قرآن کی پیش رفت 📖\n${MushafSystemService.landingPageUrl}',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final khatma = widget.khatma;
    final report = widget.report;
    final mark = khatma.currentMark;
    final pct = (khatma.progressRatio * 100).clamp(0.0, 100.0);
    final pctText =
        '${ArabicUtils.toArabicDigits(pct.toStringAsFixed(1))}%';
    final days = report.calendarDaysSpan < 1 ? 1 : report.calendarDaysSpan;
    final daysText = tr(
      '${ArabicUtils.toArabicDigits(days)} ${days == 1 ? 'يوم' : 'يوماً'}',
      '$days ${days == 1 ? 'day' : 'days'}',
      '${ArabicUtils.toArabicDigits(days)} دن',
    );

    final String locationText;
    final String locationSubText;
    if (khatma.isCompleted) {
      locationText = tr(
        'سورة الناس • الآية ٦ (ختم المصحف كاملاً)',
        'Surah An-Nas • Ayah 6 (Completed)',
        'سورۃ الناس • آیت ٦ (مکمل ختمِ قرآن)',
      );
      locationSubText = tr(
        'صفحة ٦٠٤ • الجزء ٣٠',
        'Page 604 • Juz 30',
        'صفحہ ٦٠٤ • پارہ ٣٠',
      );
    } else if (mark == null) {
      locationText = tr(
        'سورة الفاتحة • الآية ١',
        'Surah Al-Fatihah • Ayah 1',
        'سورۃ الفاتحہ • آیت ١',
      );
      locationSubText = tr(
        'صفحة ١ • الجزء ١',
        'Page 1 • Juz 1',
        'صفحہ ١ • پارہ ١',
      );
    } else {
      final surahInfo = widget.controller.getSurahById(mark.surahId);
      final surahDisplay = surahInfo != null
          ? L10n.surahName(surahInfo)
          : 'سورة ${mark.surahNameArabic}';
      locationText = tr(
        '$surahDisplay • الآية ${ArabicUtils.toArabicDigits(mark.ayahNumber)}',
        '$surahDisplay • Ayah ${mark.ayahNumber}',
        '$surahDisplay • آیت ${ArabicUtils.toArabicDigits(mark.ayahNumber)}',
      );
      locationSubText = tr(
        'صفحة ${ArabicUtils.toArabicDigits(mark.pageNumber)} • الجزء ${ArabicUtils.toArabicDigits(mark.juzNumber)}',
        'Page ${mark.pageNumber} • Juz ${mark.juzNumber}',
        'صفحہ ${ArabicUtils.toArabicDigits(mark.pageNumber)} • پارہ ${ArabicUtils.toArabicDigits(mark.juzNumber)}',
      );
    }

    final startedHijri = MushafDateUtils.formatHijri(khatma.startedAt);
    final startedGreg = MushafDateUtils.formatGregorian(khatma.startedAt);

    return Directionality(
      textDirection: L10n.dir,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rendered Shareable Card inside RepaintBoundary
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  width: 380,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFCF8EE),
                        Color(0xFFF4EAD5),
                        Color(0xFFEBDCC0),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFB58E47),
                      width: 2.2,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF5E8),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFC9A660),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // App Icon & Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFB58E47),
                                  width: 1.5,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10.5),
                                child: Image.asset(
                                  'assets/images/app_icon.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'مُصْحَفُ الْخَتْمَةِ',
                                    'Khatma Mushaf',
                                    'مُصْحَفُ الْخَتْمَةِ',
                                  ),
                                  style: const TextStyle(
                                    color: Color(0xFF1A130A),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'بطاقة تقدم الختمة القرآنية',
                                    'Quran Khatma Progress Report',
                                    'ختمِ قرآن کی پیش رفت رپورٹ',
                                  ),
                                  style: const TextStyle(
                                    color: Color(0xFF7D5C25),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 1. Completion Percentage Box
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF123F30), Color(0xFF1A5743)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFD9B468),
                              width: 1.4,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                tr(
                                  'نسبة الإنجاز في الختمة',
                                  'Completion Percentage',
                                  'تکمیل کا فیصد',
                                ),
                                style: const TextStyle(
                                  color: Color(0xFFE8D19A),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                pctText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: khatma.progressRatio.clamp(0.03, 1.0),
                                  minHeight: 10,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.18,
                                  ),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Color(0xFFE6C373),
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 2. Current Location Reached
                        _CardMetricTile(
                          icon: Icons.flag_rounded,
                          label: tr(
                            'الموضع الحالي',
                            'Current Location',
                            'موجودہ مقام',
                          ),
                          primaryValue: locationText,
                          secondaryValue: locationSubText,
                        ),
                        const SizedBox(height: 10),

                        // 3. Started Date & 4. Duration in Days (Side-by-side)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 3,
                                child: _CardMetricTile(
                                  icon: Icons.event_rounded,
                                  label: tr(
                                    'تاريخ البدء',
                                    'Started On',
                                    'تاریخِ آغاز',
                                  ),
                                  primaryValue: startedHijri,
                                  secondaryValue: startedGreg,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: _CardMetricTile(
                                  icon: Icons.timer_outlined,
                                  label: tr(
                                    'المدة بالأيام',
                                    'Duration',
                                    'مدت (دن)',
                                  ),
                                  primaryValue: daysText,
                                  secondaryValue: khatma.displayTitle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1, color: Color(0xFFD8C39A)),
                        const SizedBox(height: 8),
                        const Text(
                          'alqalamsoftware.com/khatma-mushaf',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: Color(0xFF7D5C25),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Action Buttons
              Container(
                width: 380,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.pageOuterBorder),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        tr('إغلاق', 'Close', 'بند کریں'),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.ornamentPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isSharing ? null : _captureAndShare,
                        icon: _isSharing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.ios_share_rounded, size: 19),
                        label: Text(
                          tr(
                            'مشاركة بطاقة التقدم كصورة',
                            'Share Progress Image',
                            'پیش رفت کارڈ شیئر کریں',
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
}

class _CardMetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String primaryValue;
  final String secondaryValue;

  const _CardMetricTile({
    required this.icon,
    required this.label,
    required this.primaryValue,
    required this.secondaryValue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E9D2),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFD5BC8A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: const Color(0xFF8C6625)),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF6B532B),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            primaryValue,
            style: const TextStyle(
              color: Color(0xFF1A130A),
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              height: 1.25,
            ),
          ),
          if (secondaryValue.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              secondaryValue,
              style: const TextStyle(
                color: Color(0xFF5A4523),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KhatmaCertificateDialog extends StatefulWidget {
  final MushafController controller;
  final KhatmaRecord khatma;
  final KhatmaReport report;

  const _KhatmaCertificateDialog({
    required this.controller,
    required this.khatma,
    required this.report,
  });

  @override
  State<_KhatmaCertificateDialog> createState() =>
      _KhatmaCertificateDialogState();
}

class _KhatmaCertificateDialogState extends State<_KhatmaCertificateDialog> {
  final GlobalKey _certKey = GlobalKey();
  late final TextEditingController _nameController;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.controller.certificateUserName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _captureAndShareCertificate() async {
    if (_isSharing) return;
    FocusScope.of(context).unfocus();
    widget.controller.setCertificateUserName(_nameController.text);
    setState(() => _isSharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _certKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final uiImage = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final pngBytes = byteData.buffer.asUint8List();
      await MushafSystemService.instance.shareImageBytes(
        pngBytes,
        caption: tr(
          'الحمد لله الذي بنعمته تتم الصالحات — شهادة إتمام ختمة القرآن الكريم عبر تطبيق مصحف الختمة 📖\n${MushafSystemService.landingPageUrl}',
          'Alhamdulillah — My Holy Quran Khatma Completion Certificate on Khatma Mushaf 📖\n${MushafSystemService.landingPageUrl}',
          'الحمد للہ — مصحف الختمة ایپ پر میرے ختمِ قرآن کی تکمیل کی سند 📖\n${MushafSystemService.landingPageUrl}',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final report = widget.report;
    final typedName = _nameController.text.trim();
    final displayName = typedName.isNotEmpty
        ? typedName
        : tr(
            'قارئ القرآن الكريم',
            'Honored Reader of the Holy Quran',
            'قاریٔ قرآنِ مجید',
          );

    final startHijri = MushafDateUtils.formatHijri(report.startedAt);
    final startGreg = MushafDateUtils.formatGregorian(report.startedAt);
    final endHijri = MushafDateUtils.formatHijri(report.completedAt);
    final endGreg = MushafDateUtils.formatGregorian(report.completedAt);

    final juzPerDay = ArabicUtils.toArabicDigits(
      report.averageJuzPerDay.toStringAsFixed(2),
    );
    final ayahsPerDay = ArabicUtils.toArabicDigits(
      report.averageAyahsPerDay.toStringAsFixed(1),
    );
    final daysSpent = report.calendarDaysSpan < 1 ? 1 : report.calendarDaysSpan;
    final daysSpentText = tr(
      '${ArabicUtils.toArabicDigits(daysSpent)} ${daysSpent == 1 ? 'يوم' : 'يوماً'}',
      '$daysSpent ${daysSpent == 1 ? 'day' : 'days'}',
      '${ArabicUtils.toArabicDigits(daysSpent)} دن',
    );

    return Directionality(
      textDirection: L10n.dir,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Name Input Bar
              Container(
                width: 390,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.ornamentPrimary, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        'أدخل الاسم الذي ترغب بظهوره على شهادة الختمة:',
                        'Enter the name you want displayed on the certificate:',
                        'وہ نام درج کریں جو آپ سند پر دکھانا چاہتے ہیں:',
                      ),
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      onChanged: (v) {
                        widget.controller.setCertificateUserName(v);
                        setState(() {});
                      },
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: theme.ornamentFill,
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                          color: theme.ornamentPrimary,
                          size: 20,
                        ),
                        hintText: tr(
                          'مثال: حسام مصطفى',
                          'e.g. Ahmad Al-Mansoor',
                          'مثال: احمد منصور',
                        ),
                        hintStyle: TextStyle(
                          color: theme.secondaryTextColor.withValues(
                            alpha: 0.7,
                          ),
                          fontSize: 13,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.pageInnerBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.pageInnerBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: theme.ornamentPrimary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Certificate Image inside RepaintBoundary
              RepaintBoundary(
                key: _certKey,
                child: Container(
                  width: 390,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF0F382B),
                        Color(0xFF174F3D),
                        Color(0xFF0D2E23),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFDAB66A),
                      width: 2.5,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFFDF9F0),
                          Color(0xFFF6ECD7),
                          Color(0xFFEFE0C2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFB89043),
                        width: 1.8,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Top App Icon & Brand
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFB89043),
                                  width: 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.asset(
                                  'assets/images/app_icon.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'مُصْحَفُ الْخَتْمَةِ • KHATMA MUSHAF',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: Color(0xFF7D5C25),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF144836),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFDAB66A),
                                  width: 1.3,
                                ),
                              ),
                              child: Text(
                                tr(
                                  '✦ شَهَادَةُ إِتْمَامِ خَتْمَةِ الْقُرْآنِ الْكَرِيمِ ✦',
                                  '✦ KHATMA COMPLETION CERTIFICATE ✦',
                                  '✦ سندِ تکمیلِ ختمِ قرآنِ مجید ✦',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFF6DFAA),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              tr(
                                'الحمد لله الذي بنعمته تتم الصالحات\nتُمنح هذه الشهادة تقديراً وتوثيقاً لإتمام ختمة القرآن الكريم لـ:',
                                'Praise be to Allah by Whose grace good deeds are completed.\nThis certificate is proudly presented to:',
                                'الحمد للہ جس کی نعمت سے نیک کام مکمل ہوتے ہیں\nتکمیلِ ختمِ قرآنِ مجید کی یہ سند پیش کی جاتی ہے:',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF5A4523),
                                fontSize: 12,
                                height: 1.45,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),

                            // User Name Display Banner
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFCF5),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFB89043),
                                  width: 1.6,
                                ),
                              ),
                              child: Text(
                                displayName,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF123F30),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // 4 Required Certificate Metrics (2x2 Grid)
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _CardMetricTile(
                                      icon: Icons.play_circle_outline_rounded,
                                      label: tr(
                                        'تاريخ البدء',
                                        'Starting Date',
                                        'تاریخِ آغاز',
                                      ),
                                      primaryValue: startHijri,
                                      secondaryValue: startGreg,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _CardMetricTile(
                                      icon: Icons.verified_rounded,
                                      label: tr(
                                        'تاريخ الإتمام',
                                        'Ending Date',
                                        'تاریخِ تکمیل',
                                      ),
                                      primaryValue: endHijri,
                                      secondaryValue: endGreg,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _CardMetricTile(
                                      icon: Icons.auto_stories_rounded,
                                      label: tr(
                                        'معدل الأجزاء يومياً',
                                        'Juzs Read / Day',
                                        'روزانہ اوسط پارے',
                                      ),
                                      primaryValue: tr(
                                        '$juzPerDay جزء / يوم',
                                        '$juzPerDay Juz / day',
                                        '$juzPerDay پارے / دن',
                                      ),
                                      secondaryValue: tr(
                                        '٣٠ جزءاً كاملاً',
                                        'All 30 Juzs completed',
                                        'مکمل ٣٠ پارے',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _CardMetricTile(
                                      icon: Icons.menu_book_rounded,
                                      label: tr(
                                        'معدل الآيات يومياً',
                                        'Ayahs Read / Day',
                                        'روزانہ اوسط آیات',
                                      ),
                                      primaryValue: tr(
                                        '$ayahsPerDay آية / يوم',
                                        '$ayahsPerDay Ayahs / day',
                                        '$ayahsPerDay آیات / دن',
                                      ),
                                      secondaryValue: tr(
                                        '٦,٢٣٦ آية قرآنية',
                                        '6,236 Quranic Ayahs',
                                        '٦,٢٣٦ قرآنی آیات',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            _CardMetricTile(
                              icon: Icons.timer_outlined,
                              label: tr(
                                'المدة المستغرقة لإتمام الختمة',
                                'Duration Completed In',
                                'تکمیلِ ختمہ کی کل مدت',
                              ),
                              primaryValue: daysSpentText,
                              secondaryValue: widget.khatma.displayTitle,
                            ),
                            const SizedBox(height: 14),

                            // Bottom Row: Prayer + Official COMPLETED Stamp
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr(
                                          '«تَقَبَّلَ اللَّهُ مِنَّا وَمِنْكُمْ صَالِحَ الأَعْمَالِ»',
                                          '“May Allah accept our good deeds and yours.”',
                                          '«اللہ ہم سے اور آپ سے نیک اعمال قبول فرمائے»',
                                        ),
                                        style: const TextStyle(
                                          color: Color(0xFF144836),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'alqalamsoftware.com/khatma-mushaf',
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          color: Color(0xFF7D5C25),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const _CompletedSealStampWidget(),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. Action Buttons
              Container(
                width: 390,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: theme.pageBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.pageOuterBorder),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        tr('إغلاق', 'Close', 'بند کریں'),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF17523F),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isSharing
                            ? null
                            : _captureAndShareCertificate,
                        icon: _isSharing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.workspace_premium_rounded, size: 20),
                        label: Text(
                          tr(
                            'مشاركة شهادة الختمة كصورة',
                            'Share Certificate Image',
                            'سند بطور تصویر شیئر کریں',
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
}

/// Official circular "COMPLETED / تَمَّتْ بِحَمْدِ اللَّهِ" seal stamp widget.
class _CompletedSealStampWidget extends StatelessWidget {
  const _CompletedSealStampWidget();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.19,
      child: SizedBox(
        width: 96,
        height: 96,
        child: CustomPaint(
          painter: _CompletedSealStampPainter(),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'تَمَّتْ بِحَمْدِ اللَّهِ',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: Color(0xFF14533C),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '★ COMPLETED ★',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: Color(0xFF9C2B23),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'مُصْحَفُ الْخَتْمَةِ',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: Color(0xFF8C6625),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedSealStampPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 2;

    // Soft stamp ink fill
    final fillPaint = Paint()
      ..color = const Color(0xFF14533C).withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerR - 3, fillPaint);

    // Serrated / scalloped outer stamp seal ring
    final sealPath = Path();
    const teeth = 36;
    for (int i = 0; i <= teeth; i++) {
      final angle = (i * 2 * math.pi) / teeth;
      final r = i.isEven ? outerR : outerR - 3.2;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        sealPath.moveTo(x, y);
      } else {
        sealPath.lineTo(x, y);
      }
    }
    sealPath.close();

    final outerStroke = Paint()
      ..color = const Color(0xFF14533C).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawPath(sealPath, outerStroke);

    // Inner double rings
    final innerStroke = Paint()
      ..color = const Color(0xFF9C2B23).withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, outerR - 7, innerStroke);

    final goldStroke = Paint()
      ..color = const Color(0xFFB89043).withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, outerR - 11, goldStroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
