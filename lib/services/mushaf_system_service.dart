import 'dart:io';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/khatma_models.dart';

/// Handles platform system integrations via `com.mushaf.app/system`:
/// 1. Opening external URLs (such as the Help YouTube video).
/// 2. Scheduling / canceling the 24-hour Khatma reading reminder notification.
class MushafSystemService {
  MushafSystemService._() {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }
  static final MushafSystemService instance = MushafSystemService._();

  static const MethodChannel _channel = MethodChannel('com.mushaf.app/system');

  void Function(double progress)? _activeVideoProgressCallback;
  void Function(int page, int surahId)? onNotificationPageTap;

  static const String surahMulkReminderId = 'surah_mulk_nightly';
  static const int surahMulkId = 67;
  static const int surahMulkPage = 562;

  static const String surahKahfReminderId = 'surah_kahf_friday';
  static const int surahKahfId = 18;
  static const int surahKahfPage = 293;
  static const int fridayWeekday = 6; // Sun=1 .. Fri=6 .. Sat=7 (iOS & Android)

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onVideoProgress') {
      final args = call.arguments;
      if (args is Map && args['progress'] is num) {
        final p = (args['progress'] as num).toDouble().clamp(0.0, 1.0);
        _activeVideoProgressCallback?.call(p);
      }
    } else if (call.method == 'onNotificationPageTap') {
      final args = call.arguments;
      if (args is Map && args['page'] is num) {
        final page = (args['page'] as num).toInt().clamp(1, 604);
        final surahId = args['surahId'] is num
            ? (args['surahId'] as num).toInt()
            : 0;
        onNotificationPageTap?.call(page, surahId);
      }
    }
  }

  /// Language-specific YouTube tutorial URLs.
  static const String helpYoutubeUrlAr = 'https://youtu.be/tmzo2asUEIU';
  static const String helpYoutubeUrlEn =
      'https://youtube.com/shorts/3ZGP-RqtvYE';
  static const String helpYoutubeUrlUr =
      'https://youtube.com/shorts/4wVwTujVAmU';

  /// Official store and landing page URLs for sharing and rating the app.
  static const String landingPageUrl =
      'https://alqalamsoftware.com/khatma-mushaf';
  static const String appStoreUrl =
      'https://apps.apple.com/app/id6834815058';
  static const String appStoreWriteReviewUrl =
      'https://apps.apple.com/app/id6834815058?action=write-review';
  static const String googlePlayUrl =
      'https://play.google.com/store/apps/details?id=com.alqalamsoftware.khatmamushaf';

  /// Opens the platform store listing (App Store review page on iOS, Google Play on Android).
  Future<bool> openStoreForRating() {
    final url = Platform.isIOS ? appStoreWriteReviewUrl : googlePlayUrl;
    return openExternalUrl(url);
  }

  /// Requests the OS-native in-app review sheet (StoreKit on iOS, Google Play
  /// In-App Review on Android). Both platforms enforce OS-level display quotas
  /// and may silently skip presenting UI.
  Future<bool> requestInAppReview() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestInAppReview');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shares a localized invitation to download Khatma Mushaf with links to both stores.
  Future<bool> shareAppLink() {
    final message = tr(
      '📖 تطبيق «مصحف الختمة» — مصحف المدينة النبوية ١٤٤١هـ وخط النستعليق بدون إنترنت، مع تتبع دقيق للختمة والحسنات، نطق الكلمات وتلاوة الآيات، وتمرير عمودي مريح لصلاة النافلة وقيام الليل (مجاني ١٠٠٪ وبدون إعلانات):\n'
          '$landingPageUrl\n\n'
          '• آيفون وآيباد (App Store):\n$appStoreUrl\n'
          '• أندرويد (Google Play):\n$googlePlayUrl',
      '📖 Khatma Mushaf — Authentic 1441H Madinah Mushaf & Indo-Pak script completely offline, with letter-accurate Khatma tracking, word pronunciation, reciters & smooth vertical scroll for Nafal prayers (100% free & zero ads):\n'
          '$landingPageUrl\n\n'
          '• iPhone & iPad (App Store):\n$appStoreUrl\n'
          '• Android (Google Play):\n$googlePlayUrl',
      '📖 «مصحف الختمة» — مستند مدینہ مصحف ١٤٤١ھ اور نستعلیق خط مکمل آف لائن، ختمِ قرآن کی درست پیش رفت، الفاظ کا تلفظ اور نفل نماز کے لیے آسان اسکرولنگ (١٠٠٪ مفت اور بغیر اشتہارات):\n'
          '$landingPageUrl\n\n'
          '• iPhone & iPad (App Store):\n$appStoreUrl\n'
          '• Android (Google Play):\n$googlePlayUrl',
    );
    return shareText(message);
  }

  /// Returns the tutorial YouTube URL matching [lang].
  static String helpYoutubeUrlForLanguage(AppLanguage lang) => switch (lang) {
    AppLanguage.arabic => helpYoutubeUrlAr,
    AppLanguage.english => helpYoutubeUrlEn,
    AppLanguage.urdu => helpYoutubeUrlUr,
  };

  /// Opens [url] in the external browser or YouTube app.
  Future<bool> openExternalUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Syncs the 24-hour Khatma inactivity notification with [activeKhatma].
  ///
  /// - If [activeKhatma] is null (or completed), cancels any pending reminder.
  /// - If [activeKhatma] is active, schedules a localized reminder for 24 hours
  ///   after the user's last Khatma progress mark (or Khatma start time if no
  ///   mark has been placed yet).
  Future<void> syncKhatmaReminder(KhatmaRecord? activeKhatma) async {
    if (activeKhatma == null || !activeKhatma.isActive) {
      await cancelKhatmaReminder();
      return;
    }

    final DateTime lastActivity =
        activeKhatma.currentMark?.recordedAt ?? activeKhatma.startedAt;
    final DateTime nextFireTime = lastActivity.add(const Duration(hours: 24));
    final DateTime now = DateTime.now();

    // If less than 24h has passed since last activity, fire at (lastActivity + 24h).
    // If 24h has already elapsed while the app was closed, schedule the next 24h cycle.
    int delaySeconds = nextFireTime.difference(now).inSeconds;
    if (delaySeconds < 60) {
      delaySeconds = 86400;
    }

    final title = tr(
      'حان وقت وردك القرآني في مصحف الختمة 📖',
      'Time for your Quran Khatma reading 📖',
      'تلاوتِ قرآن اور ختمہ کا وقت 📖',
    );
    final khatmaName = activeKhatma.displayTitle;
    final body = tr(
      'مرّت ٢٤ ساعة منذ آخر علامة في «$khatmaName». لا تحرم قلبك نور القرآن اليوم ولو بصفحة واحدة — ﴿فَاقْرَؤُوا مَا تَيَسَّرَ مِنَ الْقُرْآنِ﴾.',
      '24 hours have passed since you last marked progress in "$khatmaName". Illuminate your heart with the Quran today, even with a single page — "So recite what is easy for you of the Quran."',
      '«$khatmaName» میں آخری نشان لگائے ٢٤ گھنٹے گزر چکے ہیں۔ آج اپنے دل کو قرآن کے نور سے منور کریں، چاہے ایک ہی صفحہ پڑھیں — ﴿فَاقْرَؤُوا مَا تَيَسَّرَ مِنَ الْقُرْآنِ﴾۔',
    );

    try {
      await _channel.invokeMethod<bool>('scheduleKhatmaReminder', {
        'title': title,
        'body': body,
        'delaySeconds': delaySeconds,
      });
    } catch (_) {
      // Ignore in headless/test environments
    }
  }

  /// Cancels any pending Khatma inactivity notification.
  Future<void> cancelKhatmaReminder() async {
    try {
      await _channel.invokeMethod<bool>('cancelKhatmaReminder');
    } catch (_) {
      // Ignore in headless/test environments
    }
  }

  String get _snooze30Label => tr('غفوة ٣٠ د', 'Snooze 30m', '٣٠ منٹ مؤخر');
  String get _snooze60Label => tr('غفوة ساعة', 'Snooze 1h', '١ گھنٹہ مؤخر');

  ({String title, String body, String id, int page, int surahId})
  _surahReminderContent(int surahId) {
    if (surahId == surahKahfId) {
      return (
        id: surahKahfReminderId,
        page: surahKahfPage,
        surahId: surahKahfId,
        title: tr(
          'نور الجمعة: سورة الكهف ✨',
          'Friday Light: Surah Al-Kahf ✨',
          'جمعہ کا نور: سورۃ الکہف ✨',
        ),
        body: tr(
          'لا تنسَ قراءة سورة الكهف اليوم — «من قرأ سورة الكهف في يوم الجمعة أضاء له من النور ما بين الجمعتين». اضغط لفتح السورة مباشرة.',
          'Remember to recite Surah Al-Kahf this Friday — "Whoever reads Surah Al-Kahf on Friday will have a light shining for him between the two Fridays." Tap to open directly.',
          'آج جمعہ کے دن سورۃ الکہف کی تلاوت نہ بھولیں — سیدھا سورۃ کھولنے کے لیے ٹیپ کریں۔',
        ),
      );
    }
    return (
      id: surahMulkReminderId,
      page: surahMulkPage,
      surahId: surahMulkId,
      title: tr(
        'ورد الليلة: سورة الملك 🌙',
        'Nightly Reading: Surah Al-Mulk 🌙',
        'رات کا ورد: سورۃ الملک 🌙',
      ),
      body: tr(
        'المانعة المنجية قبل النوم — خصّص دقائق لتلاوة سورة الملك الليلة. اضغط لفتح السورة مباشرة.',
        'Recite Surah Al-Mulk tonight before sleep — the protector and intercessor. Tap to open Surah Al-Mulk directly.',
        'سونے سے پہلے سورۃ الملک کی تلاوت کے لیے چند منٹ نکالیں — سیدھا سورۃ کھولنے کے لیے ٹیپ کریں۔',
      ),
    );
  }

  /// Schedules or cancels the recurring nightly Surah Al-Mulk reminder.
  Future<bool> syncAlMulkReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    final content = _surahReminderContent(surahMulkId);
    try {
      if (!enabled) {
        final ok = await _channel.invokeMethod<bool>('cancelSurahReminder', {
          'id': content.id,
        });
        return ok ?? true;
      }
      final ok = await _channel.invokeMethod<bool>('scheduleSurahReminder', {
        'id': content.id,
        'title': content.title,
        'body': content.body,
        'hour': hour.clamp(0, 23),
        'minute': minute.clamp(0, 59),
        'targetPage': content.page,
        'surahId': content.surahId,
        'snooze30Label': _snooze30Label,
        'snooze60Label': _snooze60Label,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules or cancels the recurring Friday Surah Al-Kahf reminder.
  Future<bool> syncAlKahfReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    final content = _surahReminderContent(surahKahfId);
    try {
      if (!enabled) {
        final ok = await _channel.invokeMethod<bool>('cancelSurahReminder', {
          'id': content.id,
        });
        return ok ?? true;
      }
      final ok = await _channel.invokeMethod<bool>('scheduleSurahReminder', {
        'id': content.id,
        'title': content.title,
        'body': content.body,
        'hour': hour.clamp(0, 23),
        'minute': minute.clamp(0, 59),
        'weekday': fridayWeekday,
        'targetPage': content.page,
        'surahId': content.surahId,
        'snooze30Label': _snooze30Label,
        'snooze60Label': _snooze60Label,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules a one-shot snoozed Surah reminder [delayMinutes] from now.
  Future<bool> snoozeSurahReminder({
    required int surahId,
    int delayMinutes = 30,
  }) async {
    final content = _surahReminderContent(surahId);
    try {
      final ok = await _channel.invokeMethod<bool>('snoozeSurahReminder', {
        'id': content.id,
        'title': content.title,
        'body': content.body,
        'delayMinutes': delayMinutes.clamp(1, 360),
        'targetPage': content.page,
        'surahId': content.surahId,
        'snooze30Label': _snooze30Label,
        'snooze60Label': _snooze60Label,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Consumes a pending Surah notification tap captured on cold app launch.
  Future<({int page, int surahId})?> consumePendingNotificationPage() async {
    try {
      final res = await _channel.invokeMethod<dynamic>(
        'consumePendingNotificationPage',
      );
      if (res is Map && res['page'] is num) {
        final page = (res['page'] as num).toInt().clamp(1, 604);
        final surahId = res['surahId'] is num
            ? (res['surahId'] as num).toInt()
            : 0;
        return (page: page, surahId: surahId);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Opens the native OS Share Sheet to share plain [text] across other apps.
  Future<bool> shareText(String text) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {'text': text});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Writes [pngBytes] to a temporary `.png` file and opens the native OS
  /// Share Sheet to share the decorated Ayah image across other apps.
  Future<bool> shareImageBytes(Uint8List pngBytes, {String? caption}) async {
    try {
      final tmpDir = Directory.systemTemp;
      final filePath =
          '${tmpDir.path}/khatma_mushaf_ayah_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes, flush: true);
      final ok = await _channel.invokeMethod<bool>('shareImage', {
        'path': file.path,
        if (caption != null && caption.isNotEmpty) 'caption': caption,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Combines the rendered card [pngBytes] and the ordered [audioFilePaths]
  /// into a lightweight `.mp4` video with a subtle ambient light effect,
  /// and opens the native OS Share Sheet.
  Future<bool> createAndShareRecitationVideo({
    required Uint8List pngBytes,
    required List<String> audioFilePaths,
    String? caption,
    void Function(double progress)? onProgress,
  }) async {
    _activeVideoProgressCallback = onProgress;
    try {
      final tmpDir = Directory.systemTemp;
      final ts = DateTime.now().millisecondsSinceEpoch;
      final imgFile = File('${tmpDir.path}/khatma_mushaf_card_$ts.png');
      await imgFile.writeAsBytes(pngBytes, flush: true);

      final ok = await _channel
          .invokeMethod<bool>('createAndShareRecitationVideo', {
            'imagePath': imgFile.path,
            'audioPaths': audioFilePaths,
            if (caption != null && caption.isNotEmpty) 'caption': caption,
          });
      return ok ?? false;
    } catch (_) {
      return false;
    } finally {
      _activeVideoProgressCallback = null;
    }
  }

  /// Cancels an in-progress native recitation video export immediately.
  Future<void> cancelRecitationVideo() async {
    try {
      await _channel.invokeMethod<bool>('cancelRecitationVideo');
    } catch (_) {}
  }

  /// Opens the native OS photo picker (PHPicker on iOS / Photo Picker on Android)
  /// without requiring invasive full-gallery permissions, returning a local JPEG path
  /// or `null` if canceled.
  Future<String?> pickBackgroundImage() async {
    try {
      final path = await _channel.invokeMethod<String>('pickBackgroundImage');
      if (path == null || path.isEmpty) return null;
      return path;
    } catch (_) {
      return null;
    }
  }
}
