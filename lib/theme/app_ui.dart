import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Presentation only. Capability checks (WebKit, scheduling, etc.) stay with
/// the feature that owns them.
abstract final class AppUi {
  static bool get isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
}

/// Text roles inherit the platform font, foreground and text scaler.
/// Change a role here rather than styling individual page labels.
abstract final class AppType {
  static const _primary = 17.0;
  static const _secondary = 15.0;

  static const largeTitle = TextStyle(fontSize: 22);
  static const heading = TextStyle(fontSize: 18);
  static const navigationTitle = TextStyle(
    fontSize: _primary,
    fontWeight: FontWeight.w600,
  );
  static const rowTitle = TextStyle(
    fontSize: _primary,
    fontWeight: FontWeight.w500,
  );
  static const body = TextStyle(
    fontSize: _primary,
    fontWeight: FontWeight.w400,
  );
  // In grouped settings, color distinguishes the current value from the
  // label. They share the same system body font and scale together.
  static const preferenceValue = body;
  static const section = navigationTitle;
  static const value = TextStyle(
    fontSize: _secondary,
    fontWeight: FontWeight.w400,
  );
  static const compactTitle = TextStyle(
    fontSize: _secondary,
    fontWeight: FontWeight.bold,
  );
  static const statistic = TextStyle(fontSize: _secondary);
  static const detail = TextStyle(fontSize: 14);
  static const footnote = TextStyle(fontSize: 13);
  static const caption = TextStyle(fontSize: 12);
  static const captionSmall = TextStyle(fontSize: 11);
  static const chartLabel = TextStyle(fontSize: 10);

  static const materialBarTitle = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.bold,
  );
}

/// Shared geometry for grouped controls and surfaces. Text remains scalable.
abstract final class AppMetrics {
  static const smallGap = 8.0;
  static const rowGap = 12.0;
  static const inset = 16.0;
  static const sectionInset = 20.0;
  static const sectionGap = 24.0;
  static const fieldRadius = 12.0;
  static const cardRadius = 16.0;
  // Grouped settings on iPhone. The tile already insets its leading
  // widget by 16 points. Align the icon at 34 and the label at 76.
  static const groupRowHeight = 53.0;
  static const groupRadius = 26.0;
  static const emptyIcon = 52.0;
  static const preferenceMargin = EdgeInsetsDirectional.symmetric(
    horizontal: inset,
    vertical: 14,
  );
  static const preferenceSectionPadding = EdgeInsetsDirectional.only(
    start: sectionInset,
    bottom: 6,
  );
  static const preferenceIconPadding = EdgeInsetsDirectional.only(
    start: 2,
    end: 14,
  );
  static double get groupLabelInset =>
      inset + preferenceIconPadding.horizontal + iconBox;
  static const preferenceChevronPadding = EdgeInsetsDirectional.only(start: 6);
  static const preferenceFooterPadding = EdgeInsetsDirectional.symmetric(
    horizontal: sectionInset,
    vertical: smallGap,
  );
  static const preferenceLineGap = 2.0;
  static const preferenceGlyph = 18.0;
  static const iconBox = 28.0;
  static const iconRadius = 7.0;
  static const iconSize = 20.0;
  static const toolbarIcon = 21.0;
  static const actionClearance = 56.0;
  // Material stacks the sync indicator above the primary floating button.
  static const stackedActionBottom = inset + actionClearance + rowGap;
  static const stackedActionClearance =
      stackedActionBottom + actionClearance + inset;

  static bool stackValue(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 370 ||
      MediaQuery.textScalerOf(context).scale(AppType.body.fontSize!) > 19;
}
