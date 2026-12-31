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
    required this.minimized,
    required this.onExpand,
    required this.titles,
    required this.brightness,
    required this.tint,
  }) : assert(titles.length == 4);

  final int selectedIndex;
  final ValueChanged<int> onTap;
  final bool minimized;
  final VoidCallback onExpand;
  final List<String> titles;
  final Brightness brightness;
  final Color tint;

  @override
  State<IosTabBar> createState() => _IosTabBarState();
}

class _IosTabBarState extends State<IosTabBar> {
  static const _viewType = 'com.nl8526.autonitor/ios_tab_bar';
  static const _barHeight = 64.0;
  static const _buttonInset = 20.0;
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
  bool _compactFrame = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkSupport());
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
    'minimized': widget.minimized,
    'buttonInset': _buttonInset,
    'buttonSize': _barHeight,
    'expandHint': MaterialLocalizations.of(context).collapsedIconTapHint,
    'dark': widget.brightness == Brightness.dark,
    'tint': widget.tint.toARGB32(),
  };

  void _onCreated(int id) {
    final channel = MethodChannel('$_viewType/$id');
    channel.setMethodCallHandler(_onMethodCall);
    setState(() {
      _channel = channel;
      _compactFrame = widget.minimized;
    });
    // Flutter may have changed the selection or locale while UIKit was creating the view.
    unawaited(_update(channel));
  }

  Future<void> _onMethodCall(MethodCall call) async {
    if (!mounted) return;
    if (call.method == 'didMinimize') {
      // Keep the full width for the exit animation, then release the list's
      // hit area to the right of the button, including vertical drags.
      if (widget.minimized && !_compactFrame) {
        setState(() => _compactFrame = true);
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
        if (!interactive || widget.minimized) {
          // Ignore taps arriving after a push or keyboard transition and
          // restore the item that Flutter still considers selected.
          final channel = _channel;
          if (channel != null) await _update(channel);
          return;
        }
        widget.onTap(index);
      case 'expand':
        if (interactive && widget.minimized) widget.onExpand();
      default:
        throw MissingPluginException();
    }
  }

  @override
  void didUpdateWidget(IosTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.minimized) _compactFrame = false;
    final channel = _channel;
    if (channel != null &&
        (widget.selectedIndex != oldWidget.selectedIndex ||
            widget.minimized != oldWidget.minimized ||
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
    setState(() {
      _supported = false;
      _channel = null;
    });
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep Cupertino interactive until UIKit actually creates the bar. Leave
    // nothing behind the native view once ready, so it samples the page below.
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final native = _channel != null;
    final compact = native && _compactFrame;
    // UIKit includes a bottom margin even when its frame ends above the
    // home indicator. Extend the expanded bar all the way to the screen edge.
    final bottom = native && safeBottom < 20 ? 20.0 : safeBottom;
    return SizedBox(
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
              bottom: compact ? bottom : 0,
              left: compact ? _buttonInset : 0,
              right: compact ? null : 0,
              width: compact ? _barHeight : null,
              child: UiKitView(
                viewType: _viewType,
                creationParamsCodec: const StandardMessageCodec(),
                creationParams: _configuration,
                onPlatformViewCreated: _onCreated,
              ),
            ),
        ],
      ),
    );
  }
}
