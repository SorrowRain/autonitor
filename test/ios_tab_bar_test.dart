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

class _NativeBar {
  _NativeBar(this.tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel(_type),
      (call) async => call.method == 'isSupported',
    );
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') {
        creations++;
        channel = MethodChannel('$_type/${call.arguments['id']}');
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'update') {
            updates.add(call.arguments as Map<Object?, Object?>);
          }
          return true;
        });
      }
      return null;
    });
  }

  final WidgetTester tester;
  final updates = <Map<Object?, Object?>>[];
  late MethodChannel channel;
  int creations = 0;

  Future<void> send(String method, [String? id]) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, id)),
      (_) {},
    );
    await tester.pump();
  }
}

void main() {
  Future<void> startApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MyApp(),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<_NativeBar> openSettings(WidgetTester tester) async {
    final native = _NativeBar(tester);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    await startApp(tester);
    await native.send('select', 'settings');
    await tester.pump(const Duration(milliseconds: 300));
    expect(native.updates.last['selected'], 'settings');
    return native;
  }

  Future<void> drag(
    WidgetTester tester,
    double dy, {
    Offset start = const Offset(205, 550),
  }) async {
    await tester.dragFrom(start, Offset(0, dy));
    await tester.pump();
  }

  testWidgets(
    'search reselect focuses the field and hidden search does not block back',
    (tester) async {
      final native = await openSettings(tester);
      final l10n = AppLocalizations.of(tester.element(find.byType(IosTabBar)))!;
      expect(find.text(l10n.schedule_unavailable_ios), findsOneWidget);
      await native.send('select', 'search');
      await tester.pump(const Duration(milliseconds: 300));
      await native.send('select', 'search');
      await tester.pump();
      final field = find.byType(EditableText);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(field, 'saved query');
      await tester.pump(const Duration(milliseconds: 500));
      await native.send('select', 'accounts');
      await tester.pump(const Duration(milliseconds: 300));
      expect(await navigatorKey.currentState!.maybePop(), isFalse);
      await native.send('select', 'search');
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<EditableText>(field).controller.text, 'saved query');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'native tabs only narrow after confirmation, keeping height and selection',
    (tester) async {
      final native = await openSettings(tester);
      final platformView = find.byType(UiKitView);
      final bar = find.byType(IosTabBar);
      final original = tester.widget<IosTabBar>(bar);
      final expanded = tester.getRect(platformView);
      expect(expanded.size, const Size(402, 98));

      await drag(tester, -160);
      final request = native.updates.last;
      expect(request['minimized'], isTrue);
      expect(request['compactWidth'], 104.0);
      expect(request.containsKey('buttonInset'), isFalse);
      expect(request.containsKey('buttonSize'), isFalse);
      expect(tester.getRect(platformView), expanded);
      await native.send('didMinimize');
      expect(
        tester.getRect(platformView),
        Rect.fromLTWH(0, expanded.top, 104, expanded.height),
      );
      expect(tester.getRect(bar), expanded);

      await native.send('expand');
      expect(tester.getRect(platformView), expanded);
      expect(native.updates.last['minimized'], isFalse);
      expect(native.updates.last['selected'], 'settings');
      expect(tester.widget<IosTabBar>(bar), same(original));
      expect(native.creations, 1);

      final count = native.updates.length;
      await native.send('didMinimize');
      await native.send('expand');
      expect(native.updates, hasLength(count));
      expect(tester.getRect(platformView), expanded);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'reversing a drag or switching tabs invalidates a pending minimization',
    (tester) async {
      final native = await openSettings(tester);
      final platformView = find.byType(UiKitView);
      final expanded = tester.getRect(platformView);
      await drag(tester, -160);
      expect(native.updates.last['minimized'], isTrue);
      await drag(tester, 60);
      expect(native.updates.last['minimized'], isFalse);
      await native.send('didMinimize');
      expect(tester.getRect(platformView), expanded);

      await drag(tester, -120);
      await native.send('didMinimize');
      expect(tester.getSize(platformView).width, 104);
      // The empty space next to the single tab still belongs to the list.
      await drag(tester, 60, start: Offset(250, expanded.top + 10));
      expect(native.updates.last['minimized'], isFalse);
      expect(tester.getRect(platformView), expanded);

      await drag(tester, -100);
      expect(native.updates.last['minimized'], isTrue);
      tester.widget<IosTabBar>(find.byType(IosTabBar)).onTap(2);
      await tester.pump();
      await native.send('didMinimize');
      expect(native.updates.last['minimized'], isFalse);
      expect(native.updates.last['selected'], 'accounts');
      expect(tester.getRect(platformView), expanded);
      expect(native.creations, 1);

      tester.view.physicalSize = const Size(874, 402);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(platformView, findsNothing);
      await native.send('select', 'settings');
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        2,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'keyboard and accessible navigation restore the full native bar',
    (tester) async {
      final native = await openSettings(tester);
      final platformView = find.byType(UiKitView);
      final expanded = tester.getRect(platformView);
      await drag(tester, -160);
      await native.send('didMinimize');
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(platformView, findsNothing);
      expect(native.updates.last['minimized'], isFalse);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(tester.getRect(platformView), expanded);

      final dispatcher = tester.binding.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      await tester.pump();
      await drag(tester, -100);
      expect(native.updates.last['minimized'], isFalse);
      expect(native.creations, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('Android keeps Material navigation without probing UIKit', (
    tester,
  ) async {
    var probes = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel(_type),
      (call) async {
        probes++;
        return true;
      },
    );
    await startApp(tester);
    final bar = find.byType(NavigationBar);
    tester.widget<NavigationBar>(bar).onDestinationSelected!(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final original = tester.widget<NavigationBar>(bar);
    final l10n = AppLocalizations.of(tester.element(bar))!;
    expect(find.text(l10n.schedule_unavailable_ios), findsNothing);
    expect(find.text(l10n.scheduled_sync), findsOneWidget);
    await drag(tester, -160);
    expect(tester.widget<NavigationBar>(bar).selectedIndex, 3);
    expect(tester.widget<NavigationBar>(bar), same(original));
    expect(find.byType(IosTabBar), findsNothing);
    expect(probes, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
    'iPhone fallback keeps the account button clear and responds to the keyboard',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(_type),
        (call) async => false,
      );
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      await startApp(tester);
      final bar = find.byType(CupertinoTabBar);
      expect(bar, findsOneWidget);
      expect(tester.getSize(bar).height, 84);
      tester.widget<CupertinoTabBar>(bar).onTap!(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final original = tester.widget<IosTabBar>(find.byType(IosTabBar));
      await drag(tester, -160);
      expect(tester.widget<IosTabBar>(find.byType(IosTabBar)), same(original));
      expect(tester.getSize(bar).height, 84);
      await tester.tap(
        find.descendant(
          of: bar,
          matching: find.byIcon(Icons.people_alt_outlined),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<IosTabBar>(find.byType(IosTabBar)).selectedIndex, 2);
      expect(
        tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
        lessThan(tester.getTopLeft(bar).dy),
      );

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(bar, findsNothing);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(bar, findsOneWidget);
      expect(tester.widget<IosTabBar>(find.byType(IosTabBar)).selectedIndex, 2);

      tester.view.physicalSize = const Size(874, 402);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(bar, findsNothing);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        2,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
