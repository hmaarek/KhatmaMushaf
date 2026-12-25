import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Which side of a two-page open-book spread a Mushaf page sits on.
enum MushafSpreadSide {
  /// Standard single-page layout (phone or portrait tablet).
  single,

  /// Right-hand page of an Arabic RTL open-book spread (odd pages: 1, 3, 5...).
  right,

  /// Left-hand page of an Arabic RTL open-book spread (even pages: 2, 4, 6...).
  left,
}

/// Resolved viewport geometry for adaptive Phone, Tablet, Android Fold, and iPhone Duo layouts.
class MushafViewportLayout {
  final double width;
  final double height;
  final bool isTablet;
  final bool isFoldableUnfolded;
  final bool hasPhysicalVerticalHinge;
  final bool useTwoPageSpread;
  final bool useOrnateTabletBorder;

  /// Width allocated to the left pane (even page in RTL) when [useTwoPageSpread] is true.
  final double leftPaneWidth;

  /// Width of the central book spine / hinge gutter when [useTwoPageSpread] is true.
  final double spineWidth;

  /// Width allocated to the right pane (odd page in RTL) when [useTwoPageSpread] is true.
  final double rightPaneWidth;

  const MushafViewportLayout({
    required this.width,
    required this.height,
    required this.isTablet,
    required this.isFoldableUnfolded,
    required this.hasPhysicalVerticalHinge,
    required this.useTwoPageSpread,
    required this.useOrnateTabletBorder,
    required this.leftPaneWidth,
    required this.spineWidth,
    required this.rightPaneWidth,
  });

  /// Returns true on tablets (iPad / Android tablet), unfolded Android Fold,
  /// and unfolded iPhone Duo screens, and false on small / normal phones so
  /// big-screen-only Settings controls stay hidden on phones.
  static bool supportsBigScreenFeatures(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final shortestSide = math.min(size.width, size.height);
    if (shortestSide >= 540.0) return true;
    for (final feature in mq.displayFeatures) {
      if (feature.type == ui.DisplayFeatureType.hinge ||
          feature.type == ui.DisplayFeatureType.fold) {
        final b = feature.bounds;
        final isVerticalSplit =
            b.height > b.width &&
            b.center.dx > size.width * 0.25 &&
            b.center.dx < size.width * 0.75;
        final isHorizontalSplit =
            b.width > b.height &&
            b.center.dy > size.height * 0.25 &&
            b.center.dy < size.height * 0.75;
        if (isVerticalSplit || isHorizontalSplit) {
          return true;
        }
      }
    }
    return false;
  }

  /// Resolves the optimal Mushaf layout from [context] and [constraints].
  ///
  /// Handles:
  /// - **Android Foldables & Dual-Screen devices** via `MediaQuery.displayFeaturesOf`
  ///   (vertical `hinge` or `fold` display features) as well as unfolded square-ish inner screens.
  /// - **iPhone Duo** unfolded / dual-screen layout (`width >= 600` wide dual aspect).
  /// - **iPad & Android Tablets** (`shortestSide >= 600`): 2-page open book in landscape,
  ///   single illuminated page in portrait, with authentic decorative borders & margin Juz Shamsahs.
  /// - **Standard Phones** (portrait & landscape): unchanged single-page reading.
  static MushafViewportLayout resolve(
    BuildContext context,
    BoxConstraints constraints, {
    required bool allowTwoPageSpread,
    required bool allowOrnateBorder,
  }) {
    final mq = MediaQuery.of(context);
    final screenSize = mq.size;
    final shortestSide = math.min(screenSize.width, screenSize.height);
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    final aspect = h > 0 ? (w / h) : 1.0;

    // 1. Detect a physical vertical hinge or fold (Android Fold, Pixel Fold, Surface Duo, etc.)
    ui.DisplayFeature? verticalHinge;
    for (final feature in mq.displayFeatures) {
      final isHingeOrFold =
          feature.type == ui.DisplayFeatureType.hinge ||
          feature.type == ui.DisplayFeatureType.fold;
      if (!isHingeOrFold) continue;
      final bounds = feature.bounds;
      final isVertical = bounds.height > bounds.width;
      final nearHorizontalCenter =
          bounds.center.dx > screenSize.width * 0.25 &&
          bounds.center.dx < screenSize.width * 0.75;
      if (isVertical && nearHorizontalCenter) {
        verticalHinge = feature;
        break;
      }
    }

    final bool hasHinge = verticalHinge != null;
    final bool isTablet = shortestSide >= 600.0;

    // Unfolded foldable (Galaxy Z Fold ~589–717dp, Pixel Fold ~768–840dp,
    // iPhone Duo unfolded inner display): wide & nearly square or landscape,
    // distinct from a standard tall phone in landscape (where shortestSide < 480).
    final bool isFoldableUnfolded =
        hasHinge || (shortestSide >= 540.0 && w >= 560.0 && aspect >= 0.76);

    final bool canTwoPage =
        hasHinge ||
        (isFoldableUnfolded && w >= 560.0) ||
        (isTablet && w > h && w >= 800.0);

    final bool useTwoPageSpread = allowTwoPageSpread && canTwoPage;

    // Tablets (portrait & landscape) and unfolded foldables get the
    // authentic illuminated Mushaf border & outer-margin Juz Shamsah.
    final bool useOrnateTabletBorder =
        allowOrnateBorder &&
        (isTablet || isFoldableUnfolded || useTwoPageSpread);

    double spineWidth = 0.0;
    double leftPaneWidth = w;
    double rightPaneWidth = w;

    if (useTwoPageSpread) {
      if (verticalHinge != null) {
        // Align left/right Mushaf pages cleanly on each side of the physical fold/hinge
        // taking into account any horizontal SafeArea inset on the left edge.
        final leftInset = mq.padding.left;
        final hingeLeft = (verticalHinge.bounds.left - leftInset).clamp(
          w * 0.30,
          w * 0.65,
        );
        final rawHingeW = verticalHinge.bounds.width;
        spineWidth = math.max(rawHingeW, isTablet ? 18.0 : 14.0);
        final halfExtra = math.max(0.0, (spineWidth - rawHingeW) / 2.0);
        leftPaneWidth = (hingeLeft - halfExtra).clamp(200.0, w - spineWidth - 200.0);
        rightPaneWidth = (w - leftPaneWidth - spineWidth).clamp(200.0, w);
      } else {
        spineWidth = isTablet ? 20.0 : 14.0;
        final half = (w - spineWidth) / 2.0;
        leftPaneWidth = half;
        rightPaneWidth = half;
      }
    }

    return MushafViewportLayout(
      width: w,
      height: h,
      isTablet: isTablet,
      isFoldableUnfolded: isFoldableUnfolded,
      hasPhysicalVerticalHinge: hasHinge,
      useTwoPageSpread: useTwoPageSpread,
      useOrnateTabletBorder: useOrnateTabletBorder,
      leftPaneWidth: leftPaneWidth,
      spineWidth: spineWidth,
      rightPaneWidth: rightPaneWidth,
    );
  }
}
