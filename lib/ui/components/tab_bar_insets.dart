import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';

/// With extendBody, the outer Scaffold puts the measured height of the bar
/// (including the safe area) in padding.bottom. It also consumes the keyboard.
class TabBarInsets extends StatelessWidget {
  const TabBarInsets({super.key, required this.child});

  final Widget child;

  static bool useRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 640;

  static bool overlaysBody(BuildContext context) =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      !useRail(context);

  static double listBottom(
    BuildContext context, {
    required double standard,
    double? clearance,
  }) => overlaysBody(context)
      ? MediaQuery.paddingOf(context).bottom + (clearance ?? standard)
      : standard;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The inner Scaffolds position their floating buttons using viewPadding.
    // Keep this wrapper in place across rotation to preserve the page states.
    return MediaQuery(
      data: overlaysBody(context)
          ? media.copyWith(
              viewPadding: media.viewPadding.copyWith(
                bottom: media.padding.bottom,
              ),
            )
          : media,
      child: child,
    );
  }
}
