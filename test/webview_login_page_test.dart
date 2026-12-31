import 'dart:async';

import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/ui/accounts/webview_login_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _WebView extends PlatformInAppWebViewWidget {
  _WebView(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const Text('Web content');

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      throw UnimplementedError();

  @override
  void dispose() {}
}

class _Store extends PlatformWebStorageManager {
  _Store()
    : super.implementation(const PlatformWebStorageManagerCreationParams());

  int resets = 0;
  bool failReset = false;

  @override
  Future<void> removeDataModifiedSince({
    required Set<WebsiteDataType> dataTypes,
    required DateTime date,
  }) async {
    resets++;
    if (failReset) throw StateError('Reset failed');
  }
}

class _Cookies extends PlatformCookieManager {
  _Cookies()
    : super.implementation(const PlatformCookieManagerCreationParams());
  int reads = 0;
  late Completer<List<Cookie>> result;

  @override
  Future<List<Cookie>> getCookies({
    required WebUri url,
    PlatformInAppWebViewController? iosBelow11WebViewController,
    PlatformInAppWebViewController? webViewController,
  }) {
    reads++;
    return result.future;
  }
}

class _Plugin extends InAppWebViewPlatform {
  final store = _Store();
  final cookies = _Cookies();

  @override
  PlatformCookieManager createPlatformCookieManager(
    PlatformCookieManagerCreationParams params,
  ) => cookies;

  @override
  PlatformWebStorageManager createPlatformWebStorageManager(
    PlatformWebStorageManagerCreationParams params,
  ) => store;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) => _WebView(params);
}

class _Browser extends Fake implements InAppWebViewController {
  final loads = <String>[];
  int reloads = 0;
  int historyIndex = 2;

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async => loads.add(urlRequest.url.toString());

  @override
  Future<void> reload() async => reloads++;

  @override
  Future<bool> canGoBack() async => historyIndex > 0;
  @override
  Future<bool> canGoForward() async => historyIndex < 2;
  @override
  Future<void> goBack() async => historyIndex--;
  @override
  Future<void> goForward() async => historyIndex++;
  @override
  Future<WebUri?> getUrl() async => WebUri('https://x.com/login');
}

void main() {
  final plugin = _Plugin();
  final url = WebUri('https://x.com/login');
  final request = WebResourceRequest(url: url, isForMainFrame: true);
  final offline = WebResourceError(
    type: WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
    description: 'offline',
  );
  final cancelled = WebResourceError(
    type: WebResourceErrorType.CANCELLED,
    description: 'cancelled',
  );
  final iosOnly = TargetPlatformVariant.only(TargetPlatform.iOS);
  const bothPlatforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });
  final validCookies = [
    Cookie(name: 'auth_token', value: 'token'),
    Cookie(name: 'ct0', value: 'csrf'),
    Cookie(name: 'twid', value: 'id'),
  ];
  late _Browser browser;
  late PlatformInAppWebViewWidgetCreationParams events;
  late Future<String?> loginResult;

  setUp(() {
    InAppWebViewPlatform.instance = plugin;
    plugin.store
      ..failReset = false
      ..resets = 0;
    plugin.cookies.reads = 0;
    browser = _Browser();
  });

  Future<void> start(WidgetTester tester) async {
    plugin.cookies.result = Completer<List<Cookie>>();
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [AppLocalizations.delegate],
        home: SizedBox.shrink(),
      ),
    );
    loginResult = tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<String>(builder: (_) => const WebViewLoginPage()),
        );
    await tester.pumpAndSettle();
    events = tester
        .widget<InAppWebView>(find.byType(InAppWebView))
        .platform
        .params;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      events.onWebViewCreated!(browser);
    }
    await tester.pump();
    await tester.pump(Duration.zero);
  }

  VoidCallback? done(WidgetTester tester) =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? tester
            .widget<ios.CupertinoButton>(
              find.widgetWithText(ios.CupertinoButton, 'Done'),
            )
            .onPressed
      : tester.widget<TextButton>(find.byType(TextButton)).onPressed;

  testWidgets(
    'a failed reset blocks login and retries before the first request',
    (tester) async {
      plugin.store.failReset = true;
      await start(tester);
      expect(events.initialUrlRequest, isNull);
      expect(
        events.initialSettings?.allowsBackForwardNavigationGestures,
        isTrue,
      );
      expect(browser.loads, isEmpty);
      expect(done(tester), isNull);
      plugin.store.failReset = false;
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      expect(plugin.store.resets, 2);
      expect(browser.loads, [url.toString()]);
      expect(done(tester), isNull);
      events.onReceivedError!(browser, request, offline);
      await tester.pump();
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      expect(plugin.store.resets, 2);
      expect(browser.loads, [url.toString(), url.toString()]);
      events.onLoadStop!(browser, url);
      await tester.pump();
      expect(done(tester), isNotNull);
    },
    variant: iosOnly,
  );

  testWidgets(
    'an interrupted first load can recover without reporting a login error',
    (tester) async {
      await start(tester);
      events.onReceivedError!(browser, request, cancelled);
      await tester.pump();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(WebViewLoginPage)),
      )!;
      expect(find.text(l10n.browser_login_error), findsNothing);
      expect(find.text(l10n.refresh), findsOneWidget);
      expect(done(tester), isNull);
      events.onLoadStart!(browser, url);
      events.onLoadStop!(browser, url);
      await tester.pump();
      expect(find.text(l10n.refresh), findsNothing);
      expect(done(tester), isNotNull);
    },
    variant: iosOnly,
  );

  testWidgets(
    'ignore subframes and cancellations, recover a failed document in place',
    (tester) async {
      await start(tester);
      events.onLoadStop!(browser, url);
      events.onReceivedError!(
        browser,
        WebResourceRequest(url: url, isForMainFrame: false),
        offline,
      );
      events.onReceivedError!(browser, request, cancelled);
      await tester.pump();
      expect(find.text('Refresh'), findsNothing);
      expect(done(tester), isNotNull);
      events.onReceivedHttpError!(
        browser,
        request,
        WebResourceResponse(statusCode: 503),
      );
      events.onLoadStop!(browser, url);
      await tester.pump();
      expect(done(tester), isNull);
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      expect(browser.reloads, 1);
      expect(plugin.store.resets, 1);
      expect(browser.loads, hasLength(1));
      expect(done(tester), isNull);
      events.onLoadStop!(browser, url);
      await tester.pump();
      expect(done(tester), isNotNull);
    },
    variant: iosOnly,
  );

  testWidgets(
    'cookie lookup is exclusive and hides the underlying browser from accessibility',
    (tester) async {
      await start(tester);
      if (defaultTargetPlatform == TargetPlatform.android) {
        expect(events.initialUrlRequest?.url, url);
        expect(events.onReceivedError, isNull);
        expect(events.onReceivedHttpError, isNull);
      }
      events.onLoadStop?.call(browser, url);
      await tester.pump();
      final confirm = done(tester)!;
      expect(find.semantics.byLabel('Web content'), findsOne);
      confirm();
      confirm();
      await tester.pump();
      expect(plugin.cookies.reads, 1);
      expect(find.semantics.byLabel('Web content'), findsNothing);
      expect(find.semantics.byLabel('Fetching resources'), findsOne);
      plugin.cookies.result.complete([]);
      await tester.pump();
      await tester.pump();
      expect(find.semantics.byLabel('Web content'), findsOne);
      expect(done(tester), isNotNull);
    },
    variant: bothPlatforms,
  );

  testWidgets(
    'cancel keeps the browser open and confirmation returns the cookie header',
    (tester) async {
      await start(tester);
      events.onLoadStop?.call(browser, url);
      await tester.pump();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(WebViewLoginPage)),
      )!;
      plugin.cookies.result.complete(validCookies);
      Future<void> openDialog() async {
        done(tester)!();
        await tester.pump();
        // The progress indicator keeps animating behind the dialog.
        await tester.pump(const Duration(milliseconds: 500));
      }

      await openDialog();
      expect(
        find.byType(
          defaultTargetPlatform == TargetPlatform.iOS
              ? ios.CupertinoAlertDialog
              : AlertDialog,
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(InAppWebView), findsOneWidget);
      await openDialog();
      await tester.tap(find.text(l10n.ok));
      await tester.pumpAndSettle();
      expect(find.byType(WebViewLoginPage), findsNothing);
      expect(await loginResult, 'auth_token=token; ct0=csrf; twid=id');
    },
    variant: bothPlatforms,
  );

  testWidgets('a failed document invalidates an in-flight cookie check', (
    tester,
  ) async {
    await start(tester);
    events.onLoadStop!(browser, url);
    await tester.pump();
    done(tester)!();
    events.onReceivedError!(browser, request, offline);
    plugin.cookies.result.complete(validCookies);
    await tester.pump();
    await tester.pump();
    expect(find.byType(ios.CupertinoAlertDialog), findsNothing);
    expect(done(tester), isNull);
    expect(find.text('Refresh'), findsOneWidget);
  }, variant: iosOnly);

  testWidgets(
    'the toolbar follows multiple WebKit history changes without leaving login',
    (tester) async {
      await start(tester);
      events.onLoadStop!(browser, url);
      await tester.pumpAndSettle();
      final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
      final forward = find.byIcon(Icons.arrow_forward_ios_rounded);
      for (final index in [1, 0, 1, 2]) {
        await tester.tap(index < browser.historyIndex ? back : forward);
        await tester.pump();
        expect(browser.historyIndex, index);
        events.onUpdateVisitedHistory!(browser, url, false);
        await tester.pumpAndSettle();
      }
      expect(find.byType(WebViewLoginPage), findsOneWidget);
      expect(browser.loads, hasLength(1));
    },
    variant: iosOnly,
  );

  testWidgets(
    'close exits the browser even with history and a pending cookie check',
    (tester) async {
      await start(tester);
      events.onLoadStop!(browser, url);
      await tester.pump();
      done(tester)!();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close_rounded));
      plugin.cookies.result.complete(validCookies);
      await tester.pumpAndSettle();
      expect(find.byType(ios.CupertinoAlertDialog), findsNothing);
      expect(find.byType(WebViewLoginPage), findsNothing);
      expect(await loginResult, isNull);
    },
    variant: iosOnly,
  );
}
