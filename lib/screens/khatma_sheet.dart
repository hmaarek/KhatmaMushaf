import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../models/khatma_models.dart';
import '../models/mushaf_models.dart';
import '../state/mushaf_controller.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';
import '../utils/mushaf_date_utils.dart';
import 'khatma_share_cards.dart';

/// Shows the app startup dialog asking the user whether to:
/// 1. Continue the last active Khatma (if one is active),
/// 2. Start a new Khatma (or import one started on another device / real Mushaf), or
/// 3. Do free reading.
Future<void> showStartupKhatmaPromptDialog(
  BuildContext context, {
  required MushafController controller,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => _StartupKhatmaPromptDialog(
      controller: controller,
      parentContext: context,
    ),
  );
}

/// Shows the configuration dialog to start a new Khatma (defaults to Surah 1, Ayah 1,
/// and Today's date, while clearly indicating that the user can choose a past start date
/// and another verse if continuing a Khatma from a physical Mushaf or another device).
Future<KhatmaRecord?> showStartNewKhatmaDialog(
  BuildContext context, {
  required MushafController controller,
}) async {
  return showDialog<KhatmaRecord>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => _StartNewKhatmaDialog(controller: controller),
  );
}

/// Shows a dialog allowing the user to rename any active or completed Khatma.
Future<KhatmaRecord?> showRenameKhatmaDialog(
  BuildContext context, {
  required MushafController controller,
  required KhatmaRecord khatma,
}) async {
  return showDialog<KhatmaRecord>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) =>
        _RenameKhatmaDialog(controller: controller, khatma: khatma),
  );
}

/// Opens the celebratory Full Khatma Report modal dialog/sheet.
Future<void> showKhatmaReportModal(
  BuildContext context, {
  required MushafController controller,
  required KhatmaRecord khatma,
  bool isJustCompletedCelebration = false,
}) async {
  final report = controller.generateKhatmaReport(khatma);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _KhatmaReportSheet(
      controller: controller,
      khatma: khatma,
      report: report,
      isCelebration: isJustCompletedCelebration,
    ),
  );
}

class KhatmaSheet extends StatefulWidget {
  final MushafController controller;

  const KhatmaSheet({super.key, required this.controller});

  @override
  State<KhatmaSheet> createState() => _KhatmaSheetState();
}

class _KhatmaSheetState extends State<KhatmaSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final theme = widget.controller.theme;
        final openKhatmas = widget.controller.activeKhatmas;
        final activeKhatma = widget.controller.activeKhatma;
        final completedList = widget.controller.completedKhatmas;

        return Directionality(
          textDirection: L10n.dir,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.88,
            decoration: BoxDecoration(
              color: theme.pageBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: theme.pageOuterBorder, width: 1.4),
            ),
            child: Column(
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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            color: theme.ornamentPrimary,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            tr('متابعة الختمة القرآنية', 'Khatma Tracker'),
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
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
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: theme.ornamentFill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.pageInnerBorder),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      color: theme.ornamentPrimary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: theme.glyphColor,
                    labelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                    tabs: [
                      Tab(
                        text: openKhatmas.length >= 2
                            ? tr(
                                'الختمات المفتوحة (${ArabicUtils.toArabicDigits(openKhatmas.length)})',
                                'Open Khatmas (${openKhatmas.length})',
                                'جاری ختمے (${ArabicUtils.toArabicDigits(openKhatmas.length)})',
                              )
                            : tr(
                                'الختمة الحالية',
                                'Current Khatma',
                                'موجودہ ختمہ',
                              ),
                      ),
                      Tab(
                        text: tr(
                          'الختمات المكتملة (${ArabicUtils.toArabicDigits(completedList.length)})',
                          'Completed (${completedList.length})',
                          'مکمل ختمے (${ArabicUtils.toArabicDigits(completedList.length)})',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      activeKhatma == null
                          ? _buildNoActiveKhatmaView(context, theme)
                          : _buildActiveKhatmaView(
                              context,
                              activeKhatma,
                              openKhatmas,
                              theme,
                            ),
                      _buildCompletedKhatmasTab(context, completedList, theme),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNoActiveKhatmaView(BuildContext context, MushafThemeData theme) {
    final nextSerial = widget.controller.khatmas.isEmpty
        ? 1
        : widget.controller.khatmas
                  .map((k) => k.serialNumber)
                  .reduce((a, b) => a > b ? a : b) +
              1;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.all(22.0),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.pageOuterBorder, width: 1.4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: theme.ornamentPrimary, width: 1.6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/images/intro_cover.jpg',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr(
                  'ابدأ الختمة رقم ${ArabicUtils.toArabicDigits(nextSerial)}',
                  'Start Khatma #$nextSerial',
                ),
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'يمكنك بدء ختمة جديدة من أول المصحف (سورة الفاتحة آية ١) بتاريخ اليوم، أو استكمال ختمة بدأتها في مصحفك الورقي أو على جهاز آخر عبر تحديد تاريخ بدئها في الماضي والآية التي وصلت إليها.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.secondaryTextColor,
                  fontSize: 13.5,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.ornamentPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final created = await showStartNewKhatmaDialog(
                      context,
                      controller: widget.controller,
                    );
                    if (!context.mounted || created == null) return;
                    Navigator.of(context).pop();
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
                                'بدأت ${created.displayTitle} على بركة الله!',
                                '${created.displayTitle} started!',
                              ),
                              style: TextStyle(color: theme.hudText),
                            ),
                          ),
                        ),
                      );
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 22),
                  label: Text(
                    tr(
                      'بدء الختمة رقم ${ArabicUtils.toArabicDigits(nextSerial)} الآن',
                      'Start Khatma #$nextSerial Now',
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveKhatmaView(
    BuildContext context,
    KhatmaRecord khatma,
    List<KhatmaRecord> openKhatmas,
    MushafThemeData theme,
  ) {
    final mark = khatma.currentMark;
    final prevMark = khatma.previousMark;
    final percent = (khatma.progressRatio * 100).clamp(0.0, 100.0);
    final liveReport = widget.controller.generateKhatmaReport(khatma);
    final hasMultipleOpen = openKhatmas.length >= 2;
    final currentSlot = widget.controller.openSlotNumberFor(khatma.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        // 0. Open Khatmas List (with Add New Khatma & quick selection / rename)
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.pageInnerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.layers_rounded,
                        size: 18,
                        color: Color(0xFF2B8A62),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr(
                          'الختمات المفتوحة (${ArabicUtils.toArabicDigits(openKhatmas.length)})',
                          'Open Khatmas (${openKhatmas.length})',
                          'جاری ختمے (${ArabicUtils.toArabicDigits(openKhatmas.length)})',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF2B8A62),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () async {
                      final created = await showStartNewKhatmaDialog(
                        context,
                        controller: widget.controller,
                      );
                      if (!context.mounted || created == null) return;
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
                                  'بدأت ${created.displayTitle} على بركة الله!',
                                  '${created.displayTitle} started!',
                                  '${created.displayTitle} شروع ہو گیا!',
                                ),
                                style: TextStyle(color: theme.hudText),
                              ),
                            ),
                          ),
                        );
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      tr('ختمة جديدة', 'New Khatma', 'نیا ختمہ'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < openKhatmas.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final item = openKhatmas[i];
                    final slot = i + 1;
                    final isSelected = item.id == khatma.id;
                    final itemMark = item.currentMark;
                    final itemPct = (item.progressRatio * 100).clamp(
                      0.0,
                      100.0,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        widget.controller.selectActiveKhatma(item.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF2B8A62).withValues(alpha: 0.13)
                              : theme.pageBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF2B8A62)
                                : theme.pageInnerBorder,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (hasMultipleOpen) ...[
                              Container(
                                width: 25,
                                height: 25,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF1F7A53),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  L10n.n(slot),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ] else ...[
                              const Icon(
                                Icons.flag_rounded,
                                size: 18,
                                color: Color(0xFF2B8A62),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          item.displayTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: theme.glyphColor,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (isSelected && hasMultipleOpen) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2B8A62),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            tr('النشطة', 'Active', 'فعال'),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    itemMark != null
                                        ? tr(
                                            'سورة ${itemMark.surahNameArabic} • ص ${ArabicUtils.toArabicDigits(itemMark.pageNumber)} • ${ArabicUtils.toArabicDigits(itemPct.toStringAsFixed(0))}٪',
                                            'Surah ${itemMark.surahNameArabic} • p. ${itemMark.pageNumber} • ${itemPct.toStringAsFixed(0)}%',
                                            'سورۃ ${itemMark.surahNameArabic} • ص ${ArabicUtils.toArabicDigits(itemMark.pageNumber)} • ${ArabicUtils.toArabicDigits(itemPct.toStringAsFixed(0))}٪',
                                          )
                                        : tr(
                                            'البداية (ص ١) • ٠٪',
                                            'Start (p. 1) • 0%',
                                            'آغاز (ص ١) • ٠٪',
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: theme.secondaryTextColor,
                                      fontSize: 11.5,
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
                              onPressed: () => showRenameKhatmaDialog(
                                context,
                                controller: widget.controller,
                                khatma: item,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: tr(
                                'الانتقال للعلامة',
                                'Jump to Mark',
                                'نشان پر جائیں',
                              ),
                              icon: const Icon(
                                Icons.menu_book_rounded,
                                size: 18,
                                color: Color(0xFF2B8A62),
                              ),
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.controller.selectActiveKhatma(
                                  item.id,
                                  jumpToMark: true,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),

        // 1. Active Khatma Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.ornamentFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.ornamentPrimary, width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (hasMultipleOpen && currentSlot != null)
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: Color(0xFF1F7A53),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              L10n.n(currentSlot),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: theme.ornamentPrimary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '#${ArabicUtils.toArabicDigits(khatma.serialNumber)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            khatma.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: tr(
                            'إعادة تسمية الختمة',
                            'Rename Khatma',
                            'ختمہ کا نام تبدیل کریں',
                          ),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: theme.ornamentPrimary,
                            size: 18,
                          ),
                          onPressed: () => showRenameKhatmaDialog(
                            context,
                            controller: widget.controller,
                            khatma: khatma,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        '${ArabicUtils.toArabicDigits(percent.toStringAsFixed(1))}٪',
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 2),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: tr('حذف هذه الختمة', 'Delete this Khatma'),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: theme.bookmarkRibbon,
                          size: 20,
                        ),
                        onPressed: () =>
                            _confirmAndDeleteKhatma(context, khatma),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Start Date & Estimated Finish Date (Hijri above Gregorian, dd-MonthName-Year, no time)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.pageBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.pageInnerBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('تاريخ البدء', 'Start Date', 'تاریخِ آغاز'),
                            style: TextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            MushafDateUtils.formatHijri(khatma.startedAt),
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            MushafDateUtils.formatGregorian(khatma.startedAt),
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.pageBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.pageInnerBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(
                              'التاريخ المتوقع للختم',
                              'Est. Finish Date',
                              'متوقع تاریخِ تکمیل',
                            ),
                            style: TextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (liveReport.estimatedCompletionDate != null) ...[
                            Text(
                              MushafDateUtils.formatHijri(
                                liveReport.estimatedCompletionDate!,
                              ),
                              style: const TextStyle(
                                color: Color(0xFF2B8A62),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              MushafDateUtils.formatGregorian(
                                liveReport.estimatedCompletionDate!,
                              ),
                              style: TextStyle(
                                color: theme.glyphColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ] else
                            Text(
                              tr(
                                'حدد علامة لحساب الموعد',
                                'Mark progress to estimate',
                                'اندازے کے لیے نشان لگائیں',
                              ),
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _DecoratedGreenProgressBar(
                progress: khatma.progressRatio.clamp(0.02, 1.0),
                theme: theme,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _MiniStatBox(
                    label: tr('الآيات المقروءة', 'Ayahs Read'),
                    value:
                        '${ArabicUtils.toArabicDigits(khatma.reachedAyahsCount)} / ٦٢٣٦',
                    theme: theme,
                  ),
                  const SizedBox(width: 8),
                  _MiniStatBox(
                    label: tr('الصفحة الحالية', 'Current Page'),
                    value:
                        '${ArabicUtils.toArabicDigits(khatma.reachedPageNumber)} / ٦٠٤',
                    theme: theme,
                  ),
                  const SizedBox(width: 8),
                  _MiniStatBox(
                    label: tr('الجزء الحالي', 'Current Juz'),
                    value:
                        '${ArabicUtils.toArabicDigits(khatma.reachedJuzNumber)} / ٣٠',
                    theme: theme,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Daily Juz Pace (معدل القراءة بالأجزاء يومياً)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: theme.ornamentPrimary.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.ornamentPrimary.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.speed_rounded,
                            color: theme.ornamentPrimary,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              tr(
                                'معدل القراءة اليومي:',
                                'Daily Juz Pace:',
                                'روزانہ تلاوت کی رفتار:',
                              ),
                              style: TextStyle(
                                color: theme.glyphColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        liveReport.averageJuzPerDay > 0
                            ? () {
                                final pagesStr =
                                    (liveReport.averagePagesPerDay -
                                                liveReport.averagePagesPerDay
                                                    .round())
                                            .abs() <
                                        0.05
                                    ? liveReport.averagePagesPerDay
                                          .round()
                                          .toString()
                                    : liveReport.averagePagesPerDay
                                          .toStringAsFixed(1);
                                final juzStr = liveReport.averageJuzPerDay
                                    .toStringAsFixed(2);
                                return tr(
                                  '${ArabicUtils.toArabicDigits(juzStr)} جزء • ${ArabicUtils.toArabicDigits(pagesStr)} ص / يوم',
                                  '$juzStr Juz • $pagesStr p / day',
                                  '${ArabicUtils.toArabicDigits(juzStr)} پارے • ${ArabicUtils.toArabicDigits(pagesStr)} ص / دن',
                                );
                              }()
                            : tr('—', '—', '—'),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Estimated Thawab (Hasanat = Letters Read × 10)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B8A62).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF2B8A62).withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFF2B8A62),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              tr(
                                'الثواب التقديري (١٠ حسنات/حرف):',
                                'Est. Thawab (10/letter):',
                                'متوقع ثواب (١٠ نیکیاں/حرف):',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.glyphColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          tr(
                            '${_formatGroupedNumber(liveReport.estimatedHasanat)} حسنة',
                            '${_formatGroupedNumber(liveReport.estimatedHasanat)} Hasanat',
                            '${_formatGroupedNumber(liveReport.estimatedHasanat)} نیکیاں',
                          ),
                          style: const TextStyle(
                            color: Color(0xFF2B8A62),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (_formatApproxHasanatWords(
                          liveReport.estimatedHasanat,
                        ).isNotEmpty)
                          Text(
                            _formatApproxHasanatWords(
                              liveReport.estimatedHasanat,
                            ),
                            style: TextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Current Khatma Mark & Rollback Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.pageBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.pageInnerBorder, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.flag_rounded,
                    color: theme.ornamentPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr('الموضع الحالي في الختمة', 'Current Khatma Position'),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (mark == null)
                Text(
                  'لم يتم وضع علامة بعد (البداية: سورة الفاتحة ص ١).\nاضغط مطولاً على أي آية أثناء القراءة واختر "تحديد كعلامة الختمة".',
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 13,
                    height: 1.5,
                  ),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.ornamentFill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.pageInnerBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'سورة ${mark.surahNameArabic} • الآية ${ArabicUtils.toArabicDigits(mark.ayahNumber)}',
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'ص ${ArabicUtils.toArabicDigits(mark.pageNumber)} • جزء ${ArabicUtils.toArabicDigits(mark.juzNumber)}',
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr(
                          'تاريخ التسجيل:',
                          'Recorded Date:',
                          'تاریخِ اندراج:',
                        ),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDateTimeArabic(mark.recordedAt),
                        style: TextStyle(
                          color: theme.secondaryTextColor,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (prevMark != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'الموضع السابق المحفوظ: سورة ${prevMark.surahNameArabic} آية ${ArabicUtils.toArabicDigits(prevMark.ayahNumber)} (ص ${ArabicUtils.toArabicDigits(prevMark.pageNumber)})',
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.ornamentPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.controller.goToPage(
                          mark?.pageNumber ?? 1,
                          highlightVerseKey: mark?.verseKey ?? '1:1',
                        );
                      },
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: Text(
                        mark == null
                            ? tr(
                                'الذهاب لبداية الختمة',
                                'Go to Start of Khatma',
                              )
                            : tr(
                                'مواصلة القراءة من العلامة',
                                'Continue from Mark',
                              ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (mark != null) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.bookmarkRibbon,
                        side: BorderSide(color: theme.bookmarkRibbon),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        await widget.controller.deleteCurrentKhatmaMark(
                          khatma.id,
                        );
                      },
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(
                        tr('حذف العلامة', 'Remove Mark'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              // Option to preview live report or complete Khatma
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => showKhatmaReportModal(
                        context,
                        controller: widget.controller,
                        khatma: khatma,
                      ),
                      icon: Icon(
                        Icons.analytics_outlined,
                        size: 18,
                        color: theme.ornamentPrimary,
                      ),
                      label: Text(
                        tr('إحصائيات الختمة حتى الآن', 'Khatma Stats So Far'),
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () async {
                        final completed = await widget.controller
                            .completeActiveKhatma(khatmaId: khatma.id);
                        if (!context.mounted || completed == null) return;
                        await showKhatmaReportModal(
                          context,
                          controller: widget.controller,
                          khatma: completed,
                          isJustCompletedCelebration: true,
                        );
                      },
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: Color(0xFF2B8A62),
                      ),
                      label: Text(
                        tr('إتمام الختمة الآن', 'Complete Khatma Now'),
                        style: TextStyle(
                          color: Color(0xFF2B8A62),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Share formatted Khatma Progress Card Image
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF17523F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => showShareKhatmaProgressDialog(
                  context,
                  controller: widget.controller,
                  khatma: khatma,
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(
                  tr(
                    'مشاركة بطاقة التقدم كصورة',
                    'Share Progress Report Image',
                    'پیش رفت رپورٹ بطور تصویر شیئر کریں',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.ornamentPrimary,
                  side: BorderSide(
                    color: theme.ornamentPrimary.withValues(alpha: 0.6),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () async {
                  final created = await showStartNewKhatmaDialog(
                    context,
                    controller: widget.controller,
                  );
                  if (!context.mounted || created == null) return;
                  Navigator.of(context).pop();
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
                              'بدأت ${created.displayTitle} على بركة الله!',
                              '${created.displayTitle} started!',
                            ),
                            style: TextStyle(color: theme.hudText),
                          ),
                        ),
                      ),
                    );
                },
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(
                  tr(
                    'بدء ختمة جديدة / استكمال ختمة من مصحف آخر',
                    'Start New / Import from Another Mushaf',
                  ),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        // 3. Progress History Log
        Text(
          tr(
            'سجل علامات التقدم (${ArabicUtils.toArabicDigits(khatma.logs.length)})',
            'Progress Log (${khatma.logs.length})',
          ),
          style: TextStyle(
            color: theme.glyphColor,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (khatma.logs.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.ornamentFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'سيظهر هنا السجل الزمني لكل آية تحددها أثناء تقدمك في الختمة.',
              style: TextStyle(color: theme.secondaryTextColor, fontSize: 12.5),
            ),
          )
        else
          ...khatma.logs.asMap().entries.map((entry) {
            final idx = entry.key;
            final log = entry.value;
            final isLatest = idx == 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: isLatest
                    ? theme.ornamentPrimary.withValues(alpha: 0.12)
                    : theme.ornamentFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLatest
                      ? theme.ornamentPrimary
                      : theme.pageInnerBorder,
                ),
              ),
              child: ListTile(
                dense: true,
                onTap: () {
                  Navigator.of(context).pop();
                  widget.controller.goToPage(
                    log.pageNumber,
                    highlightVerseKey: log.verseKey,
                  );
                },
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: isLatest
                      ? theme.ornamentPrimary
                      : theme.pageBackground,
                  child: Icon(
                    isLatest ? Icons.flag_rounded : Icons.history_rounded,
                    size: 16,
                    color: isLatest ? Colors.white : theme.ornamentPrimary,
                  ),
                ),
                title: Text(
                  'سورة ${log.surahNameArabic} • الآية ${ArabicUtils.toArabicDigits(log.ayahNumber)} (ص ${ArabicUtils.toArabicDigits(log.pageNumber)})',
                  style: TextStyle(
                    color: theme.glyphColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  _formatDateTimeArabic(log.recordedAt),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontSize: 11.5,
                  ),
                ),
                trailing: isLatest
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: theme.ornamentPrimary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tr('الحالية', 'Current'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : null,
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCompletedKhatmasTab(
    BuildContext context,
    List<KhatmaRecord> completedList,
    MushafThemeData theme,
  ) {
    if (completedList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            'لا توجد ختمات مكتملة بعد.\nعند إتمام الختمة ستظهر هنا مع التقرير التفصيلي الكامل لكل ختمة.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.secondaryTextColor,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: completedList.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final khatma = completedList[index];
        final report = widget.controller.generateKhatmaReport(khatma);

        return Container(
          padding: const EdgeInsets.all(14),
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
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF2B8A62),
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            khatma.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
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
                            color: theme.ornamentPrimary,
                            size: 17,
                          ),
                          onPressed: () => showRenameKhatmaDialog(
                            context,
                            controller: widget.controller,
                            khatma: khatma,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B8A62).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'المدة: ${_formatDaysLabel(report.durationInDays, report.calendarDaysSpan)}',
                      style: const TextStyle(
                        color: Color(0xFF2B8A62),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('تاريخ البدء:', 'Start Date:', 'تاریخِ آغاز:'),
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDateTimeArabic(report.startedAt),
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            'تاريخ الإتمام:',
                            'Completion Date:',
                            'تاریخِ تکمیل:',
                          ),
                          style: TextStyle(
                            color: theme.secondaryTextColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDateTimeArabic(report.completedAt),
                          style: TextStyle(
                            color: theme.glyphColor,
                            fontSize: 12,
                            height: 1.4,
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
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF17523F),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => showKhatmaCertificateDialog(
                        context,
                        controller: widget.controller,
                        khatma: khatma,
                      ),
                      icon: const Icon(
                        Icons.workspace_premium_rounded,
                        size: 18,
                      ),
                      label: Text(
                        tr(
                          'شهادة الختمة',
                          'Certificate',
                          'سندِ ختمہ',
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.ornamentPrimary,
                        side: BorderSide(color: theme.ornamentPrimary),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => showKhatmaReportModal(
                        context,
                        controller: widget.controller,
                        khatma: khatma,
                      ),
                      icon: const Icon(Icons.assessment_rounded, size: 18),
                      label: Text(
                        tr('عرض التقرير الكامل', 'View Full Report'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'التراجع عن آخر علامة وإعادة فتح الختمة',
                    icon: Icon(
                      Icons.undo_rounded,
                      color: theme.secondaryTextColor,
                    ),
                    onPressed: () =>
                        widget.controller.deleteCurrentKhatmaMark(khatma.id),
                  ),
                  IconButton(
                    tooltip: 'حذف سجل الختمة',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: theme.bookmarkRibbon,
                    ),
                    onPressed: () => _confirmAndDeleteKhatma(context, khatma),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmAndDeleteKhatma(
    BuildContext context,
    KhatmaRecord khatma,
  ) async {
    final theme = widget.controller.theme;
    final confirmed = await showDialog<bool>(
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
                  color: theme.bookmarkRibbon,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تأكيد حذف الختمة',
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
              'هل أنت متأكد من حذف «${khatma.displayTitle}» وسجلها بالكامل؟\n\nتنبيه: لا يمكن التراجع عن هذا الإجراء بعد الحذف.',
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
                  tr('إلغاء', 'Cancel'),
                  style: TextStyle(
                    color: theme.secondaryTextColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.bookmarkRibbon,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                icon: const Icon(Icons.delete_forever_rounded, size: 18),
                label: const Text(
                  'تأكيد الحذف النهائي',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && context.mounted) {
      await widget.controller.deleteKhatma(khatma.id);
    }
  }
}

class _KhatmaReportSheet extends StatelessWidget {
  final MushafController controller;
  final KhatmaRecord khatma;
  final KhatmaReport report;
  final bool isCelebration;

  const _KhatmaReportSheet({
    required this.controller,
    required this.khatma,
    required this.report,
    required this.isCelebration,
  });

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;

    return Directionality(
      textDirection: L10n.dir,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: theme.pageBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: theme.ornamentPrimary, width: 1.8),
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
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Celebration Header
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: theme.ornamentFill,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: theme.ornamentPrimary,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: theme.ornamentPrimary,
                                  width: 1.5,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  'assets/images/intro_cover.jpg',
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              khatma.isCompleted
                                  ? 'تقبّل الله طاعتكم! تم إتمام الختمة المباركة'
                                  : 'تقرير تقدم الختمة',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: theme.ornamentPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'تقرير الختمة رقم ${ArabicUtils.toArabicDigits(report.serialNumber)}',
                              style: TextStyle(
                                color: theme.glyphColor,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Estimated Thawab (Hasanat) Card
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF2B8A62,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF2B8A62),
                            width: 1.4,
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
                                    const Icon(
                                      Icons.auto_awesome_rounded,
                                      color: Color(0xFF2B8A62),
                                      size: 21,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tr(
                                        'الثواب التقديري للختمة (الحسنات)',
                                        'Estimated Khatma Thawab (Hasanat)',
                                        'ختمہ کا متوقع ثواب (نیکیاں)',
                                      ),
                                      style: TextStyle(
                                        color: theme.glyphColor,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              tr(
                                '${_formatGroupedNumber(report.estimatedHasanat)} حسنة',
                                '${_formatGroupedNumber(report.estimatedHasanat)} Hasanat',
                                '${_formatGroupedNumber(report.estimatedHasanat)} نیکیاں',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF2B8A62),
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (_formatApproxHasanatWords(
                              report.estimatedHasanat,
                            ).isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                '(${_formatApproxHasanatWords(report.estimatedHasanat)})',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF2B8A62),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              tr(
                                'عدد الحروف المقروءة: ${_formatGroupedNumber(report.totalLettersRead)} حرف × ١٠ حسنات لكل حرف\n«مَنْ قَرَأَ حَرْفًا مِنْ كِتَابِ اللَّهِ فَلَهُ بِهِ حَسَنَةٌ، وَالْحَسَنَةُ بِعَشْرِ أَمْثَالِهَا» — والله يضاعف لمن يشاء',
                                'Letters read: ${_formatGroupedNumber(report.totalLettersRead)} letters × 10 Hasanat per letter\n"Whoever recites a letter from the Book of Allah receives a good deed multiplied by ten" — and Allah multiplies for whom He wills',
                                'پڑھے گئے حروف: ${_formatGroupedNumber(report.totalLettersRead)} حرف × ١٠ نیکیاں فی حرف\n«جو کتاب اللہ کا ایک حرف پڑھے اس کے لیے ایک نیکی ہے اور ہر نیکی دس گنا ہے» — اور اللہ جس کے لیے چاہتا ہے بڑھا دیتا ہے',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 11.5,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Dates & Duration Grid
                      _ReportDetailRow(
                        icon: Icons.tag_rounded,
                        label: 'رقم الختمة التسلسلي',
                        value:
                            'الختمة رقم ${ArabicUtils.toArabicDigits(report.serialNumber)}',
                        theme: theme,
                      ),
                      _ReportDetailRow(
                        icon: Icons.timer_outlined,
                        label: 'المدة المستغرقة بالأيام',
                        value: _formatDetailedDuration(
                          report.durationInDays,
                          report.exactDuration,
                          report.calendarDaysSpan,
                        ),
                        theme: theme,
                      ),
                      _ReportDetailRow(
                        icon: Icons.play_circle_outline_rounded,
                        label: tr('تاريخ البدء', 'Start Date', 'تاریخِ آغاز'),
                        value: _formatDateTimeArabic(report.startedAt),
                        theme: theme,
                      ),
                      _ReportDetailRow(
                        icon: Icons.check_circle_outline_rounded,
                        label: khatma.isCompleted
                            ? tr(
                                'تاريخ الإتمام',
                                'Completion Date',
                                'تاریخِ تکمیل',
                              )
                            : tr(
                                'تاريخ آخر تحديث',
                                'Last Updated Date',
                                'آخری تازہ کاری',
                              ),
                        value: _formatDateTimeArabic(report.completedAt),
                        theme: theme,
                      ),
                      if (!khatma.isCompleted &&
                          report.estimatedCompletionDate != null)
                        _ReportDetailRow(
                          icon: Icons.event_available_rounded,
                          label: tr(
                            'التاريخ المتوقع للإتمام',
                            'Estimated Finish Date',
                            'متوقع تاریخِ تکمیل',
                          ),
                          value: _formatDateTimeArabic(
                            report.estimatedCompletionDate!,
                          ),
                          theme: theme,
                        ),

                      const SizedBox(height: 14),
                      Text(
                        'المعدلات اليومية للختمة',
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _MiniStatBox(
                            label: 'معدل الآيات / يوم',
                            value: ArabicUtils.toArabicDigits(
                              report.averageAyahsPerDay.toStringAsFixed(1),
                            ),
                            theme: theme,
                          ),
                          const SizedBox(width: 8),
                          _MiniStatBox(
                            label: 'معدل الصفحات / يوم',
                            value: ArabicUtils.toArabicDigits(
                              report.averagePagesPerDay.toStringAsFixed(1),
                            ),
                            theme: theme,
                          ),
                          const SizedBox(width: 8),
                          _MiniStatBox(
                            label: 'معدل الأجزاء / يوم',
                            value: ArabicUtils.toArabicDigits(
                              report.averageJuzPerDay.toStringAsFixed(2),
                            ),
                            theme: theme,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      // Usual time of day where most readings are done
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
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  color: theme.ornamentPrimary,
                                  size: 20,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'الوقت المعتاد للقراءة في اليوم',
                                  style: TextStyle(
                                    color: theme.glyphColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${report.usualReadingSlot.arabicName} (${report.usualReadingSlot.rangeLabel})',
                              style: TextStyle(
                                color: theme.ornamentPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ساعة الذروة الأكثر قراءة: حوالي ${_formatHourArabic(report.peakReadingHour)}',
                              style: TextStyle(
                                color: theme.secondaryTextColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF17523F),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (khatma.isCompleted) {
                              showKhatmaCertificateDialog(
                                context,
                                controller: controller,
                                khatma: khatma,
                              );
                            } else {
                              showShareKhatmaProgressDialog(
                                context,
                                controller: controller,
                                khatma: khatma,
                              );
                            }
                          },
                          icon: Icon(
                            khatma.isCompleted
                                ? Icons.workspace_premium_rounded
                                : Icons.ios_share_rounded,
                            size: 20,
                          ),
                          label: Text(
                            khatma.isCompleted
                                ? tr(
                                    'إصدار ومشاركة شهادة إتمام الختمة',
                                    'Create & Share Completion Certificate',
                                    'تکمیلِ ختمہ کی سند بنائیں اور شیئر کریں',
                                  )
                                : tr(
                                    'مشاركة بطاقة التقدم كصورة',
                                    'Share Progress Report Image',
                                    'پیش رفت رپورٹ بطور تصویر شیئر کریں',
                                  ),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.glyphColor,
                                side: BorderSide(color: theme.ornamentPrimary),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () async {
                                final textSummary = _buildPlainTextReport(
                                  report,
                                );
                                await Clipboard.setData(
                                  ClipboardData(text: textSummary),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: theme.hudSurface,
                                      content: Directionality(
                                        textDirection: L10n.dir,
                                        child: Text(
                                          'تم نسخ تقرير الختمة إلى الحافظة',
                                          style: TextStyle(
                                            color: theme.hudText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: Text(
                                tr('نسخ التقرير', 'Copy Report'),
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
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
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                tr('إغلاق', 'Close'),
                                style: TextStyle(fontWeight: FontWeight.w700),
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

  String _buildPlainTextReport(KhatmaReport r) {
    final estLine = r.estimatedCompletionDate != null && !khatma.isCompleted
        ? '\n• التاريخ المتوقع للإتمام:\n${_formatDateTimeArabic(r.estimatedCompletionDate!)}'
        : '';
    return '''
📖 تقرير الختمة القرآنية رقم ${ArabicUtils.toArabicDigits(r.serialNumber)}
• المدة المستغرقة: ${_formatDetailedDuration(r.durationInDays, r.exactDuration, r.calendarDaysSpan)}
• تاريخ البدء:
${_formatDateTimeArabic(r.startedAt)}
• ${khatma.isCompleted ? 'تاريخ الإتمام' : 'تاريخ آخر تحديث'}:
${_formatDateTimeArabic(r.completedAt)}$estLine
• الثواب التقديري (١٠ حسنات لكل حرف): ${_formatGroupedNumber(r.estimatedHasanat)} حسنة — ${_formatApproxHasanatWords(r.estimatedHasanat)} (${_formatGroupedNumber(r.totalLettersRead)} حرف)
• معدل الآيات يومياً: ${ArabicUtils.toArabicDigits(r.averageAyahsPerDay.toStringAsFixed(1))} آية/يوم
• معدل الصفحات يومياً: ${ArabicUtils.toArabicDigits(r.averagePagesPerDay.toStringAsFixed(1))} صفحة/يوم
• معدل الأجزاء يومياً: ${ArabicUtils.toArabicDigits(r.averageJuzPerDay.toStringAsFixed(2))} جزء/يوم
''';
  }
}

class _ReportDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final MushafThemeData theme;

  const _ReportDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.ornamentFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.pageInnerBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: theme.ornamentPrimary),
          const SizedBox(width: 8),
          Text(
            '$label:',
            style: TextStyle(
              color: theme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: TextStyle(
                color: theme.glyphColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  final String label;
  final String value;
  final MushafThemeData theme;

  const _MiniStatBox({
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: theme.pageBackground,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.pageInnerBorder),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  color: theme.ornamentPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: theme.secondaryTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDateTimeArabic(DateTime dt) {
  return MushafDateUtils.formatHijriAboveGregorian(dt);
}

String _formatHourArabic(int hour24) {
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final amPm = hour24 < 12 ? 'صباحاً' : 'مساءً';
  return '${ArabicUtils.toArabicDigits(hour12)}:٠٠ $amPm';
}

String _formatDaysLabel(double exactDays, int calendarDays) {
  final days = calendarDays < 1 ? 1 : calendarDays;
  return tr(
    '${ArabicUtils.toArabicDigits(days)} يوم',
    '$days ${days == 1 ? 'day' : 'days'}',
    '${ArabicUtils.toArabicDigits(days)} دن',
  );
}

String _formatDetailedDuration(
  double exactDays,
  Duration duration,
  int calendarDays,
) {
  final days = calendarDays < 1 ? 1 : calendarDays;
  if (days <= 1) {
    return tr('يوم واحد', '1 day', 'ایک دن');
  }
  return tr(
    '${ArabicUtils.toArabicDigits(days)} يوم',
    '$days days',
    '${ArabicUtils.toArabicDigits(days)} دن',
  );
}

String _formatDateOnlyArabic(DateTime dt) {
  return MushafDateUtils.formatHijriAboveGregorian(dt);
}

/// Formats an integer with thousands separators in the active language digits.
String _formatGroupedNumber(int value) {
  final raw = value.toString();
  final buf = StringBuffer();
  for (int i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) {
      buf.write(',');
    }
    buf.write(raw[i]);
  }
  return ArabicUtils.toArabicDigits(buf.toString());
}

/// Returns a human-readable approximate phrase for [hasanat], such as:
/// - 2,300,234 -> "More than 2 million Hasanat" / "أكثر من مليوني حسنة"
/// - 2,600,300 -> "More than two and a half million Hasanat" / "أكثر من مليونين ونصف حسنة"
/// - 3,242,900 -> "More than 3 million Hasanat" / "أكثر من ثلاثة ملايين حسنة"
String _formatApproxHasanatWords(int hasanat) {
  if (hasanat < 1000) return '';

  // Millions & Half-Millions (500,000+)
  if (hasanat >= 500000) {
    final int halfMillionSteps =
        hasanat ~/
        500000; // 1 = 0.5M, 2 = 1.0M, 3 = 1.5M, 4 = 2.0M, 5 = 2.5M, 6 = 3.0M
    return switch (halfMillionSteps) {
      1 => tr(
        'أكثر من نصف مليون حسنة',
        'More than half a million Hasanat',
        'آدھے ملین سے زیادہ نیکیاں',
      ),
      2 => tr(
        'أكثر من مليون حسنة',
        'More than 1 million Hasanat',
        'ایک ملین سے زیادہ نیکیاں',
      ),
      3 => tr(
        'أكثر من مليون ونصف حسنة',
        'More than one and a half million Hasanat',
        'ڈیڑھ ملین سے زیادہ نیکیاں',
      ),
      4 => tr(
        'أكثر من مليوني حسنة',
        'More than 2 million Hasanat',
        'دو ملین سے زیادہ نیکیاں',
      ),
      5 => tr(
        'أكثر من مليونين ونصف حسنة',
        'More than two and a half million Hasanat',
        'ڈھائی ملین سے زیادہ نیکیاں',
      ),
      6 => tr(
        'أكثر من ثلاثة ملايين حسنة',
        'More than 3 million Hasanat',
        'تین ملین سے زیادہ نیکیاں',
      ),
      _ => () {
        final int wholeMillions = halfMillionSteps ~/ 2;
        final bool hasHalf = halfMillionSteps.isOdd;
        final String mDigits = ArabicUtils.toArabicDigits(wholeMillions);
        if (hasHalf) {
          return tr(
            'أكثر من $mDigits مليون ونصف حسنة',
            'More than $wholeMillions and a half million Hasanat',
            '$mDigits اور آدھے ملین سے زیادہ نیکیاں',
          );
        }
        return tr(
          'أكثر من $mDigits ملايين حسنة',
          'More than $wholeMillions million Hasanat',
          '$mDigits ملین سے زیادہ نیکیاں',
        );
      }(),
    };
  }

  // Hundreds of thousands (100,000 .. 499,999)
  if (hasanat >= 100000) {
    final int hundredThousands = (hasanat ~/ 100000) * 100;
    final String kDigits = ArabicUtils.toArabicDigits(hundredThousands);
    return tr(
      'أكثر من $kDigits ألف حسنة',
      'More than $hundredThousands thousand Hasanat',
      '$kDigits ہزار سے زیادہ نیکیاں',
    );
  }

  // Tens of thousands / thousands (1,000 .. 99,999)
  final int thousands = hasanat >= 10000
      ? (hasanat ~/ 10000) * 10
      : (hasanat ~/ 1000);
  final String kDigits = ArabicUtils.toArabicDigits(thousands);
  return tr(
    'أكثر من $kDigits ألف حسنة',
    'More than $thousands thousand Hasanat',
    '$kDigits ہزار سے زیادہ نیکیاں',
  );
}

class _StartupKhatmaPromptDialog extends StatelessWidget {
  final MushafController controller;
  final BuildContext parentContext;

  const _StartupKhatmaPromptDialog({
    required this.controller,
    required this.parentContext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    final openKhatmas = controller.activeKhatmas;
    final focusedId = controller.activeKhatma?.id;
    final showSlotNumbers = openKhatmas.length >= 2;

    return Directionality(
      textDirection: L10n.dir,
      child: Dialog(
        backgroundColor: theme.pageBackground,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: theme.ornamentPrimary, width: 1.6),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ornamental Intro Cover Header
              Center(
                child: Container(
                  width: 165,
                  height: 165,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: theme.ornamentPrimary,
                      width: 1.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/intro_cover.jpg',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr('مرحباً بك في مصحف الختمة', 'Welcome to Khatma Mushaf'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                tr(
                  'اختر كيف تودّ المتابعة في هذه الجلسة:',
                  'How would you like to continue this session?',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.secondaryTextColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),

              // Option 1: Continue any Open Khatma (lists all open Khatmas when 2+)
              for (int i = 0; i < openKhatmas.length; i++) ...[
                Builder(
                  builder: (_) {
                    final k = openKhatmas[i];
                    final slot = i + 1;
                    final mark = k.currentMark;
                    final pct = (k.progressRatio * 100).clamp(0.0, 100.0);
                    final isFocused = k.id == focusedId;
                    return _StartupOptionCard(
                      icon: Icons.flag_rounded,
                      badgeNumber: showSlotNumbers ? slot : null,
                      title: showSlotNumbers
                          ? tr(
                              'مواصلة ${k.displayTitle}',
                              'Continue ${k.displayTitle}',
                              '${k.displayTitle} جاری رکھیں',
                            )
                          : tr(
                              'مواصلة الختمة الحالية (${k.displayTitle})',
                              'Continue ${k.displayTitle}',
                              'موجودہ ختمہ جاری رکھیں (${k.displayTitle})',
                            ),
                      subtitle: mark != null
                          ? tr(
                              'سورة ${mark.surahNameArabic} • الآية ${ArabicUtils.toArabicDigits(mark.ayahNumber)} (ص ${ArabicUtils.toArabicDigits(mark.pageNumber)}) • ${ArabicUtils.toArabicDigits(pct.toStringAsFixed(0))}٪',
                              'Surah ${mark.surahNameArabic} • Ayah ${mark.ayahNumber} (p. ${mark.pageNumber}) • ${pct.toStringAsFixed(0)}%',
                              'سورۃ ${mark.surahNameArabic} • آیت ${ArabicUtils.toArabicDigits(mark.ayahNumber)} (ص ${ArabicUtils.toArabicDigits(mark.pageNumber)}) • ${ArabicUtils.toArabicDigits(pct.toStringAsFixed(0))}٪',
                            )
                          : tr(
                              'البداية: سورة الفاتحة • الآية ١ (ص ١)',
                              'Start: Surah Al-Fatihah • Ayah 1 (p. 1)',
                              'آغاز: سورۃ الفاتحہ • آیت ١ (ص ١)',
                            ),
                      isPrimary: isFocused,
                      theme: theme,
                      onTap: () {
                        Navigator.of(context).pop();
                        controller.selectActiveKhatma(k.id, jumpToMark: true);
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],

              // Option 2: Start a New Khatma (or import from real Mushaf / another device)
              _StartupOptionCard(
                icon: Icons.add_task_rounded,
                title: tr('بدء ختمة جديدة', 'Start a New Khatma'),
                subtitle: tr(
                  'بدء ختمة من أول المصحف، أو استكمال ختمة بدأتها في مصحف ورقي أو جهاز آخر',
                  'Start from Al-Fatihah, or continue a Khatma from a physical Mushaf or another device',
                ),
                isPrimary: openKhatmas.isEmpty,
                theme: theme,
                onTap: () async {
                  Navigator.of(context).pop();
                  final created = await showStartNewKhatmaDialog(
                    parentContext,
                    controller: controller,
                  );
                  if (!parentContext.mounted || created == null) return;
                  ScaffoldMessenger.of(parentContext)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: theme.hudSurface,
                        content: Directionality(
                          textDirection: L10n.dir,
                          child: Text(
                            tr(
                              'بدأت ${created.displayTitle} على بركة الله!',
                              '${created.displayTitle} started!',
                            ),
                            style: TextStyle(color: theme.hudText),
                          ),
                        ),
                      ),
                    );
                },
              ),
              const SizedBox(height: 10),

              // Option 3: Free Reading
              _StartupOptionCard(
                icon: Icons.menu_book_rounded,
                title: tr('قراءة حرة', 'Free Reading'),
                subtitle: tr(
                  'تصفح المصحف والقراءة الحرة دون الارتباط بعلامة الختمة (ص ${ArabicUtils.toArabicDigits(controller.currentPage)})',
                  'Browse and read freely without updating Khatma mark (p. ${controller.currentPage})',
                ),
                isPrimary: false,
                theme: theme,
                onTap: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartupOptionCard extends StatelessWidget {
  final IconData icon;
  final int? badgeNumber;
  final String title;
  final String subtitle;
  final bool isPrimary;
  final MushafThemeData theme;
  final VoidCallback onTap;

  const _StartupOptionCard({
    required this.icon,
    this.badgeNumber,
    required this.title,
    required this.subtitle,
    required this.isPrimary,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: isPrimary
              ? theme.ornamentPrimary.withValues(alpha: 0.14)
              : theme.ornamentFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPrimary ? theme.ornamentPrimary : theme.pageInnerBorder,
            width: isPrimary ? 1.8 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeNumber != null
                    ? const Color(0xFF1F7A53)
                    : (isPrimary ? theme.ornamentPrimary : theme.pageBackground),
                shape: badgeNumber != null
                    ? BoxShape.circle
                    : BoxShape.rectangle,
                borderRadius: badgeNumber != null
                    ? null
                    : BorderRadius.circular(10),
                border: Border.all(
                  color: badgeNumber != null
                      ? const Color(0xFF1F7A53)
                      : (isPrimary
                            ? theme.ornamentPrimary
                            : theme.pageInnerBorder),
                ),
              ),
              child: badgeNumber != null
                  ? Text(
                      L10n.n(badgeNumber!),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : Icon(
                      icon,
                      color: isPrimary ? Colors.white : theme.ornamentPrimary,
                      size: 21,
                    ),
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
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: theme.secondaryTextColor,
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: isPrimary
                  ? theme.ornamentPrimary
                  : theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _StartNewKhatmaDialog extends StatefulWidget {
  final MushafController controller;

  const _StartNewKhatmaDialog({required this.controller});

  @override
  State<_StartNewKhatmaDialog> createState() => _StartNewKhatmaDialogState();
}

class _StartNewKhatmaDialogState extends State<_StartNewKhatmaDialog> {
  final TextEditingController _titleController = TextEditingController();
  int _selectedSurahId = 1;
  int _selectedAyahNumber = 1;
  DateTime _selectedStartDate = DateTime.now();
  AyahRecord? _previewAyahRecord;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadAyahPreview();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadAyahPreview() async {
    final verseKey = '$_selectedSurahId:$_selectedAyahNumber';
    final record = await widget.controller.getAyahRecord(verseKey);
    if (!mounted) return;
    setState(() {
      _previewAyahRecord = record;
    });
  }

  bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedStartDate.isAfter(now) ? now : _selectedStartDate,
      firstDate: DateTime(now.year - 5, 1, 1),
      lastDate: now,
      helpText: 'اختر تاريخ بدء الختمة',
      cancelText: tr('إلغاء', 'Cancel'),
      confirmText: 'تأكيد التاريخ',
      builder: (context, child) {
        return Directionality(
          textDirection: L10n.dir,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedStartDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        now.hour,
        now.minute,
      );
    });
  }

  void _setRelativeDaysAgo(int daysAgo) {
    final now = DateTime.now();
    final target = now.subtract(Duration(days: daysAgo));
    setState(() {
      _selectedStartDate = target;
    });
  }

  Future<void> _confirmStartKhatma() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final verseKey = '$_selectedSurahId:$_selectedAyahNumber';
    final ayahRecord =
        _previewAyahRecord ?? await widget.controller.getAyahRecord(verseKey);

    final created = await widget.controller.startNewKhatma(
      customTitle: _titleController.text.trim(),
      startedAt: _selectedStartDate,
      initialAyah: ayahRecord,
    );

    if (ayahRecord != null) {
      await widget.controller.goToPage(
        ayahRecord.pageNumber,
        highlightVerseKey: (_selectedSurahId != 1 || _selectedAyahNumber != 1)
            ? ayahRecord.verseKey
            : null,
      );
    } else {
      await widget.controller.goToPage(1);
    }

    if (!mounted) return;
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    final surahs = widget.controller.surahs;
    final currentSurah = widget.controller.getSurahById(_selectedSurahId);
    final maxAyahs = currentSurah?.ayahCount ?? 7;

    final nextSerial = widget.controller.khatmas.isEmpty
        ? 1
        : widget.controller.khatmas
                  .map((k) => k.serialNumber)
                  .reduce((a, b) => a > b ? a : b) +
              1;

    final now = DateTime.now();
    final isToday = _isSameCalendarDay(_selectedStartDate, now);
    final isYesterday = _isSameCalendarDay(
      _selectedStartDate,
      now.subtract(const Duration(days: 1)),
    );
    final is7DaysAgo = _isSameCalendarDay(
      _selectedStartDate,
      now.subtract(const Duration(days: 7)),
    );

    return Directionality(
      textDirection: L10n.dir,
      child: Dialog(
        backgroundColor: theme.pageBackground,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: theme.ornamentPrimary, width: 1.6),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dialog Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.workspace_premium_rounded,
                        color: theme.ornamentPrimary,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tr(
                          'بدء الختمة رقم ${ArabicUtils.toArabicDigits(nextSerial)}',
                          'Start Khatma #$nextSerial',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, color: theme.glyphColor),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Explanatory Banner indicating past date & custom verse capability
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.ornamentPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.ornamentPrimary.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: theme.ornamentPrimary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr(
                          'يمكنك البدء من أول المصحف (سورة الفاتحة آية ١) بتاريخ اليوم، أو استكمال ختمة بدأتها في الماضي على مصحف ورقي أو جهاز آخر عبر اختيار تاريخ سابق وتحديد السورة والآية التي وصلت إليها.',
                          'You can start from Surah Al-Fatihah (1:1) today, or continue a Khatma you started in the past on a physical Mushaf or another device by picking a past start date and the Surah & Ayah you reached.',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 12.5,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 0: Custom Khatma Name (optional, with 1-tap presets)
              Row(
                children: [
                  Icon(
                    Icons.label_outline_rounded,
                    size: 18,
                    color: theme.ornamentPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr(
                      'اسم الختمة (اختياري)',
                      'Khatma Name (Optional)',
                      'ختمہ کا نام (اختیاری)',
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
              TextField(
                controller: _titleController,
                textDirection: L10n.dir,
                maxLength: 40,
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: theme.ornamentFill,
                  hintText: tr(
                    'مثال: ختمة رمضان، ختمة الفجر، ختمة التدبر...',
                    'e.g. Ramadan Khatma, Fajr Khatma, Reflection...',
                    'مثال: رمضان ختمہ، فجر ختمہ، تدبر ختمہ...',
                  ),
                  hintStyle: TextStyle(
                    color: theme.secondaryTextColor.withValues(alpha: 0.75),
                    fontSize: 12.5,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: theme.pageInnerBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.ornamentPrimary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _khatmaNamePresets())
                    ActionChip(
                      label: Text(
                        preset,
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      backgroundColor: theme.ornamentFill,
                      side: BorderSide(color: theme.pageInnerBorder),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          _titleController.text = preset;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Section 1: Starting Verse (Surah & Ayah)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 18,
                        color: theme.ornamentPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr(
                          'بداية الختمة (السورة والآية)',
                          'Khatma Starting Verse',
                        ),
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedSurahId != 1 || _selectedAyahNumber != 1)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedSurahId = 1;
                          _selectedAyahNumber = 1;
                        });
                        _loadAyahPreview();
                      },
                      child: Text(
                        tr('إعادة للفاتحة (١:١)', 'Reset to 1:1'),
                        style: TextStyle(
                          color: theme.ornamentPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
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
                      children: [
                        // Surah Dropdown
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('السورة:', 'Surah:'),
                                style: TextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.pageBackground,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.pageInnerBorder,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: _selectedSurahId,
                                    isExpanded: true,
                                    dropdownColor: theme.pageBackground,
                                    icon: Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: theme.ornamentPrimary,
                                    ),
                                    items: surahs
                                        .map((s) {
                                          return DropdownMenuItem<int>(
                                            value: s.id,
                                            child: Text(
                                              tr(
                                                '${ArabicUtils.toArabicDigits(s.id)}. سورة ${s.nameArabic}',
                                                '${s.id}. ${s.nameEnglish}',
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: theme.glyphColor,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          );
                                        })
                                        .toList(growable: false),
                                    onChanged: (newSurahId) {
                                      if (newSurahId == null) return;
                                      setState(() {
                                        _selectedSurahId = newSurahId;
                                        _selectedAyahNumber = 1;
                                      });
                                      _loadAyahPreview();
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Ayah Dropdown
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('الآية:', 'Ayah:'),
                                style: TextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.pageBackground,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.pageInnerBorder,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: _selectedAyahNumber.clamp(
                                      1,
                                      maxAyahs,
                                    ),
                                    isExpanded: true,
                                    dropdownColor: theme.pageBackground,
                                    icon: Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: theme.ornamentPrimary,
                                    ),
                                    items: List<DropdownMenuItem<int>>.generate(
                                      maxAyahs,
                                      (idx) {
                                        final ayahNum = idx + 1;
                                        return DropdownMenuItem<int>(
                                          value: ayahNum,
                                          child: Text(
                                            tr(
                                              'الآية ${ArabicUtils.toArabicDigits(ayahNum)}',
                                              'Ayah $ayahNum',
                                            ),
                                            style: TextStyle(
                                              color: theme.glyphColor,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    onChanged: (newAyah) {
                                      if (newAyah == null) return;
                                      setState(() {
                                        _selectedAyahNumber = newAyah;
                                      });
                                      _loadAyahPreview();
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_previewAyahRecord != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedSurahId == 1 && _selectedAyahNumber == 1
                                ? 'الوضع الافتراضي: بداية المصحف الشريف'
                                : 'سيتم وضع علامة الختمة عند هذه الآية',
                            style: TextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.pageBackground,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: theme.pageInnerBorder),
                            ),
                            child: Text(
                              'ص ${ArabicUtils.toArabicDigits(_previewAyahRecord!.pageNumber)} • جزء ${ArabicUtils.toArabicDigits(_previewAyahRecord!.juzNumber)}',
                              style: TextStyle(
                                color: theme.ornamentPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 2: Khatma Start Date
              Row(
                children: [
                  Icon(
                    Icons.event_rounded,
                    size: 18,
                    color: theme.ornamentPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr('تاريخ بدء الختمة', 'Khatma Start Date'),
                    style: TextStyle(
                      color: theme.glyphColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickStartDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: theme.ornamentFill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.pageInnerBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isToday
                                ? tr('اليوم', 'Today', 'آج')
                                : isYesterday
                                ? tr('أمس', 'Yesterday', 'کل')
                                : tr('تاريخ سابق', 'Past Date', 'سابقہ تاریخ'),
                            style: TextStyle(
                              color: theme.ornamentPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDateOnlyArabic(_selectedStartDate),
                            style: TextStyle(
                              color: theme.glyphColor,
                              fontSize: 13.5,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'اضغط لاختيار تاريخ بدء الختمة من التقويم',
                            style: TextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.pageBackground,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.ornamentPrimary),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 16,
                              color: theme.ornamentPrimary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              tr('تغيير', 'Change'),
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
                ),
              ),
              const SizedBox(height: 8),
              // Quick Date Chips
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(tr('اليوم', 'Today')),
                    selected: isToday,
                    selectedColor: theme.ornamentPrimary,
                    backgroundColor: theme.ornamentFill,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isToday ? Colors.white : theme.glyphColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => _setRelativeDaysAgo(0),
                  ),
                  ChoiceChip(
                    label: Text(tr('أمس', 'Yesterday')),
                    selected: isYesterday,
                    selectedColor: theme.ornamentPrimary,
                    backgroundColor: theme.ornamentFill,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isYesterday ? Colors.white : theme.glyphColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => _setRelativeDaysAgo(1),
                  ),
                  ChoiceChip(
                    label: Text(tr('قبل أسبوع', '1 Week Ago')),
                    selected: is7DaysAgo,
                    selectedColor: theme.ornamentPrimary,
                    backgroundColor: theme.ornamentFill,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: is7DaysAgo ? Colors.white : theme.glyphColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => _setRelativeDaysAgo(7),
                  ),
                  ActionChip(
                    avatar: Icon(
                      Icons.date_range_rounded,
                      size: 16,
                      color: theme.ornamentPrimary,
                    ),
                    label: Text(
                      tr('تاريخ آخر...', 'Other Date...'),
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: theme.ornamentFill,
                    onPressed: _pickStartDate,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Submit & Cancel Buttons
              Row(
                children: [
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(
                      tr('إلغاء', 'Cancel'),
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
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _confirmStartKhatma,
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: Text(
                        tr(
                          'بدء الختمة رقم ${ArabicUtils.toArabicDigits(nextSerial)}',
                          'Start Khatma #$nextSerial',
                        ),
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
    );
  }
}

class _DecoratedGreenProgressBar extends StatelessWidget {
  final double progress;
  final MushafThemeData theme;

  const _DecoratedGreenProgressBar({
    required this.progress,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    const greenLight = Color(0xFF34A877);
    const greenMain = Color(0xFF2B8A62);
    const greenDark = Color(0xFF1F7A53);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: progress.clamp(0.02, 1.0)),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return Container(
          height: 18,
          decoration: BoxDecoration(
            color: theme.pageBackground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: greenMain.withValues(alpha: 0.45),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fullW = constraints.maxWidth;
                final fillW = (fullW * value).clamp(16.0, fullW);
                return Stack(
                  children: [
                    // 25%, 50%, 75% subtle tick marks on the track
                    for (final frac in const [0.25, 0.50, 0.75])
                      Positioned(
                        left: fullW * frac,
                        top: 3,
                        bottom: 3,
                        child: Container(
                          width: 1,
                          color: theme.secondaryTextColor.withValues(
                            alpha: 0.25,
                          ),
                        ),
                      ),
                    // Green gradient fill with diagonal stripe decoration
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        width: fillW,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: const LinearGradient(
                            colors: [greenDark, greenMain, greenLight],
                          ),
                        ),
                        child: CustomPaint(
                          painter: _DiagonalStripePainter(),
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _DiagonalStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 2.0;
    const step = 10.0;
    for (double x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

List<String> _khatmaNamePresets() => [
  tr('ختمة التلاوة', 'Recitation Khatma', 'تلاوت کا ختمہ'),
  tr('ختمة رمضان', 'Ramadan Khatma', 'رمضان ختمہ'),
  tr('ختمة التدبر', 'Reflection Khatma', 'تدبر ختمہ'),
  tr('ختمة الفجر', 'Fajr Khatma', 'فجر ختمہ'),
  tr('ختمة الحفظ', 'Memorization Khatma', 'حفظ ختمہ'),
];

class _RenameKhatmaDialog extends StatefulWidget {
  final MushafController controller;
  final KhatmaRecord khatma;

  const _RenameKhatmaDialog({required this.controller, required this.khatma});

  @override
  State<_RenameKhatmaDialog> createState() => _RenameKhatmaDialogState();
}

class _RenameKhatmaDialogState extends State<_RenameKhatmaDialog> {
  late final TextEditingController _nameController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.khatma.displayTitle);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final updated = await widget.controller.renameKhatma(
      widget.khatma.id,
      _nameController.text,
    );
    if (!mounted) return;
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.theme;
    return Directionality(
      textDirection: L10n.dir,
      child: AlertDialog(
        backgroundColor: theme.pageBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: theme.ornamentPrimary, width: 1.5),
        ),
        title: Row(
          children: [
            Icon(Icons.edit_rounded, color: theme.ornamentPrimary, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr(
                  'إعادة تسمية الختمة',
                  'Rename Khatma',
                  'ختمہ کا نام تبدیل کریں',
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
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                textDirection: L10n.dir,
                maxLength: 40,
                onSubmitted: (_) => _save(),
                style: TextStyle(
                  color: theme.glyphColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: theme.ornamentFill,
                  hintText: tr(
                    'أدخل اسماً جديداً للختمة...',
                    'Enter a new Khatma name...',
                    'ختمہ کا نیا نام لکھیں...',
                  ),
                  hintStyle: TextStyle(
                    color: theme.secondaryTextColor.withValues(alpha: 0.75),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: theme.pageInnerBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.ornamentPrimary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _khatmaNamePresets())
                    ActionChip(
                      label: Text(
                        preset,
                        style: TextStyle(
                          color: theme.glyphColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      backgroundColor: theme.ornamentFill,
                      side: BorderSide(color: theme.pageInnerBorder),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          _nameController.text = preset;
                        });
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(
              tr('إلغاء', 'Cancel', 'منسوخ'),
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
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(
              tr('حفظ الاسم', 'Save Name', 'محفوظ کریں'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
