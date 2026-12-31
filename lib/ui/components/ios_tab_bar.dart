import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTabBar;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A single native view for the bar, with no native page or navigation stack.
class IosTabBar extends StatefulWidget {
  const IosTabBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
    required this.titles,
    required this.brightness,
    required this.tint,
  }) : assert(titles.length == 4);

  final int selectedIndex;
  final ValueChanged<int> onTap;
  final List<String> titles;
  final Brightness brightness;
  final Color tint;

  @override
  State<IosTabBar> createState() => _IosTabBarState();
}

// The platform view stays full-width until UIKit finishes minimizing the bar.
enum _BarMode { expanded, minimizing, compact }

class _IosTabBarState extends State<IosTabBar> {
  static const _viewType = 'com.nl8526.autonitor/ios_tab_bar';
  static const _barHeight = 64.0;
  static const _compactWidth = 104.0;
  static const _tabs = [
    (
      id: 'home',
      icon: 'house',
      selectedIcon: 'house.fill',
      fallback: Icons.home_outlined,
    ),
    (
      id: 'search',
      icon: 'magnifyingglass',
      selectedIcon: 'magnifyingglass',
      fallback: Icons.search,
    ),
    (
      id: 'accounts',
      icon: 'person.2',
      selectedIcon: 'person.2.fill',
      fallback: Icons.people_alt_outlined,
    ),
    (
      id: 'settings',
      icon: 'gearshape',
      selectedIcon: 'gearshape.fill',
      fallback: Icons.settings_outlined,
    ),
  ];

  bool _supported = false;
  MethodChannel? _channel;
  ScrollNotificationObserverState? _observer;
  _BarMode _mode = _BarMode.expanded;
  double _dragDistance = 0;

  bool get _minimized => _mode != _BarMode.expanded;

  @override
  void initState() {
    super.initState();
    unawaited(_checkSupport());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observeScrolling();
  }

  // The enclosing Scaffold already observes its body's scroll notifications.
  // Only the native bar needs them. No page rebuilds are needed for scrolling.
  void _observeScrolling() {
    final enabled =
        _channel != null &&
        MediaQuery.viewInsetsOf(context).bottom == 0 &&
        !MediaQuery.accessibleNavigationOf(context) &&
        ModalRoute.isCurrentOf(context) != false;
    final next = enabled ? ScrollNotificationObserver.maybeOf(context) : null;
    if (next == _observer) return;
    _observer?.removeListener(_onScroll);
    _observer = next;
    next?.addListener(_onScroll);
    if (!enabled) _setMinimized(false);
  }

  void _onScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (event.depth != 0 || metrics.axisDirection != AxisDirection.down) return;
    if (event is ScrollStartNotification && event.dragDetails != null) {
      _dragDistance = 0;
    }
    if (event is! ScrollUpdateNotification || event.scrollDelta == null) return;

    final atStart = metrics.extentBefore <= 0;
    if (!atStart && (event.dragDetails == null || metrics.outOfRange)) return;
    // A drag or ballistic scroll can outlive a switch to another tab.
    final origin = event.context;
    if (origin == null || !origin.mounted || !Visibility.of(origin)) return;
    if (atStart) {
      _setMinimized(false);
      return;
    }
    final delta = event.scrollDelta!;
    if (delta == 0) return;
    if ((delta > 0) == _minimized) {
      _dragDistance = 0;
      return;
    }
    // Reveal faster than we hide, so a small reversal restores navigation.
    _dragDistance += delta.abs();
    if (_dragDistance >= (_minimized ? 12 : 32)) _setMinimized(!_minimized);
  }

  void _setMinimized(bool minimized) {
    _dragDistance = 0;
    final channel = _channel;
    if (channel == null || minimized == _minimized) return;
    setState(() => _mode = minimized ? _BarMode.minimizing : _BarMode.expanded);
    unawaited(_update(channel));
  }

  Future<void> _checkSupport() async {
    try {
      final supported = await const MethodChannel(
        _viewType,
      ).invokeMethod<bool>('isSupported');
      if (mounted && supported == true) setState(() => _supported = true);
    } on MissingPluginException {
      // Older Runner builds use Cupertino.
    } on PlatformException {
      // Keep the fallback usable if the capability query fails.
    }
  }

  Map<String, Object> get _configuration => {
    'items': [
      for (final (i, tab) in _tabs.indexed)
        {
          'id': tab.id,
          'title': widget.titles[i],
          'icon': tab.icon,
          'selectedIcon': tab.selectedIcon,
        },
    ],
    'selected': _tabs[widget.selectedIndex].id,
    'minimized': _minimized,
    'compactWidth': _compactWidth,
    'expandHint': MaterialLocalizations.of(context).collapsedIconTapHint,
    'dark': widget.brightness == Brightness.dark,
    'tint': widget.tint.toARGB32(),
  };

  void _onCreated(int id) {
    if (!mounted) return;
    final channel = MethodChannel('$_viewType/$id');
    channel.setMethodCallHandler(_onMethodCall);
    setState(() => _channel = channel);
    _observeScrolling();
    // Flutter may have changed the selection or locale while UIKit was creating the view.
    unawaited(_update(channel));
  }

  Future<void> _onMethodCall(MethodCall call) async {
    if (!mounted || _channel == null) return;
    if (call.method == 'didMinimize') {
      if (_mode == _BarMode.minimizing) {
        setState(() => _mode = _BarMode.compact);
      }
      return;
    }
    final interactive =
        ModalRoute.isCurrentOf(context) != false &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    switch (call.method) {
      case 'select':
        final index = _tabs.indexWhere((tab) => tab.id == call.arguments);
        if (index < 0) return;
        if (!interactive || _minimized) {
          // Ignore taps arriving after a push or keyboard transition and
          // restore the item that Flutter still considers selected.
          final channel = _channel;
          if (channel != null) await _update(channel);
          return;
        }
        widget.onTap(index);
      case 'expand':
        if (interactive) _setMinimized(false);
      default:
        throw MissingPluginException();
    }
  }

  @override
  void didUpdateWidget(IosTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      _mode = _BarMode.expanded;
      _dragDistance = 0;
    }
    final channel = _channel;
    if (channel != null &&
        (widget.selectedIndex != oldWidget.selectedIndex ||
            !listEquals(widget.titles, oldWidget.titles) ||
            widget.brightness != oldWidget.brightness ||
            widget.tint != oldWidget.tint)) {
      unawaited(_update(channel));
    }
  }

  Future<void> _update(MethodChannel channel) async {
    try {
      if (await channel.invokeMethod<bool>('update', _configuration) == true) {
        return;
      }
    } on MissingPluginException {
      // The native view is gone.
    } on PlatformException {
      // The native view could not apply the current state.
    }
    if (!mounted || _channel != channel) return;
    channel.setMethodCallHandler(null);
    _observer?.removeListener(_onScroll);
    _observer = null;
    setState(() {
      _supported = false;
      _channel = null;
    });
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep Cupertino interactive until UIKit actually creates the bar. Leave
    // nothing behind the native view once ready, so it samples the page below.
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final native = _channel != null;
    final compact = _mode == _BarMode.compact;
    // UIKit lays out its own bottom margin. Both states extend to the screen
    // edge, so minimizing never changes the bar's height or the list insets.
    final bottom = native && safeBottom < 20 ? 20.0 : safeBottom;
    return Offstage(
      offstage: MediaQuery.viewInsetsOf(context).bottom > 0,
      child: SizedBox(
        height: (native ? _barHeight : 50) + bottom,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!native)
              CupertinoTabBar(
                currentIndex: widget.selectedIndex,
                onTap: widget.onTap,
                activeColor: widget.tint,
                iconSize: 26,
                items: [
                  for (final (i, tab) in _tabs.indexed)
                    BottomNavigationBarItem(
                      icon: Icon(tab.fallback),
                      label: widget.titles[i],
                    ),
                ],
              ),
            if (_supported)
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                right: compact ? null : 0,
                width: compact ? _compactWidth : null,
                child: UiKitView(
                  viewType: _viewType,
                  creationParamsCodec: const StandardMessageCodec(),
                  creationParams: _configuration,
                  onPlatformViewCreated: _onCreated,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
