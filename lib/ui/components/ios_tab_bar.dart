import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTabBar;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _viewType = 'com.nl8526.autonitor/ios_tab_bar';
const _margin = 21.0;
const _diameter = 62.0;
const _tabs = [
  (
    id: 'home',
    icon: 'house',
    selected: 'house.fill',
    fallback: Icons.home_outlined,
  ),
  (
    id: 'search',
    icon: 'magnifyingglass',
    selected: 'magnifyingglass',
    fallback: Icons.search,
  ),
  (
    id: 'accounts',
    icon: 'person.2',
    selected: 'person.2.fill',
    fallback: Icons.people_alt_outlined,
  ),
  (
    id: 'settings',
    icon: 'gearshape',
    selected: 'gearshape.fill',
    fallback: Icons.settings_outlined,
  ),
];

/// The scaffold owns navigation. This bar only adapts its presentation.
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

  Widget get _fallback => CupertinoTabBar(
    currentIndex: selectedIndex,
    onTap: onTap,
    activeColor: tint,
    iconSize: 26,
    items: [
      for (final (index, item) in _tabs.indexed)
        BottomNavigationBarItem(
          icon: Icon(item.fallback),
          label: titles[index],
        ),
    ],
  );

  @override
  State<IosTabBar> createState() => _IosTabBarState();
}

class _IosTabBarState extends State<IosTabBar> {
  bool _supported = false;

  @override
  void initState() {
    super.initState();
    unawaited(_probe());
  }

  Future<void> _probe() async {
    try {
      const channel = MethodChannel(_viewType);
      final supported = await channel.invokeMethod<bool>('isSupported');
      if (mounted && supported == true) setState(() => _supported = true);
    } on MissingPluginException {
      // Older Runner builds use Cupertino.
    } on PlatformException {
      // Keep Cupertino available when UIKit cannot supply the bar.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: MediaQuery.viewInsetsOf(context).bottom > 0,
      child: !_supported
          ? widget._fallback
          : LayoutBuilder(
              builder: (context, bounds) => _NativeCapsule(
                tabs: widget,
                expandedWidth: math.max(
                  _diameter,
                  bounds.maxWidth - 2 * _margin,
                ),
                expandHint: MaterialLocalizations.of(
                  context,
                ).collapsedIconTapHint,
                onUnavailable: () => setState(() => _supported = false),
              ),
            ),
    );
  }
}

class _NativeCapsule extends StatefulWidget {
  const _NativeCapsule({
    required this.tabs,
    required this.expandedWidth,
    required this.expandHint,
    required this.onUnavailable,
  });

  final IosTabBar tabs;
  final double expandedWidth;
  final String expandHint;
  final VoidCallback onUnavailable;

  Map<String, Object> get configuration => {
    'items': [
      for (final (index, item) in _tabs.indexed)
        {
          'id': item.id,
          'title': tabs.titles[index],
          'icon': item.icon,
          'selectedIcon': item.selected,
        },
    ],
    'selected': _tabs[tabs.selectedIndex].id,
    'dark': tabs.brightness == Brightness.dark,
    'tint': tabs.tint.toARGB32(),
    'expandHint': expandHint,
    'expandedWidth': expandedWidth,
  };

  @override
  State<_NativeCapsule> createState() => _NativeCapsuleState();
}

class _NativeCapsuleState extends State<_NativeCapsule>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _view = UiKitView(
    viewType: _viewType,
    creationParamsCodec: const StandardMessageCodec(),
    creationParams: widget.configuration,
    onPlatformViewCreated: _attach,
  );

  MethodChannel? _channel;
  ScrollNotificationObserverState? _observer;
  double _travel = 0;
  bool _interactive = false;
  bool _reduceMotion = false;

  void _attach(int id) {
    if (!mounted) return;
    final channel = MethodChannel('$_viewType/$id');
    channel.setMethodCallHandler(_handle);
    setState(() => _channel = channel);
    _observeScrolling();
    // Selection, locale or available width may have changed during creation.
    unawaited(_sync(channel));
  }

  @override
  void didUpdateWidget(_NativeCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = widget.tabs;
    final old = oldWidget.tabs;
    final changedTab = current.selectedIndex != old.selectedIndex;
    if (changedTab) _resize(shrink: false);
    final channel = _channel;
    if (channel != null &&
        (changedTab ||
            widget.expandedWidth != oldWidget.expandedWidth ||
            widget.expandHint != oldWidget.expandHint ||
            current.brightness != old.brightness ||
            current.tint != old.tint ||
            !listEquals(current.titles, old.titles))) {
      unawaited(_sync(channel));
    }
  }

  Future<void> _sync(MethodChannel channel) async {
    try {
      final accepted = await channel.invokeMethod<bool>(
        'update',
        widget.configuration,
      );
      if (accepted == true) return;
    } on MissingPluginException {
      // The platform view is unavailable.
    } on PlatformException {
      // The current configuration could not be applied.
    }
    if (mounted && channel == _channel) widget.onUnavailable();
  }

  Future<void> _handle(MethodCall call) async {
    if (!mounted || !_interactive || call.method != 'select') return;
    final index = _tabs.indexWhere((item) => item.id == call.arguments);
    if (index < 0) return;
    if (!_progress.isDismissed) {
      // Only the selected item can reopen the capsule. A tap delivered late
      // from another item must not change the page during the transition.
      if (index == widget.tabs.selectedIndex) _resize(shrink: false);
      return;
    }
    widget.tabs.onTap(index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _interactive =
        MediaQuery.viewInsetsOf(context).bottom == 0 &&
        ModalRoute.isCurrentOf(context) != false;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _observeScrolling();
  }

  void _observeScrolling() {
    final enabled = _interactive && !MediaQuery.accessibleNavigationOf(context);
    final next = enabled && _channel != null
        ? ScrollNotificationObserver.maybeOf(context)
        : null;
    if (_observer != next) {
      _observer?.removeListener(_scroll);
      _observer = next;
      next?.addListener(_scroll);
      _travel = 0;
    }
    if (!enabled) {
      _progress.reset();
    } else if (_reduceMotion && _progress.isAnimating) {
      _progress.value = _progress.isForwardOrCompleted ? 1 : 0;
    }
  }

  void _scroll(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axisDirection != AxisDirection.down) {
      return;
    }
    if (event is ScrollStartNotification && event.dragDetails != null) {
      _travel = 0;
    }
    if (event is! ScrollUpdateNotification || event.scrollDelta == null) return;

    final atTop = event.metrics.extentBefore <= 0;
    if (!atTop && (event.dragDetails == null || event.metrics.outOfRange)) {
      return;
    }
    final origin = event.context;
    if (origin == null || !origin.mounted || !Visibility.of(origin)) return;
    if (atTop) {
      _resize(shrink: false);
      return;
    }

    final delta = event.scrollDelta!;
    if (delta == 0) return;
    final shrink = delta > 0;
    if (shrink == _progress.isForwardOrCompleted) {
      _travel = 0;
      return;
    }
    _travel += delta.abs();
    if (_travel >= (shrink ? 32 : 12)) _resize(shrink: shrink);
  }

  void _resize({required bool shrink}) {
    _travel = 0;
    if (shrink == _progress.isForwardOrCompleted) return;
    if (_reduceMotion) {
      _progress.value = shrink ? 1 : 0;
    } else if (shrink) {
      _progress.forward();
    } else {
      _progress.reverse();
    }
  }

  @override
  void dispose() {
    _observer?.removeListener(_scroll);
    _channel?.setMethodCallHandler(null);
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    // Only the native hit region changes width. The scaffold and its scroll
    // insets stay fixed, and the same platform view receives every new size.
    return SizedBox(
      height: 64 + math.max(20.0, safeBottom),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_channel == null)
            Align(
              alignment: Alignment.bottomCenter,
              child: widget.tabs._fallback,
            ),
          Positioned(
            left: _margin,
            bottom: _margin,
            height: _diameter,
            child: AnimatedBuilder(
              animation: _progress,
              child: _view,
              builder: (context, child) {
                final t = Curves.easeInOut.transform(_progress.value);
                final width = widget.expandedWidth * (1 - t) + _diameter * t;
                return SizedBox(width: width, child: child);
              },
            ),
          ),
        ],
      ),
    );
  }
}
