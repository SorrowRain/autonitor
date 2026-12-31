import 'dart:async';

import 'package:autonitor/ui/accounts/login_web_history.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';

class _Browser extends Fake implements InAppWebViewController {
  int index = 0;
  Completer<bool>? pendingBack;

  @override
  Future<bool> canGoBack() => pendingBack?.future ?? Future.value(index > 0);

  @override
  Future<bool> canGoForward() async => index < 2;

  @override
  Future<WebUri?> getUrl() async =>
      WebUri('https://example.org/login?step=$index');

  @override
  Future<void> goBack() async => index--;

  @override
  Future<void> goForward() async => index++;
}

void main() {
  late _Browser browser;
  late LoginWebHistory history;

  setUp(() {
    browser = _Browser();
    history = LoginWebHistory()..attach(browser);
    addTearDown(history.dispose);
  });

  test('web navigation stops at the first and last history entries', () async {
    await history.refresh();
    expect(history.host, 'example.org');
    expect(history.canGoBack, isFalse);
    await history.navigate(back: true);
    expect(browser.index, 0);
    await history.navigate(back: false);
    await history.navigate(back: false);
    expect(history.canGoForward, isFalse);
    await history.navigate(back: true);
    expect(browser.index, 1);
    expect(history.canGoForward, isTrue);
  });

  test(
    'a delayed response cannot overwrite a newer SPA history event',
    () async {
      final old = browser.pendingBack = Completer<bool>();
      final earlier = history.refresh();
      browser
        ..pendingBack = null
        ..index = 2;
      await history.refresh();
      old.complete(false);
      await earlier;
      expect(history.canGoBack, isTrue);
      expect(history.canGoForward, isFalse);
    },
  );

  test(
    'history is rechecked after a redirect and double taps are ignored',
    () async {
      browser.index = 2;
      await history.refresh();
      final pending = browser.pendingBack = Completer<bool>();
      final first = history.navigate(back: true);
      await history.navigate(back: true);
      browser.pendingBack = null;
      pending.complete(true);
      await first;
      expect(browser.index, 1);
      browser.index = 0;
      await history.navigate(back: true);
      expect(browser.index, 0);
      expect(history.canGoBack, isFalse);
    },
  );
}
