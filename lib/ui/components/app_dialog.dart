import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

/// Shared action order, default button, dismiss behavior and input styling.
abstract final class AppDialog {
  static Future<bool?> confirm(
    BuildContext context, {
    required String title,
    required Widget content,
    required String cancel,
    required String accept,
    bool destructive = false,
  }) {
    if (AppUi.isIOS) {
      return ios.showCupertinoDialog<bool>(
        context: context,
        builder: (dialog) => ios.CupertinoAlertDialog(
          title: Text(title),
          content: content,
          actions: [
            ios.CupertinoDialogAction(
              isDefaultAction: destructive,
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(cancel),
            ),
            ios.CupertinoDialogAction(
              isDefaultAction: !destructive,
              isDestructiveAction: destructive,
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(accept),
            ),
          ],
        ),
      );
    }
    return showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(cancel),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(dialog).colorScheme.error,
                    foregroundColor: Theme.of(dialog).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(accept),
          ),
        ],
      ),
    );
  }

  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    required String hint,
    required String placeholder,
    required String cancel,
    required String accept,
    String prefix = '',
  }) async {
    var value = '';
    final confirmed = await confirm(
      context,
      title: title,
      cancel: cancel,
      accept: accept,
      content: AppUi.isIOS
          ? Builder(
              builder: (dialog) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(hint, style: AppType.footnote),
                  const SizedBox(height: AppMetrics.smallGap),
                  ios.CupertinoTextField(
                    autofocus: true,
                    autocorrect: false,
                    placeholder: '$prefix$placeholder',
                    onChanged: (text) => value = text,
                    onSubmitted: (text) {
                      value = text;
                      Navigator.pop(dialog, true);
                    },
                  ),
                ],
              ),
            )
          : TextField(
              autofocus: true,
              onChanged: (text) => value = text,
              decoration: InputDecoration(
                prefixText: prefix,
                hintText: placeholder,
                helperText: hint,
              ),
            ),
    );
    return confirmed == true ? value : null;
  }
}
