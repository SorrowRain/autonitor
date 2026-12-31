import 'package:autonitor/services/log_service.dart';
import 'package:autonitor/utils/login_cookies.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'login_web_history.dart';

part 'webview_login_page_ios.dart';

class WebViewLoginPage extends StatefulWidget {
  const WebViewLoginPage({super.key});

  @override
  State<WebViewLoginPage> createState() => _WebViewLoginPageState.adaptive();
}

class _WebViewLoginPageState extends State<WebViewLoginPage> {
  _WebViewLoginPageState();

  factory _WebViewLoginPageState.adaptive() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _IOSWebViewLoginPageState();
    }
    return _WebViewLoginPageState();
  }

  final Uri _url = Uri.parse('https://x.com/login');
  final CookieManager _cookieManager = CookieManager.instance();

  bool _hasFoundAuthTokenInLastCheck = false;
  bool _checking = false;

  bool get _ready => true;
  VoidCallback? get _done => _ready && !_checking ? _onLoginComplete : null;

  // Read the route itself: the inherited isCurrent flag may still describe
  // the previous frame just after the confirmation dialog was dismissed.
  bool get _isCurrent => mounted && ModalRoute.of(context)?.isCurrent == true;

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _onLoginComplete() async {
    if (!_isCurrent || !_ready || _checking) return;
    setState(() => _checking = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      final cookies = dedupeCookies(
        await _cookieManager.getCookies(url: WebUri('https://x.com')),
      );
      if (!_isCurrent || !_ready) return;
      final missing = missingLoginCookies(cookies);
      _hasFoundAuthTokenInLastCheck = !missing.contains('auth_token');
      if (cookies.isEmpty) {
        _showError(l10n.no_cookie_found);
      } else if (!_hasFoundAuthTokenInLastCheck) {
        _showError(l10n.no_auth_token_found);
      } else if (missing.isNotEmpty) {
        _showError(l10n.login_cookies_incomplete(missing.join(', ')));
      } else {
        final header = cookieHeader(cookies);
        final confirmed = await _confirmLogin(
          l10n,
          SelectableText(header, style: const TextStyle(fontSize: 12)),
        );
        if (confirmed == true && mounted && _isCurrent) {
          Navigator.pop(context, header);
        }
      }
    } catch (error, stack) {
      logger.e('Could not complete login', error: error, stackTrace: stack);
      if (_isCurrent) _showError(l10n.browser_login_error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<bool?> _confirmLogin(AppLocalizations l10n, Widget preview) {
    return showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.cookie),
        content: SingleChildScrollView(child: preview),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _appBar(AppLocalizations l10n) {
    return AppBar(
      title: Text(l10n.browser_login),
      actions: [
        if (_hasFoundAuthTokenInLastCheck)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Tooltip(
              message: l10n.found_auth_token_last_check,
              child: const Icon(Icons.check_circle, color: Colors.green),
            ),
          ),
        TextButton(onPressed: _done, child: Text(l10n.im_logged_in)),
      ],
    );
  }

  Widget _browser(AppLocalizations l10n) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri.uri(_url)),
      onWebViewCreated: (_) async {
        await _cookieManager.removeSessionCookies();
        await InAppWebViewController.clearAllCache();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: _appBar(l10n),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: _checking,
            child: ExcludeFocus(excluding: _checking, child: _browser(l10n)),
          ),
          // Keep the spinner inside the page so errors never pop a route.
          if (_checking)
            Semantics(
              liveRegion: true,
              label: l10n.fetching_resources,
              child: const AbsorbPointer(
                child: ColoredBox(
                  color: Colors.black26,
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
