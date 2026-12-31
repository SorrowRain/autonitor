import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

/// A task can outlive its dialog. Never pop whatever route happens to be on
/// top when the task finishes.
Future<T> withTaskProgress<T>(
  BuildContext context,
  String message,
  Future<T> Function() task,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final content = Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CircularProgressIndicator.adaptive(),
      const SizedBox(height: 16),
      Text(message, textAlign: TextAlign.center),
    ],
  );
  final route = Theme.of(context).platform == TargetPlatform.iOS
      ? ios.CupertinoDialogRoute<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => ios.CupertinoAlertDialog(content: content),
        )
      : DialogRoute<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(content: content),
        );
  unawaited(navigator.push<void>(route));
  try {
    return await task();
  } finally {
    if (route.isActive) navigator.removeRoute(route);
  }
}
