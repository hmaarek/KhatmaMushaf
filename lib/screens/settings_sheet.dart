import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/quran_audio_service.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';
import '../utils/mushaf_layout_utils.dart';
import '../widgets/tajweed_legend_sheet.dart';
import 'khatma_share_cards.dart';
import 'onboarding_screen.dart';

enum _SettingsSubPage {
  hub,
  displayAndScript,
  audioAndRecitation,
  readingAndHighlights,
  aboutAndShare,
}

class SettingsSheet extends StatefulWidget {
  final MushafController controller;

  const SettingsSheet({super.key, required this.controller});

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  _SettingsSubPage _page = _SettingsSubPage.hub;

  MushafController get controller => widget.controller;

  String _titleFor(_SettingsSubPage page) => switch (page) {
    _SettingsSubPage.hub => tr('الإعدادات', 'Settings', 'ترتیبات'),
    _SettingsSubPage.displayAndScript => tr(
      'المظهر والخط والتجويد',
      'Display, Script & Tajweed',
      'ظاہری شکل، خط اور تجوید',
    ),
    _SettingsSubPage.audioAndRecitation => tr(
      'الصوت والتلاوة',
      'Audio & Recitation',
      'آواز اور تلاوت',
    ),
    _SettingsSubPage.readingAndHighlights => tr(
      'التصفح وتمييز الآيات',
      'Reading & Highlights',
      'مطالعہ اور رنگ',
    ),
    _SettingsSubPage.aboutAndShare => tr(
      'عن التطبيق والمشاركة',
      'About & Share',
      'ایپ کے بارے میں اور شیئر',
    ),
  };

  IconData _iconFor(_SettingsSubPage page) => switch (page) {
    _SettingsSubPage.hub => Icons.settings_rounded,
    _SettingsSubPage.displayAndScript => Icons.auto_stories_rounded,
    _SettingsSubPage.audioAndRecitation => Icons.record_voice_over_rounded,
    _SettingsSubPage.readingAndHighlights => Icons.chrome_reader_mode_rounded,
    _SettingsSubPage.aboutAndShare => Icons.verified_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = controller.theme;
        final isHub = _page == _SettingsSubPage.hub;

        return Directionality(
          textDirection: L10n.dir,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.86,
            ),
            decoration: BoxDecoration(
              color: theme.pageBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: theme.pageOuterBorder, width: 1.4),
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
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Row(
                      children: [
                        if (!isHub)
                          IconButton(
                            tooltip: tr('رجوع', 'Back', 'واپس'),
                            icon: Icon(
                              Icons.arrow_back_ios_rounded,
                              size: 19,
                              color: theme.ornamentPrimary,
                            ),
                            onPressed: () =>
                                setState(() => _page = _SettingsSubPage.hub),
                          )
                        else
                          const SizedBox(width: 6),
                        Icon(
                          _iconFor(_page),
                          color: theme.ornamentPrimary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _titleFor(_page),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: theme.glyphColor,
                          ),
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
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: SingleChildScrollView(
                        key: ValueKey<_SettingsSubPage>(_page),
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                        child: switch (_page) {
                          _SettingsSubPage.hub => _buildHub(context, theme),
                          _SettingsSubPage.displayAndScript =>
                            _buildDisplayAndScriptPage(context, theme),
                          _SettingsSubPage.audioAndRecitation =>
                            _buildAudioAndRecitationPage(theme),
                          _SettingsSubPage.readingAndHighlights =>
                            _buildReadingAndHighlightsPage(context, theme),
                          _SettingsSubPage.aboutAndShare =>
                            _buildAboutAndSharePage(context, theme),
                        },
                      ),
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

  // -------------------- SETTINGS HUB --------------------

  Widget _buildHub(BuildContext context, MushafThemeData theme) {
    final scriptLabel = controller.isIndoPakScript
        ? tr('نستعليق', 'Indo-Pak', 'نستعلیق')
        : tr('رسم المدينة', 'Madinah Uthmani', 'عثمانی');
    final tajweedPart = controller.tajweedColorsEnabled
        ? ' • ${tr('التجويد الملون', 'Tajweed Colors', 'رنگین تجوید')}'
        : '';
    final largeFontPart = controller.largeFontMode
        ? ' • ${tr('الخط الكبير', 'Large Font', 'بڑا خط')}'
        : '';

    final scrollLabel = controller.verticalScroll
        ? tr('تمرير عمودي', 'Vertical scroll', 'عمودی اسکرول')
        : tr('قلب الصفحات', 'Side flip', 'صفحات پلٹنا');
    final colorItem =
        MushafController.savedHighlightPalette[controller.savedHighlightIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top-level App Language selector (always visible so users can switch languages immediately)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.language_rounded,
                    color: theme.ornamentPrimary,
                    size: 19,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    tr(
                      'لغة التطبيق • Language',
                      'App Language • اللغة',
                      'ایپ کی زبان • Language',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  for (final lang in [
                    (val: AppLanguage.arabic, label: 'العربية'),
                    (val: AppLanguage.english, label: 'English'),
                    (val: AppLanguage.urdu, label: 'اردو'),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3.5),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () => controller.setLanguage(lang.val),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 170),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: controller.language == lang.val
                                  ? theme.ornamentPrimary
                                  : theme.pageBackground,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: controller.language == lang.val
                                    ? theme.ornamentPrimary
                                    : theme.pageInnerBorder,
                                width: controller.language == lang.val
                                    ? 1.8
                                    : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (controller.language == lang.val) ...[
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    lang.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: controller.language == lang.val
                                          ? Colors.white
                                          : theme.glyphColor,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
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
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingsHubTile(
          icon: Icons.auto_stories_rounded,
          title: tr(
            'المظهر والخط والتجويد',
            'Display, Script & Tajweed',
            'ظاہری شکل، خط اور تجوید',
          ),
          subtitle:
              '$scriptLabel$tajweedPart$largeFontPart • ${tr(theme.arabicLabel, theme.name)}',
          theme: theme,
          onTap: () =>
              setState(() => _page = _SettingsSubPage.displayAndScript),
        ),
        const SizedBox(height: 10),
        _SettingsHubTile(
          icon: Icons.record_voice_over_rounded,
          title: tr('الصوت والتلاوة', 'Audio & Recitation', 'آواز اور تلاوت'),
          subtitle:
              '${controller.selectedReciter.shortDisplayName} (${tr('${L10n.n(QuranReciter.values.length)} قرّاء', '${QuranReciter.values.length} reciters', '${L10n.n(QuranReciter.values.length)} قراء')}) • ${controller.enableSingleTapWordPronunciation ? tr('نطق الكلمات مفعّل', 'Word audio on', 'لفظ کا تلفظ آن') : tr('نطق الكلمات متوقف', 'Word audio off', 'لفظ کا تلفظ آف')}',
          theme: theme,
          onTap: () =>
              setState(() => _page = _SettingsSubPage.audioAndRecitation),
        ),
        const SizedBox(height: 10),
        _SettingsHubTile(
          icon: Icons.chrome_reader_mode_rounded,
          title: tr(
            'التصفح والتذكيرات والتمييز',
            'Reading, Reminders & Highlights',
            'مطالعہ، یاد دہانیاں اور رنگ',
          ),
          subtitle:
              '$scrollLabel • ${tr('تذكير الملك والكهف', 'Al-Mulk & Al-Kahf reminders', 'الملک اور الکہف کی یاد دہانی')}',
          trailingDotColor: colorItem.color,
          theme: theme,
          onTap: () =>
              setState(() => _page = _SettingsSubPage.readingAndHighlights),
        ),
        const SizedBox(height: 10),
        _SettingsHubTile(
          icon: Icons.verified_rounded,
          title: tr(
            'عن التطبيق وتوثيق المصحف',
            'About & Mushaf Authenticity',
            'ایپ اور مصحف کی توثیق',
          ),
          subtitle: tr(
            'مصحف المدينة النبوية ١٤٤١هـ • مجاني وبدون إعلانات',
            'Reviewed 1441H Madinah Mushaf • Free & Ad-Free',
            'مستند مدینہ مصحف ١٤٤١ھ • مفت اور بغیر اشتہارات',
          ),
          theme: theme,
          onTap: () => setState(() => _page = _SettingsSubPage.aboutAndShare),
        ),
        const SizedBox(height: 18),
        // Quick Share & Rate bar right on the hub for convenience
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.ornamentPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => controller.shareApp(),
                icon: const Icon(Icons.ios_share_rounded, size: 19),
                label: Text(
                  tr('مشاركة التطبيق', 'Share This App', 'ایپ شیئر کریں'),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.ornamentPrimary,
                  backgroundColor: theme.ornamentPrimary.withValues(
                    alpha: 0.08,
                  ),
                  side: BorderSide(color: theme.ornamentPrimary, width: 1.4),
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () =>
                    showRateAppDialog(context, controller: controller),
                icon: const Icon(
                  Icons.star_rounded,
                  size: 20,
                  color: Color(0xFFD9A441),
                ),
                label: Text(
                  tr('تقييم التطبيق', 'Rate This App', 'ایپ کی درجہ بندی'),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------- SUB-PAGE 1: DISPLAY, SCRIPT & TAJWEED --------------------

  Widget _buildDisplayAndScriptPage(
    BuildContext context,
    MushafThemeData theme,
  ) {
    final currentScaleMode = controller.fontScaleMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mushaf Script
        _sectionHeader(
          icon: Icons.menu_book_rounded,
          title: tr('خط المصحف', 'Mushaf Script', 'رسم الخط'),
          theme: theme,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final scr in [
              (
                val: MushafScript.uthmani,
                label: tr('رسم المدينة', 'Madinah Uthmani', 'عثمانی رسم الخط'),
              ),
              (
                val: MushafScript.indoPak,
                label: tr('نستعلیق (برصغیر)', 'Indo-Pak', 'نستعلیق (برصغیر)'),
              ),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => controller.setMushafScript(scr.val),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: controller.mushafScript == scr.val
                            ? theme.ornamentPrimary.withValues(alpha: 0.16)
                            : theme.ornamentFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: controller.mushafScript == scr.val
                              ? theme.ornamentPrimary
                              : theme.pageInnerBorder,
                          width: controller.mushafScript == scr.val ? 2.0 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            controller.mushafScript == scr.val
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_off_rounded,
                            size: 18,
                            color: controller.mushafScript == scr.val
                                ? theme.ornamentPrimary
                                : theme.secondaryTextColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              scr.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.glyphColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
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

        const SizedBox(height: 12),
        // Full-Page Color-Coded Tajweed Mode + Legend
        Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          decoration: BoxDecoration(
            color: controller.tajweedColorsEnabled
                ? theme.ornamentPrimary.withValues(alpha: 0.11)
                : theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: controller.tajweedColorsEnabled
                  ? theme.ornamentPrimary
                  : theme.pageInnerBorder,
              width: controller.tajweedColorsEnabled ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.palette_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.tajweedColorsEnabled,
                onChanged: controller.setTajweedColorsEnabled,
                title: Text(
                  tr(
                    'مصحف التجويد الملون',
                    'Color-Coded Tajweed Mode',
                    'رنگین تجوید مصحف',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'تلوين حروف المصحف بالكامل وفق أحكام التجويد (رواية حفص) بالرسم العثماني',
                    'Color-code Tajweed rules across every page (Riwayat Hafs Uthmani script)',
                    'روایتِ حفص کے احکامِ تجوید کے مطابق پورے مصحف کے حروف کو رنگین دکھائیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.ornamentPrimary,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  onPressed: () =>
                      showTajweedLegendSheet(context, theme: theme),
                  icon: const Icon(Icons.info_outline_rounded, size: 16),
                  label: Text(
                    tr(
                      'عرض دليل ألوان التجويد',
                      'View Tajweed Color Legend',
                      'تجوید رنگوں کی فہرست دیکھیں',
                    ),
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

        const SizedBox(height: 18),
        // Page Theme
        _sectionHeader(
          icon: Icons.brightness_6_rounded,
          title: tr('مظهر الصفحة (الألوان)', 'Page Theme (Colors)', 'صفحے کا رنگ'),
          theme: theme,
        ),
        const SizedBox(height: 10),
        Row(
          children: MushafThemeData.all
              .map((themeOption) {
                final isSelected = themeOption.type == theme.type;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => controller.setTheme(themeOption.type),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: themeOption.pageBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? theme.ornamentPrimary
                                : theme.pageInnerBorder,
                            width: isSelected ? 2.2 : 1.0,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : themeOption.icon,
                                  size: 18,
                                  color: themeOption.ornamentPrimary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'أ ب ج',
                                  style: TextStyle(
                                    color: themeOption.glyphColor,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tr(themeOption.arabicLabel, themeOption.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: themeOption.glyphColor,
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              })
              .toList(growable: false),
        ),

        const SizedBox(height: 18),
        // Large-Font Accessibility Mode (Vision Impaired)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          decoration: BoxDecoration(
            color: controller.largeFontMode
                ? (theme.isDark
                      ? const Color(0xFF122233)
                      : const Color(0xFFE8F4FD))
                : theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: controller.largeFontMode
                  ? (theme.isDark
                        ? const Color(0xFF78C3F5)
                        : const Color(0xFF1D6E9E))
                  : theme.pageInnerBorder,
              width: controller.largeFontMode ? 1.7 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: const Color(0xFF1D6E9E),
                secondary: Icon(
                  Icons.accessibility_new_rounded,
                  color: controller.largeFontMode
                      ? (theme.isDark
                            ? const Color(0xFF78C3F5)
                            : const Color(0xFF1D6E9E))
                      : theme.ornamentPrimary,
                ),
                value: controller.largeFontMode,
                onChanged: controller.setLargeFontMode,
                title: Text(
                  tr(
                    'وضع الخط الكبير (لضعاف البصر)',
                    'Large-Font Mode (Vision Accessibility)',
                    'بڑے خط کا موڈ (کمزور بصارت کے لیے)',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'خط كبير جداً (٣–٤ كلمات في السطر) مع تظليل أزرق فاتح لكل آية وفواصل مزدوجة بين الصفحات',
                    'Very large font (3–4 words per line) with soft light-blue shaded ayah blocks and clean double-line page dividers',
                    'بہت بڑا خط (فی سطر ٣–٤ الفاظ)، ہر آیت پر ہلکا نیلا سایہ اور صفحات کے درمیان دوہری لکیر',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                    height: 1.38,
                  ),
                ),
              ),
              if (controller.largeFontMode) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final level in LargeFontSizeLevel.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                controller.setLargeFontSizeLevel(level),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: controller.largeFontSizeLevel == level
                                    ? const Color(0xFF1D6E9E)
                                    : theme.pageBackground,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: controller.largeFontSizeLevel == level
                                      ? const Color(0xFF1D6E9E)
                                      : theme.pageInnerBorder,
                                  width: controller.largeFontSizeLevel == level
                                      ? 1.6
                                      : 1.0,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    level.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          controller.largeFontSizeLevel == level
                                          ? Colors.white
                                          : theme.glyphColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    level.wordsHint,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          controller.largeFontSizeLevel == level
                                          ? Colors.white.withValues(alpha: 0.9)
                                          : theme.secondaryTextColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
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
              ],
            ],
          ),
        ),

        const SizedBox(height: 18),
        // Font Size & Zoom Mode
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              tr('حجم الخط وطريقة التكبير', 'Font Size & Zoom Mode'),
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.ornamentPrimary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                tr('١٥ سطراً', '15-line layout', '١٥ سطریں'),
                style: TextStyle(
                  color: theme.ornamentPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...MushafFontScaleMode.values.map((mode) {
          final isSelected = mode == currentScaleMode;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10.0),
            child: _FontScaleOptionCard(
              mode: mode,
              isSelected: isSelected,
              theme: theme,
              onTap: () => controller.setFontScaleMode(mode),
            ),
          );
        }),

        // Bold Font & Thin Page Border
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.format_bold_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.boldQuranFont,
                onChanged: controller.setBoldQuranFont,
                title: Text(
                  tr('خط المصحف عريض', 'Bold Mushaf font', 'مصحف کا موٹا خط'),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'جعل حروف المصحف أكثر سُمكاً ووضوحاً أثناء القراءة',
                    'Make Quranic calligraphy bolder for easier reading',
                    'آسان قراءت کے لیے قرآن کے حروف کو زیادہ موٹا بنائیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
              Divider(height: 1, color: theme.pageInnerBorder),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.crop_portrait_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.showPageBorder,
                onChanged: controller.setShowPageBorder,
                title: Text(
                  tr(
                    'إطار رفيع حول الصفحة',
                    'Thin border around page',
                    'صفحے کے گرد باریک حاشیہ',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'إظهار إطار مزخرف رفيع حول صفحات المصحف',
                    'Show a thin ornamental border around Mushaf pages',
                    'مصحف کے صفحات کے گرد باریک مزین حاشیہ دکھائیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
              if (MushafViewportLayout.supportsBigScreenFeatures(context)) ...[
                Divider(height: 1, color: theme.pageInnerBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_stories_rounded,
                            color: theme.ornamentPrimary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'عرض الوضع الأفقي (الأجهزة اللوحية والقابلة للطي)',
                                    'Landscape Layout (Tablets & Foldables)',
                                    'افقی منظر (ٹیبلٹ اور فولڈ ایبل)',
                                  ),
                                  style: TextStyle(
                                    color: theme.glyphColor,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tr(
                                    'اختر بين صفحتين متقابلتين كالمصحف المفتوح أو صفحة واحدة كبيرة',
                                    'Choose between two facing book pages or one big full-width page',
                                    'آمنے سامنے دو صفحات یا ایک بڑا صفحہ منتخب کریں',
                                  ),
                                  style: TextStyle(
                                    color: theme.secondaryTextColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () =>
                                  controller.setTwoPageSpreadOnLargeScreens(
                                    true,
                                  ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: controller.twoPageSpreadOnLargeScreens
                                      ? theme.ornamentPrimary
                                      : theme.pageBackground,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        controller.twoPageSpreadOnLargeScreens
                                        ? theme.ornamentPrimary
                                        : theme.pageInnerBorder,
                                    width:
                                        controller.twoPageSpreadOnLargeScreens
                                        ? 1.8
                                        : 1.0,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.menu_book_rounded,
                                      size: 20,
                                      color:
                                          controller.twoPageSpreadOnLargeScreens
                                          ? Colors.white
                                          : theme.ornamentPrimary,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      tr(
                                        'صفحتان متقابلتان',
                                        'Two Pages',
                                        'دو صفحات',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color:
                                            controller
                                                .twoPageSpreadOnLargeScreens
                                            ? Colors.white
                                            : theme.glyphColor,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () =>
                                  controller.setTwoPageSpreadOnLargeScreens(
                                    false,
                                  ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: !controller.twoPageSpreadOnLargeScreens
                                      ? theme.ornamentPrimary
                                      : theme.pageBackground,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        !controller.twoPageSpreadOnLargeScreens
                                        ? theme.ornamentPrimary
                                        : theme.pageInnerBorder,
                                    width:
                                        !controller.twoPageSpreadOnLargeScreens
                                        ? 1.8
                                        : 1.0,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.article_rounded,
                                      size: 20,
                                      color:
                                          !controller
                                              .twoPageSpreadOnLargeScreens
                                          ? Colors.white
                                          : theme.ornamentPrimary,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      tr(
                                        'صفحة واحدة كبيرة',
                                        'One Big Page',
                                        'ایک بڑا صفحہ',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color:
                                            !controller
                                                .twoPageSpreadOnLargeScreens
                                            ? Colors.white
                                            : theme.glyphColor,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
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
                Divider(height: 1, color: theme.pageInnerBorder),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: theme.ornamentPrimary,
                  secondary: Icon(
                    Icons.filter_vintage_rounded,
                    color: theme.ornamentPrimary,
                  ),
                  value: controller.ornateTabletBorderEnabled,
                  onChanged: controller.setOrnateTabletBorderEnabled,
                  title: Text(
                    tr(
                      'إطار المصحف المزخرف وشمسة الجزء (للشاشات الكبيرة)',
                      'Illuminated Mushaf Border & Juz Marker (Large Screens)',
                      'بڑی اسکرینوں کے لیے مزین حاشیہ اور پارہ نشان',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    tr(
                      'إظهار الزخرفة النباتية وشمسة بداية الجزء في الهامش الخارجي',
                      'Display traditional floral arabesque edges and outer-margin Juz Shamsah',
                      'روایتی پھولدار حاشیہ اور بیرونی کنارے پر پارے کا مزین نشان دکھائیں',
                    ),
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // -------------------- SUB-PAGE 2: AUDIO & RECITATION --------------------

  Widget _buildAudioAndRecitationPage(MushafThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                value: controller.enableSingleTapWordPronunciation,
                onChanged: controller.setEnableSingleTapWordPronunciation,
                title: Text(
                  tr(
                    'نطق الكلمة عند النقر المزدوج',
                    'Pronounce word on double-tap',
                    'ڈبل ٹیپ پر لفظ کا تلفظ',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'النقر مرتين على أي كلمة في المصحف ينطقها فوراً (واللمسة الواحدة تُظهر/تُخفي القوائم، والضغط المطوّل لخيارات الآية)',
                    'Double-tap any word to hear it immediately (single tap toggles menus; long-press opens ayah options)',
                    'کسی بھی لفظ پر دو بار ٹیپ کرنے سے فوراً تلفظ سنائی دے گا (ایک ٹیپ سے مینو کھلے/بند ہو گا)',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: theme.pageInnerBorder.withValues(alpha: 0.6),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: const Color(0xFF2B8A62),
                value: controller.autoPlayAyahAfterWord,
                onChanged: controller.setAutoPlayAyahAfterWord,
                title: Text(
                  tr(
                    'تلاوة الآية كاملة بعد نطق الكلمة',
                    'Auto-recite full ayah after word',
                    'لفظ کے بعد پوری آیت کی تلاوت',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'تشغيل تلاوة الآية الكاملة تلقائياً فور انتهاء نطق الكلمة (أو عند لمس رقم الآية ﴿١﴾)',
                    'Automatically play the full ayah after pronouncing a word (or tap the ayah number)',
                    'لفظ کے تلفظ کے فوراً بعد پوری آیت کی تلاوت چلائیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.headphones_rounded,
                    size: 19,
                    color: theme.ornamentPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr(
                      'اختر قارئ تلاوة الآية الكاملة (${L10n.n(QuranReciter.values.length)} قرّاء):',
                      'Choose Full Ayah Reciter (${QuranReciter.values.length} reciters):',
                      'قاری کا انتخاب (${L10n.n(QuranReciter.values.length)} قراء):',
                    ),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: QuranReciter.values
                    .map((reciter) {
                      final isSelected = controller.selectedReciter == reciter;
                      return ChoiceChip(
                        label: Text(
                          reciter.shortDisplayName,
                          style: TextStyle(
                            color: isSelected ? Colors.white : theme.glyphColor,
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: theme.ornamentPrimary,
                        backgroundColor: theme.pageBackground,
                        checkmarkColor: Colors.white,
                        side: BorderSide(
                          color: isSelected
                              ? theme.ornamentPrimary
                              : theme.pageInnerBorder,
                        ),
                        onSelected: (_) =>
                            controller.setSelectedReciter(reciter),
                      );
                    })
                    .toList(growable: false),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------- SUB-PAGE 3: READING, REMINDERS & HIGHLIGHTS --------------------

  String _formatReminderTime(int hour, int minute) {
    final isPm = hour >= 12;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mStr = minute.toString().padLeft(2, '0');
    final period = isPm
        ? tr('م', 'PM', 'شام')
        : tr('ص', 'AM', 'صبح');
    final raw = '$h12:$mStr';
    return '${L10n.isEn ? raw : ArabicUtils.toArabicDigits(raw)} $period';
  }

  Future<void> _pickReminderTime(
    BuildContext context, {
    required int initialHour,
    required int initialMinute,
    required Future<bool> Function(int hour, int minute) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );
    if (picked == null) return;
    await onPicked(picked.hour, picked.minute);
  }

  Widget _buildSurahReminderRow(
    BuildContext context,
    MushafThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool enabled,
    required int hour,
    required int minute,
    required int surahId,
    required int targetPage,
    required int defaultSnoozeMinutes,
    required Future<bool> Function(bool value) onToggle,
    required Future<bool> Function(int hour, int minute) onTimeChanged,
  }) {
    final timeText = _formatReminderTime(hour, minute);
    final snoozeLabel = defaultSnoozeMinutes >= 60
        ? tr('غفوة ساعة', 'Snooze 1h', '١ گھنٹہ مؤخر')
        : tr('غفوة ٣٠ د', 'Snooze 30m', '٣٠ منٹ مؤخر');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: theme.ornamentPrimary,
            secondary: Icon(icon, color: theme.ornamentPrimary),
            value: enabled,
            onChanged: (val) async {
              await onToggle(val);
            },
            title: Text(
              title,
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: TextStyle(
                color: theme.secondaryTextColor,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 40, top: 2),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickReminderTime(
                    context,
                    initialHour: hour,
                    initialMinute: minute,
                    onPicked: onTimeChanged,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.pageBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: enabled
                            ? theme.ornamentPrimary
                            : theme.pageInnerBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: theme.ornamentPrimary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          timeText,
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: theme.secondaryTextColor,
                        ),
                      ],
                    ),
                  ),
                ),
                if (enabled)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      await controller.snoozeSurahReminder(
                        surahId,
                        delayMinutes: defaultSnoozeMinutes,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: theme.hudSurface,
                            content: Directionality(
                              textDirection: L10n.dir,
                              child: Text(
                                defaultSnoozeMinutes >= 60
                                    ? tr(
                                        'تمت جدولة الغفوة بعد ساعة واحدة',
                                        'Reminder snoozed for 1 hour',
                                        'یاد دہانی ١ گھنٹے کے لیے مؤخر کر دی گئی',
                                      )
                                    : tr(
                                        'تمت جدولة الغفوة بعد ٣٠ دقيقة',
                                        'Reminder snoozed for 30 minutes',
                                        'یاد دہانی ٣٠ منٹ کے لیے مؤخر کر دی گئی',
                                      ),
                                style: TextStyle(color: theme.hudText),
                              ),
                            ),
                          ),
                        );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.ornamentPrimary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: theme.ornamentPrimary.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.snooze_rounded,
                            size: 15,
                            color: theme.ornamentPrimary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            snoozeLabel,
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
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    Navigator.of(context).pop();
                    controller.goToPage(targetPage);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.pageBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.pageInnerBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 14,
                          color: theme.secondaryTextColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          tr('فتح السورة', 'Open', 'کھولیں'),
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 12,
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
        ],
      ),
    );
  }

  Widget _buildReadingAndHighlightsPage(
    BuildContext context,
    MushafThemeData theme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(
          icon: Icons.notifications_active_outlined,
          title: tr(
            'تذكيرات السور المأثورة',
            'Specific Surah Reminders',
            'مخصوص سورتوں کی یاد دہانیاں',
          ),
          theme: theme,
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSurahReminderRow(
                context,
                theme,
                icon: Icons.bedtime_outlined,
                title: tr(
                  'تذكير سورة الملك كل ليلة',
                  'Nightly Surah Al-Mulk',
                  'روزانہ رات سورۃ الملک',
                ),
                subtitle: tr(
                  'تذكير يومي ليلي بوقت اختياري — الضغط يفتح سورة الملك مباشرة',
                  'Every night at your chosen time — tapping opens Surah Al-Mulk directly',
                  'ہر رات منتخب وقت پر — ٹیپ کرنے سے سورۃ الملک کھلتی ہے',
                ),
                enabled: controller.alMulkReminderEnabled,
                hour: controller.alMulkReminderHour,
                minute: controller.alMulkReminderMinute,
                surahId: 67,
                targetPage: 562,
                defaultSnoozeMinutes: 30,
                onToggle: (val) => controller.setAlMulkReminder(enabled: val),
                onTimeChanged: (h, m) => controller.setAlMulkReminder(
                  enabled: true,
                  hour: h,
                  minute: m,
                ),
              ),
              Divider(height: 1, color: theme.pageInnerBorder),
              _buildSurahReminderRow(
                context,
                theme,
                icon: Icons.wb_twilight_rounded,
                title: tr(
                  'تذكير سورة الكهف يوم الجمعة',
                  'Friday Surah Al-Kahf',
                  'جمعہ کو سورۃ الکہف',
                ),
                subtitle: tr(
                  'كل جمعة بعد وقت الشروق (قابل للتعديل) — الضغط يفتح سورة الكهف مباشرة',
                  'Every Friday after Shurooq (customizable) — tapping opens Surah Al-Kahf directly',
                  'ہر جمعہ طلوعِ آفتاب کے بعد — ٹیپ کرنے سے سورۃ الکہف کھلتی ہے',
                ),
                enabled: controller.alKahfReminderEnabled,
                hour: controller.alKahfReminderHour,
                minute: controller.alKahfReminderMinute,
                surahId: 18,
                targetPage: 293,
                defaultSnoozeMinutes: 60,
                onToggle: (val) => controller.setAlKahfReminder(enabled: val),
                onTimeChanged: (h, m) => controller.setAlKahfReminder(
                  enabled: true,
                  hour: h,
                  minute: m,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 8),
                child: Text(
                  tr(
                    'يمكنك أيضاً اختيار الغفوة (٣٠ دقيقة أو ساعة) مباشرة من الإشعار نفسه.',
                    'You can also snooze (30 min or 1 hr) directly from the notification banner.',
                    'آپ نوٹیفکیشن سے بھی براہِ راست ٣٠ منٹ یا ١ گھنٹے کی غفوت منتخب کر سکتے ہیں۔',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _sectionHeader(
          icon: Icons.chrome_reader_mode_outlined,
          title: tr('خيارات التصفح والقراءة', 'Reading Preferences', 'مطالعہ کی ترتیبات'),
          theme: theme,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.swap_vert_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.verticalScroll,
                onChanged: controller.setVerticalScroll,
                title: Text(
                  tr(
                    'التمرير العمودي للصفحات',
                    'Vertical page scrolling',
                    'صفحات کی عمودی اسکرولنگ',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'تمرير عمودي سلس بدلاً من قلب الصفحات جانبياً',
                    'Smooth vertical scrolling instead of flipping pages sideways',
                    'صفحات پلٹنے کے بجائے ہموار عمودی اسکرولنگ',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
              Divider(height: 1, color: theme.pageInnerBorder),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.screen_rotation_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.allowLandscape,
                onChanged: controller.setAllowLandscape,
                title: Text(
                  tr(
                    'العرض الأفقي عند تدوير الهاتف',
                    'Landscape view when rotated',
                    'فون گھمانے پر افقی منظر',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'عرض الصفحة بكامل عرض الشاشة عند إمالة الهاتف',
                    'Show the page across the full screen width when the phone is turned sideways',
                    'فون کو ترچھا کرنے پر صفحہ پوری چوڑائی میں دکھائیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
              Divider(height: 1, color: theme.pageInnerBorder),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: theme.ornamentPrimary,
                secondary: Icon(
                  Icons.wb_incandescent_rounded,
                  color: theme.ornamentPrimary,
                ),
                value: controller.keepScreenAwake,
                onChanged: controller.setKeepScreenAwake,
                title: Text(
                  tr(
                    'إبقاء الشاشة مضاءة أثناء القراءة',
                    'Keep screen awake while reading',
                    'تلاوت کے دوران اسکرین روشن رکھیں',
                  ),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  tr(
                    'منع قفل الشاشة التلقائي أثناء تصفح المصحف',
                    'Prevent auto-lock while reading the Mushaf',
                    'مصحف پڑھتے وقت اسکرین کو خودکار بند ہونے سے روکیں',
                  ),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _sectionHeader(
          icon: Icons.palette_outlined,
          title: tr(
            'لون تمييز الآيات المحفوظة الجديدة',
            'Highlight Color for New Saved Ayahs',
            'نئی محفوظ آیات کا رنگ',
          ),
          theme: theme,
        ),
        const SizedBox(height: 4),
        Text(
          tr(
            'يُطبّق اللون المختار على الآيات التي تحفظها من الآن فصاعداً، مع احتفاظ كل آية محفوظة سابقاً بلونها الأصلي.',
            'Applies to newly saved ayahs only — every previously saved ayah keeps the exact color it was saved with.',
            'منتخب رنگ صرف نئی محفوظ کردہ آیات پر لاگو ہوگا، پہلے سے محفوظ ہر آیت اپنا اصل رنگ برقرار رکھے گی۔',
          ),
          style: TextStyle(
            color: theme.secondaryTextColor,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: List.generate(
                  MushafController.savedHighlightPalette.length,
                  (idx) {
                    final item = MushafController.savedHighlightPalette[idx];
                    final isSel = controller.savedHighlightIndex == idx;
                    return GestureDetector(
                      onTap: () => controller.setSavedHighlightIndex(idx),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: item.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSel
                                    ? theme.glyphColor
                                    : Colors.white.withValues(alpha: 0.7),
                                width: isSel ? 2.6 : 1.4,
                              ),
                            ),
                            child: isSel
                                ? const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr(item.ar, item.en),
                            style: TextStyle(
                              color: isSel
                                  ? theme.glyphColor
                                  : theme.secondaryTextColor,
                              fontSize: 11,
                              fontWeight: isSel
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: controller.savedAyahHighlightColor.withValues(
                    alpha: 0.28,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  tr(
                    'معاينة: هكذا سيظهر تمييز الآية المحفوظة الجديدة في الصفحة',
                    'Preview: How a newly saved ayah will be highlighted',
                    'پیش نظارہ: نئی محفوظ آیت صفحے پر اس رنگ میں نمایاں ہوگی',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------- SUB-PAGE 4: ABOUT & AUTHENTICITY --------------------

  Widget _buildAboutAndSharePage(BuildContext context, MushafThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Main About Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.ornamentPrimary.withValues(alpha: 0.55),
              width: 1.3,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: theme.ornamentPrimary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.ornamentPrimary.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: theme.ornamentPrimary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            'مصحف الختمة — القرآن الكريم',
                            'Khatma Mushaf — The Holy Quran',
                            'مصحف الختمة — قرآنِ کریم',
                          ),
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr(
                            'مجاني ١٠٠٪ • بدون إعلانات • يعمل بدون إنترنت',
                            '100% Free • Zero Ads • Works Offline',
                            '١٠٠٪ مفت • بغیر اشتہارات • مکمل آف لائن',
                          ),
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'رفيقك اليومي لتلاوة القرآن الكريم ومتابعة الختمة بحساب دقيق لمعدل القراءة والأجزاء والثواب، مع نطق الكلمات وتلاوة الآيات والإعراب وأحكام التجويد ومشاركة الآيات بتصاميم نقية.',
                  'Your daily companion for reciting the Holy Quran and tracking your Khatma with accurate Juz pace and progress analytics — complete with word pronunciation, recitation, offline I\'rab, Tajweed rules, and clean verse sharing.',
                  'قرآن کریم کی روزانہ تلاوت اور ختمِ قرآن کی درست پیمائش کے لیے آپ کا ساتھی — الفاظ کا تلفظ، تلاوت، آف لائن اعراب، احکامِ تجوید اور خوبصورت آیات شیئرنگ کے ساتھ۔',
                ),
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 13.5,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Quran Text Authenticity & Verification Card
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFF2B8A62).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF2B8A62).withValues(alpha: 0.55),
              width: 1.3,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.verified_user_rounded,
                    color: Color(0xFF2B8A62),
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(
                        'توثيق وسلامة النص القرآني',
                        'Quranic Text Authenticity & Verification',
                        'قرآنی متن کی صحت اور توثیق',
                      ),
                      style: const TextStyle(
                        color: Color(0xFF2B8A62),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  'يعتمد التطبيق في جميع صفحات المصحف (٦٠٤ صفحات، ١٥ سطراً) على النسخة الرقمية المعتمدة والمُراجعة بدقة من مصحف المدينة النبوية (إصدار ١٤٤١هـ) الصادر عن مجمع الملك فهد لطباعة المصحف الشريف بالمدينة المنورة، برواية حفص عن عاصم.\n\nكما يعتمد التطبيق على بيانات مُدقَّقة لخط النستعليق، وإعراب الكلمات المعتمد من مركز تفسير للدراسات القرآنية، وعلامات أحكام التجويد لرواية حفص.',
                  'Every page of this Mushaf (604 pages, authentic 15-line layout) is rendered from the fully reviewed 1441H Madinah Mushaf digital edition published by the King Fahd Glorious Quran Printing Complex in Madinah (Riwayat Hafs \'an Asim).\n\nThe app also includes verified Indo-Pak script, scholarly word-by-word Arabic I\'rab from Markaz Tafseer, and Riwayat Hafs Tajweed annotations.',
                  'اس ایپ کے تمام ٦٠٤ صفحات (مستند ١٥ سطری ترتیب) شاہ فہد کمپلیکس برائے طباعتِ مصحفِ شریف، مدینہ منورہ کے شائع کردہ اور مکمل طور پر نظرِ ثانی شدہ ١٤٤١ھ مدینہ مصحف (روایتِ حفص عن عاصم) پر مبنی ہیں۔\n\nمزید برآں مستند نستعلیق رسم الخط، مرکز تفسیر کا اعراب القرآن اور روایتِ حفص کے احکامِ تجوید بھی شامل ہیں۔',
                ),
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 13,
                  height: 1.65,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Share & Rate Row
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.ornamentPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => controller.shareApp(),
                icon: const Icon(Icons.ios_share_rounded, size: 19),
                label: Text(
                  tr('مشاركة التطبيق', 'Share This App', 'ایپ شیئر کریں'),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.ornamentPrimary,
                  backgroundColor: theme.ornamentPrimary.withValues(
                    alpha: 0.08,
                  ),
                  side: BorderSide(color: theme.ornamentPrimary, width: 1.4),
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () =>
                    showRateAppDialog(context, controller: controller),
                icon: const Icon(
                  Icons.star_rounded,
                  size: 20,
                  color: Color(0xFFD9A441),
                ),
                label: Text(
                  tr('تقييم التطبيق', 'Rate This App', 'ایپ کی درجہ بندی'),
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),
        // Built-in Welcome Introduction (always up-to-date, offline)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.secondaryTextColor,
            backgroundColor: theme.ornamentFill,
            side: BorderSide(color: theme.pageInnerBorder, width: 1.2),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () {
            Navigator.of(context).pop();
            showOnboardingIntro(context, controller: controller);
          },
          icon: Icon(
            Icons.auto_stories_rounded,
            size: 20,
            color: theme.ornamentPrimary,
          ),
          label: Text(
            tr(
              'عرض المقدمة التعريفية للتطبيق',
              'View App Welcome Introduction',
              'ایپ کا تعارفی پیغام دوبارہ دیکھیں',
            ),
            style: TextStyle(
              color: theme.glyphColor,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        const SizedBox(height: 14),
        Text(
          tr(
            'تطوير: AlQalam Software • صدقة جارية ونسألكم الدعاء',
            'Developed by AlQalam Software • Remember us in your prayers',
            'تیار کردہ: AlQalam Software • دعاؤں میں یاد رکھیں',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.secondaryTextColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required MushafThemeData theme,
  }) {
    return Row(
      children: [
        Icon(icon, color: theme.ornamentPrimary, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: theme.glyphColor,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final MushafThemeData theme;
  final VoidCallback onTap;
  final Color? trailingDotColor;

  const _SettingsHubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
    required this.onTap,
    this.trailingDotColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: theme.ornamentFill,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: theme.pageInnerBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.ornamentPrimary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.ornamentPrimary.withValues(alpha: 0.45),
                ),
              ),
              child: Icon(icon, color: theme.ornamentPrimary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (trailingDotColor != null) ...[
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: trailingDotColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.glyphColor.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: theme.secondaryTextColor,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

class _FontScaleOptionCard extends StatelessWidget {
  final MushafFontScaleMode mode;
  final bool isSelected;
  final MushafThemeData theme;
  final VoidCallback onTap;

  const _FontScaleOptionCard({
    required this.mode,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.ornamentPrimary.withValues(alpha: 0.14)
              : theme.ornamentFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? theme.ornamentPrimary : theme.pageInnerBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.ornamentPrimary
                    : theme.pageBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? theme.ornamentPrimary
                      : theme.pageInnerBorder,
                ),
              ),
              child: Icon(
                mode.icon,
                color: isSelected ? Colors.white : theme.ornamentPrimary,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          mode.title,
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.pageBackground,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: theme.pageInnerBorder),
                        ),
                        child: Text(
                          mode.badge,
                          style: TextStyle(
                            color: theme.ornamentPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    mode.subtitle,
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected
                  ? theme.ornamentPrimary
                  : theme.secondaryTextColor.withValues(alpha: 0.5),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
