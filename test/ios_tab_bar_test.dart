import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/main.dart';
import 'package:autonitor/services/database.dart';
import 'package:autonitor/ui/components/ios_tab_bar.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTabBar;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _type = 'com.nl8526.autonitor/ios_tab_bar';
const _duration = Duration(milliseconds: 300);
const _half = Duration(milliseconds: 150);
const _expanded = Rect.fromLTWH(21, 791, 360, 62);
const _closed = Rect.fromLTWH(21, 791, 62, 62);
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Only the UIKit boundary is mocked. Scrolls and tab changes use the app's
/// actual pages, scaffold, animation controller and platform view widget.
class _Host {
  _Host(this.tester, {required bool supported}) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel(_type), (
      call,
    ) async {
      expect(call.method, 'isSupported');
      probes++;
      return supported;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method != 'create') return null;
      expect(call.arguments['viewType'], _type);
      creations++;
      channel = MethodChannel('$_type/${call.arguments['id']}');
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'update');
        updates.add(call.arguments as Map<Object?, Object?>);
        return accept;
      });
      return null;
    });
  }

  final WidgetTester tester;
  final updates = <Map<Object?, Object?>>[];
  late MethodChannel channel;
  bool accept = true;
  int creations = 0;
  int probes = 0;

  Rect get frame => tester.getRect(find.byType(UiKitView));
  Rect get reservation => tester.getRect(find.byType(IosTabBar));
  IosTabBar get tabs => tester.widget<IosTabBar>(find.byType(IosTabBar));
  UiKitView get view => tester.widget<UiKitView>(find.byType(UiKitView));

  Future<void> select(String id) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall('select', id)),
      (_) {},
    );
    await tester.pump();
  }

  Future<void> drag(double dy, {Offset from = const Offset(205, 550)}) async {
    await tester.dragFrom(from, Offset(0, dy));
    await tester.pump();
  }
}

Future<_Host> _start(WidgetTester tester, {bool supported = true}) async {
  final host = _Host(tester, supported: supported);
  SharedPreferences.setMockInitialValues({});
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(402, 874)
    ..viewPadding = const FakeViewPadding(bottom: 34)
    ..padding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MyApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
  return host;
}

Future<_Host> _settings(WidgetTester tester) async {
  final host = await _start(tester);
  await host.select('settings');
  await tester.pump(_duration);
  expect(host.tabs.selectedIndex, 3);
  return host;
}

void main() {
  testWidgets('one view resizes with fixed insets and no animation messages', (
    tester,
  ) async {
    final host = await _settings(tester);
    final view = host.view;
    final tabs = host.tabs;
    final config = view.creationParams as Map<String, Object>;
    expect(
      config.keys,
      unorderedEquals([
        'items',
        'selected',
        'dark',
        'tint',
        'expandHint',
        'expandedWidth',
      ]),
    );
    expect(config['selected'], 'home');
    expect(config['expandedWidth'], 360.0);
    expect(host.updates.last['selected'], 'settings');
    final count = host.updates.length;
    final reservation = host.reservation;
    expect(reservation, const Rect.fromLTWH(0, 776, 402, 98));
    expect(host.frame, _expanded);

    await host.drag(-160);
    await tester.pump(_half);
    expect(host.frame.width, closeTo(211, 1));
    expect(host.frame.height, 62);
    expect(host.frame.topLeft, _expanded.topLeft);
    expect(host.reservation, reservation);
    expect(host.view, same(view));
    await host.select('accounts'); // A late tap must not change the page.
    await tester.pump(_half);
    expect(host.frame, _closed);
    expect(host.reservation, reservation);
    expect(host.tabs, same(tabs));

    await host.select('settings');
    await tester.pump(_half);
    expect(host.frame.width, closeTo(211, 1));
    await tester.pump(_half);
    expect(host.frame, _expanded);
    expect(host.tabs.selectedIndex, 3);
    expect(host.view, same(view));
    expect(host.creations, 1);
    expect(host.updates, hasLength(count));
  }, variant: _ios);

  testWidgets('rapid scroll reversals resume at the exact current width', (
    tester,
  ) async {
    final host = await _settings(tester);
    final count = host.updates.length;
    await host.drag(-160);
    await tester.pump(const Duration(milliseconds: 120));
    final shrinking = host.frame;
    expect(shrinking.width, inExclusiveRange(62, 360));
    await host.drag(60);
    expect(host.frame, shrinking);
    await tester.pump(const Duration(milliseconds: 50));
    final growing = host.frame;
    expect(growing.width, inExclusiveRange(shrinking.width, 360));
    await host.drag(-100);
    expect(host.frame, growing);
    await tester.pump(_duration);
    expect(host.frame, _closed);

    // The list receives drags right next to the collapsed capsule.
    await host.drag(60, from: const Offset(100, 800));
    await tester.pump(_duration);
    expect(host.frame, _expanded);
    expect(host.updates, hasLength(count));
    expect(host.creations, 1);
  }, variant: _ios);

  testWidgets(
    'the current item reverses an in-flight collapse without switching tabs',
    (tester) async {
      final host = await _settings(tester);
      final count = host.updates.length;
      await host.drag(-160);
      await tester.pump(_half);
      final midway = host.frame;
      await host.select('settings');
      expect(host.frame, midway);
      await tester.pump(_half);
      expect(host.frame, _expanded);
      expect(host.updates, hasLength(count));
      expect(host.tabs.selectedIndex, 3);
    },
    variant: _ios,
  );

  testWidgets('selection, resize and rail changes leave no stale tap handler', (
    tester,
  ) async {
    final host = await _settings(tester);
    final view = host.view;
    await host.drag(-160);
    await tester.pump(_half);
    host.tabs.onTap(2);
    await tester.pump();
    await tester.pump(_duration);
    expect(host.frame, _expanded);
    expect(host.updates.last['selected'], 'accounts');
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(host.frame, const Rect.fromLTWH(21, 761, 348, 62));
    expect(host.updates.last['expandedWidth'], 348.0);
    expect(host.view, same(view));

    tester.view.physicalSize = const Size(874, 402);
    await tester.pump();
    await tester.pump(_duration);
    expect(find.byType(UiKitView), findsNothing);
    await host.select('settings');
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      2,
    );
  }, variant: _ios);

  testWidgets(
    'reduced motion snaps, keyboard hides, accessible navigation stays open',
    (tester) async {
      final host = await _settings(tester);
      final dispatcher = tester.binding.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      await host.drag(-160);
      expect(host.frame, _closed);
      await host.select('settings');
      expect(host.frame, _expanded);
      await host.drag(-100);
      expect(host.frame, _closed);

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(find.byType(UiKitView), findsNothing);
      await host.select('home');
      tester.view.resetViewInsets();
      await tester.pump();
      expect(host.frame, _expanded);
      expect(host.tabs.selectedIndex, 3);

      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      await tester.pump();
      await host.drag(-100);
      await tester.pump(_duration);
      expect(host.frame, _expanded);
      expect(host.creations, 1);
    },
    variant: _ios,
  );

  testWidgets('search reselect focuses and hidden search preserves the query', (
    tester,
  ) async {
    final host = await _settings(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(IosTabBar)))!;
    expect(find.text(l10n.schedule_unavailable_ios), findsOneWidget);
    await host.select('search');
    await tester.pump(_duration);
    await host.select('search');
    await tester.pump();
    final field = find.byType(EditableText);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    await tester.enterText(field, 'saved query');
    await tester.pump(const Duration(milliseconds: 500));
    await host.select('accounts');
    await tester.pump(_duration);
    expect(await navigatorKey.currentState!.maybePop(), isFalse);
    await host.select('search');
    await tester.pump(_duration);
    expect(tester.widget<EditableText>(field).controller.text, 'saved query');
  }, variant: _ios);

  testWidgets(
    'a rejected update drops the native view and keeps the selected page',
    (tester) async {
      final host = await _settings(tester);
      host.accept = false;
      await host.select('accounts');
      await tester.pump();
      expect(find.byType(UiKitView), findsNothing);
      expect(
        tester
            .widget<CupertinoTabBar>(find.byType(CupertinoTabBar))
            .currentIndex,
        2,
      );
      await host.select('settings');
      expect(host.tabs.selectedIndex, 2);
    },
    variant: _ios,
  );

  testWidgets(
    'older iPhones keep a fixed Cupertino bar clear of the floating action and keyboard',
    (tester) async {
      final host = await _start(tester, supported: false);
      final bar = find.byType(CupertinoTabBar);
      tester.widget<CupertinoTabBar>(bar).onTap!(3);
      await tester.pump();
      await tester.pump(_duration);
      final tabs = host.tabs;
      await host.drag(-160);
      await tester.pump(_duration);
      expect(host.tabs, same(tabs));
      expect(tester.getSize(bar).height, 84);
      expect(host.creations, 0);

      await tester.tap(
        find.descendant(
          of: bar,
          matching: find.byIcon(Icons.people_alt_outlined),
        ),
      );
      await tester.pump();
      await tester.pump(_duration);
      expect(host.tabs.selectedIndex, 2);
      expect(
        tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
        lessThan(tester.getTopLeft(bar).dy),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(bar, findsNothing);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(host.tabs.selectedIndex, 2);
    },
    variant: _ios,
  );

  testWidgets('Android keeps Material navigation without probing UIKit', (
    tester,
  ) async {
    final host = await _start(tester);
    final bar = find.byType(NavigationBar);
    tester.widget<NavigationBar>(bar).onDestinationSelected!(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final original = tester.widget<NavigationBar>(bar);
    final l10n = AppLocalizations.of(tester.element(bar))!;
    expect(find.text(l10n.schedule_unavailable_ios), findsNothing);
    expect(find.text(l10n.scheduled_sync), findsOneWidget);
    await host.drag(-160);
    expect(original.selectedIndex, 3);
    expect(tester.widget<NavigationBar>(bar), same(original));
    expect(find.byType(IosTabBar), findsNothing);
    expect(host.probes, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
