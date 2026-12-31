import 'package:autonitor/services/log_service.dart';
import 'package:autonitor/utils/login_cookies.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'login_web_history.dart';

enum _DocumentState { loading, ready, failed, interrupted }

class WebViewLoginPage extends StatefulWidget {
  const WebViewLoginPage({super.key});

  @override
  State<WebViewLoginPage> createState() => _WebViewLoginPageState();
}

class _WebViewLoginPageState extends State<WebViewLoginPage>
    with WidgetsBindingObserver {
  final Uri _url = Uri.parse('https://x.com/login');
  final CookieManager _cookieManager = CookieManager.instance();
  final _history = LoginWebHistory();
  final _isIOS = defaultTargetPlatform == TargetPlatform.iOS;
  late InAppWebViewController _controller;

  bool _hasFoundAuthTokenInLastCheck = false;
  bool _checking = false;
  bool _storeCleared = false;
  bool _canReload = false;
  _DocumentState _document = _DocumentState.loading;

  bool get _ready => !_isIOS || _document == _DocumentState.ready;
  bool get _loadFailed => _document == _DocumentState.failed;
  bool get _canRetry => _loadFailed || _document == _DocumentState.interrupted;

  @override
  void initState() {
    super.initState();
    if (_isIOS) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _history.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _history.dispose();
    super.dispose();
  }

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
        final confirmed = await _confirmLogin(l10n, header);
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

  Future<bool?> _confirmLogin(AppLocalizations l10n, String header) {
    final preview = SelectableText(
      header,
      style: const TextStyle(fontSize: 12),
    );
    if (_isIOS) {
      return ios.showCupertinoDialog<bool>(
        context: context,
        builder: (dialog) => ios.CupertinoAlertDialog(
          title: Text(l10n.cookie),
          content: preview,
          actions: [
            ios.CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.cancel),
            ),
            ios.CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l10n.ok),
            ),
          ],
        ),
      );
    }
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

  Future<void> _onWebViewCreated(InAppWebViewController controller) async {
    if (!_isIOS) {
      await _cookieManager.removeSessionCookies();
      await InAppWebViewController.clearAllCache();
      return;
    }
    _controller = controller;
    _history.attach(controller);
    _storeCleared = _canReload = false;
    await _loadDocument();
  }

  void _setDocument(_DocumentState state) {
    if (mounted && _document != state) setState(() => _document = state);
  }

  Future<void> _loadDocument() async {
    final controller = _controller;
    _setDocument(_DocumentState.loading);
    try {
      // Reset once before the first request. Never clear a login in progress
      // or reconstruct a failed redirect URL when the user retries.
      if (!_storeCleared) {
        await WebStorageManager.instance().removeDataModifiedSince(
          dataTypes: WebsiteDataType.ALL,
          date: DateTime.fromMillisecondsSinceEpoch(0),
        );
        if (!mounted || controller != _controller) return;
        _storeCleared = true;
        if (!_isCurrent) {
          _setDocument(_DocumentState.interrupted);
          return;
        }
      }
      if (_canReload) {
        await controller.reload();
      } else {
        await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(_url)));
      }
    } catch (error, stack) {
      logger.e(
        'Could not start browser login',
        error: error,
        stackTrace: stack,
      );
      if (controller == _controller) _setDocument(_DocumentState.failed);
    }
  }

  void _onLoadStop(InAppWebViewController _, WebUri? url) {
    if (!mounted) return;
    _history.refresh(navigationEvent: true);
    // A main-frame HTTP error can also finish loading its error document.
    if (_storeCleared && !_loadFailed && url?.host.isNotEmpty == true) {
      _canReload = true;
      _setDocument(_DocumentState.ready);
    }
  }

  void _onLoadError(WebResourceRequest request, [WebResourceError? error]) {
    if (!mounted || !_storeCleared || request.isForMainFrame != true) return;
    _history.refresh(navigationEvent: true);
    if (error?.type == WebResourceErrorType.CANCELLED) {
      // Redirects and cancelled swipes aren't errors. If the initial request
      // never gets a replacement, leave a way to refresh the blank page.
      if (_document == _DocumentState.loading) {
        _setDocument(_DocumentState.interrupted);
      }
      return;
    }
    _setDocument(_DocumentState.failed);
  }

  PreferredSizeWidget _appBar(AppLocalizations l10n) {
    final done = _ready && !_checking ? _onLoginComplete : null;
    if (_isIOS) {
      return ios.CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        automaticallyImplyLeading: false,
        leading: ios.CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            if (_isCurrent) Navigator.pop(context);
          },
          child: Icon(Icons.close_rounded, semanticLabel: l10n.close),
        ),
        middle: Text(l10n.browser_login),
        trailing: ios.CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: done,
          child: Text(
            l10n.browser_done,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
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
        TextButton(onPressed: done, child: Text(l10n.im_logged_in)),
      ],
    );
  }

  Widget _webToolbar(AppLocalizations l10n) {
    return ListenableBuilder(
      listenable: _history,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          Row(
            children: [
              ios.CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _history.canGoBack
                    ? () => _history.navigate(back: true)
                    : null,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 21,
                  semanticLabel: l10n.browser_back,
                ),
              ),
              Expanded(
                child: Text(
                  _history.host,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              ios.CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _history.canGoForward
                    ? () => _history.navigate(back: false)
                    : null,
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 21,
                  semanticLabel: l10n.browser_forward,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final webView = InAppWebView(
      initialUrlRequest: _isIOS ? null : URLRequest(url: WebUri.uri(_url)),
      initialSettings: _isIOS
          ? InAppWebViewSettings(allowsBackForwardNavigationGestures: true)
          : null,
      onWebViewCreated: _onWebViewCreated,
      onLoadStart: _isIOS
          ? (_, _) {
              if (_storeCleared && _canRetry) {
                _setDocument(_DocumentState.loading);
              }
            }
          : null,
      onLoadStop: _isIOS ? _onLoadStop : null,
      onReceivedError: _isIOS
          ? (_, request, error) => _onLoadError(request, error)
          : null,
      onReceivedHttpError: _isIOS
          ? (_, request, _) => _onLoadError(request)
          : null,
      onUpdateVisitedHistory: _isIOS
          ? (_, _, _) => _history.refresh(navigationEvent: true)
          : null,
    );
    final content = _isIOS
        ? SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(child: webView),
                if (_canRetry)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        if (_loadFailed)
                          Expanded(child: Text(l10n.browser_login_error))
                        else
                          const Spacer(),
                        ios.CupertinoButton(
                          onPressed: () {
                            if (_canRetry && !_checking && _isCurrent) {
                              _loadDocument();
                            }
                          },
                          child: Text(l10n.refresh),
                        ),
                      ],
                    ),
                  ),
                _webToolbar(l10n),
              ],
            ),
          )
        : webView;
    return Scaffold(
      appBar: _appBar(l10n),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: _checking,
            child: ExcludeFocus(excluding: _checking, child: content),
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
