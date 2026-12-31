import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Mirrors WKWebView's history. Never replays login URLs or pops a Flutter route.
class LoginWebHistory extends ChangeNotifier {
  InAppWebViewController? _controller;
  int _revision = 0;
  Timer? _pending;
  bool _back = false;
  bool _forward = false;
  String _host = '';

  bool get canGoBack => _pending == null && _back;
  bool get canGoForward => _pending == null && _forward;
  String get host => _host;

  void _clearPending() {
    _pending?.cancel();
    _pending = null;
  }

  void attach(InAppWebViewController controller) {
    _clearPending();
    _back = _forward = false;
    _host = '';
    _controller = controller;
    _revision++;
  }

  // History API events can arrive while a previous query is still in flight.
  Future<void> refresh({bool navigationEvent = false}) async {
    final controller = _controller;
    if (controller == null) return;
    final revision = ++_revision;
    try {
      final (back, forward, url) = await (
        controller.canGoBack(),
        controller.canGoForward(),
        controller.getUrl(),
      ).wait;
      if (revision != _revision) return;
      _back = back;
      _forward = forward;
      _host = url?.host ?? '';
    } catch (_) {
      if (revision != _revision) return;
      _back = _forward = false;
      _host = '';
    }
    if (navigationEvent) _clearPending();
    notifyListeners();
  }

  Future<void> navigate({required bool back}) async {
    final controller = _controller;
    if (controller == null || !(back ? canGoBack : canGoForward)) return;
    // WKWebView acknowledges the command before the history changes. Hold both
    // buttons until a history, finish or error event, with a fallback for a
    // navigation that was silently dropped. A late check must not issue it.
    _revision++;
    final pending = _pending = Timer(const Duration(seconds: 3), () {
      _pending = null;
      notifyListeners();
      unawaited(refresh());
    });
    notifyListeners();
    try {
      final allowed = await (back
          ? controller.canGoBack()
          : controller.canGoForward());
      if (_pending != pending) return;
      if (allowed) {
        await (back ? controller.goBack() : controller.goForward());
        return;
      }
    } catch (_) {
      // WebKit can replace the current item during a login redirect.
    }
    if (_pending == pending) await refresh(navigationEvent: true);
  }

  @override
  void dispose() {
    _clearPending();
    _controller = null;
    _revision++;
    super.dispose();
  }
}
