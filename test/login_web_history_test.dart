import 'dart:async';

import 'package:autonitor/ui/accounts/login_web_history.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';

class _Browser extends Fake implements InAppWebViewController {
  int index = 0;
  int commands = 0;
  bool deferChange = false;
  bool failCommand = false;
  Completer<bool>? pendingBack;

  @override
  Future<bool> canGoBack() => pendingBack?.future ?? Future.value(index > 0);

  @override
  Future<bool> canGoForward() async => index < 2;

  @override
  Future<WebUri?> getUrl() async =>
      WebUri('https://example.org/login?step=$index');

  @override
  Future<void> goBack() async {
    commands++;
    if (failCommand) throw StateError('Navigation interrupted');
    if (!deferChange) index--;
  }

  @override
  Future<void> goForward() async {
    commands++;
    if (!deferChange) index++;
  }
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
    await history.refresh(navigationEvent: true);
    await history.navigate(back: false);
    await history.refresh(navigationEvent: true);
    expect(history.canGoForward, isFalse);
    await history.navigate(back: true);
    await history.refresh(navigationEvent: true);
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
      await history.refresh(navigationEvent: true);
      expect(browser.index, 1);
      browser.index = 0;
      await history.navigate(back: true);
      expect(browser.index, 0);
      expect(history.canGoBack, isFalse);
    },
  );

  test(
    'command acknowledgement and resume do not unlock a pending navigation',
    () async {
      browser
        ..index = 1
        ..deferChange = true;
      await history.refresh();
      await history.navigate(back: true);
      // App resumed but WebKit has not changed history.
      await history.refresh();
      expect(history.canGoBack, isFalse);
      expect(history.canGoForward, isFalse);
      await history.navigate(back: true);
      await history.navigate(back: false);
      expect(browser.commands, 1);

      browser.index = 0;
      await history.refresh(navigationEvent: true);
      expect(history.canGoBack, isFalse);
      expect(history.canGoForward, isTrue);
    },
  );

  test('a failed command or cancellation unlocks unchanged history', () async {
    browser
      ..index = 1
      ..failCommand = true;
    await history.refresh();
    await history.navigate(back: true);
    expect(history.canGoBack, isTrue);
    browser.deferChange = true;
    await history.navigate(back: false);
    expect(history.canGoForward, isFalse);
    await history.refresh(navigationEvent: true);
    expect(history.canGoForward, isTrue);
  });

  testWidgets(
    'missing events time out and a late check cannot issue a command',
    (tester) async {
      browser.index = 1;
      await history.refresh();
      await history.navigate(back: false);
      expect(history.canGoBack, isFalse);
      await tester.pump(const Duration(seconds: 4));
      expect(history.canGoBack, isTrue);
      expect(history.canGoForward, isFalse);

      final pending = browser.pendingBack = Completer<bool>();
      final lateCheck = history.navigate(back: true);
      browser.pendingBack = null;
      await tester.pump(const Duration(seconds: 4));
      pending.complete(true);
      await lateCheck;
      expect(browser.commands, 1);
      expect(history.canGoBack, isTrue);
    },
  );

  test('replacing the web view invalidates a pending command', () async {
    browser.index = 1;
    await history.refresh();
    final pending = browser.pendingBack = Completer<bool>();
    final first = history.navigate(back: true);
    history.attach(_Browser());
    pending.complete(true);
    await first;
    expect(browser.commands, 0);
    expect(history.host, isEmpty);
    await history.refresh();
    expect(history.canGoForward, isTrue);
  });
}
