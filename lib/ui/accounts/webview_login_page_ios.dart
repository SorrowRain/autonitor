part of 'webview_login_page.dart';

enum _DocumentState { loading, ready, failed, interrupted }

class _IOSWebViewLoginPageState extends _WebViewLoginPageState
    with WidgetsBindingObserver {
  final _history = LoginWebHistory();
  late InAppWebViewController _controller;

  bool _storeCleared = false;
  bool _canReload = false;
  _DocumentState _document = _DocumentState.loading;

  @override
  bool get _ready => _document == _DocumentState.ready;
  bool get _loadFailed => _document == _DocumentState.failed;
  bool get _canRetry => _loadFailed || _document == _DocumentState.interrupted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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

  Future<void> _onWebViewCreated(InAppWebViewController controller) async {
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

  @override
  Future<bool?> _confirmLogin(AppLocalizations l10n, Widget preview) {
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

  @override
  PreferredSizeWidget _appBar(AppLocalizations l10n) {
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
        onPressed: _done,
        child: Text(
          l10n.browser_done,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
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
  Widget _browser(AppLocalizations l10n) {
    final webView = InAppWebView(
      initialSettings: InAppWebViewSettings(
        allowsBackForwardNavigationGestures: true,
      ),
      onWebViewCreated: _onWebViewCreated,
      onLoadStart: (_, _) {
        if (_storeCleared && _canRetry) _setDocument(_DocumentState.loading);
      },
      onLoadStop: _onLoadStop,
      onReceivedError: (_, request, error) => _onLoadError(request, error),
      onReceivedHttpError: (_, request, _) => _onLoadError(request),
      onUpdateVisitedHistory: (_, _, _) =>
          _history.refresh(navigationEvent: true),
    );
    return SafeArea(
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
    );
  }
}
