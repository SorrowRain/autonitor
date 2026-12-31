import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'webview_login_page.dart';

enum AccountLogin {
  browser,
  manual;

  static Future<AccountLogin?> choose(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final browserAvailable =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return AppChoices.show<AccountLogin>(
      context,
      title: l10n.choose_login_method,
      choices: [
        if (browserAvailable)
          AppChoice(value: browser, label: l10n.browser_login, icon: Icons.web),
        AppChoice(
          value: manual,
          label: l10n.manual_cookie,
          icon: Icons.edit_note,
        ),
      ],
    );
  }

  static Future<String?> openBrowser(BuildContext context) {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(
        // Reserve the iOS edge swipe for WKWebView's own history.
        fullscreenDialog: AppUi.isIOS,
        builder: (_) => const WebViewLoginPage(),
      ),
    );
  }
}
