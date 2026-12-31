import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Mirrors WKWebView's history. Never replays login URLs or pops a Flutter route.
class LoginWebHistory extends ChangeNotifier {
  InAppWebViewController? _controller;
  int _revision = 0;
  bool _navigating = false;
  bool _back = false;
  bool _forward = false;
  String _host = '';

  bool get canGoBack => !_navigating && _back;
  bool get canGoForward => !_navigating && _forward;
  String get host => _host;

  void attach(InAppWebViewController controller) {
    _controller = controller;
    _revision++;
  }

  // History API events can arrive while a previous query is still in flight.
  Future<void> refresh() async {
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
    notifyListeners();
  }

  Future<void> navigate({required bool back}) async {
    final controller = _controller;
    if (controller == null || !(back ? canGoBack : canGoForward)) return;
    _navigating = true;
    notifyListeners();
    try {
      final allowed = await (back
          ? controller.canGoBack()
          : controller.canGoForward());
      if (!allowed || controller != _controller) return;
      if (back) {
        await controller.goBack();
      } else {
        await controller.goForward();
      }
    } catch (_) {
      // WebKit can replace the current item during a login redirect.
    } finally {
      _navigating = false;
      await refresh();
    }
  }

  @override
  void dispose() {
    _controller = null;
    _revision++;
    super.dispose();
  }
}
