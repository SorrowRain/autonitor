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
  static const body = TextStyle(fontSize: _primary);
  static const section = TextStyle(
    fontSize: _secondary,
    fontWeight: FontWeight.w600,
  );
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
  static const iconBox = 30.0;
  static const iconRadius = 7.0;
  static const iconSize = 20.0;
  static const toolbarIcon = 21.0;
  static const actionClearance = 56.0;

  static bool stackValue(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 370 ||
      MediaQuery.textScalerOf(context).scale(AppType.rowTitle.fontSize!) > 19;
}
