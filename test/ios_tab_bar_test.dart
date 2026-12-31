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

void main() {
  const type = 'com.nl8526.autonitor/ios_tab_bar';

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

  testWidgets(
    'scrolling the active list requests minimization and allows quick expansion',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      final updates = <Map<Object?, Object?>>[];
      late MethodChannel channel;
      Future<void> nativeEvent(String method) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method)),
          (_) {},
        );
        await tester.pump();
      }

      messenger.setMockMethodCallHandler(
        const MethodChannel(type),
        (call) async => call.method == 'isSupported',
      );
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
        call,
      ) async {
        if (call.method == 'create') {
          channel = MethodChannel('$type/${call.arguments['id']}');
          messenger.setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'update') {
              updates.add(call.arguments as Map<Object?, Object?>);
            }
            return true;
          });
        }
        return null;
      });
      await startApp(tester);

      IosTabBar bar() => tester.widget<IosTabBar>(find.byType(IosTabBar));
      bar().onTap(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(bar().minimized, isFalse);
      Future<void> drag(double dy) async {
        await tester.dragFrom(const Offset(205, 550), Offset(0, dy));
        await tester.pump();
      }

      await drag(-160);
      expect(bar().minimized, isTrue);
      expect(updates.last['minimized'], isTrue);
      expect(updates.last['selected'], 'settings');
      final platformView = find.byType(UiKitView);
      final expandedSize = tester.getSize(platformView);
      await nativeEvent('didMinimize');
      expect(tester.getSize(platformView), const Size.square(64));
      await drag(60);
      expect(bar().minimized, isFalse);
      expect(updates.last['minimized'], isFalse);
      await nativeEvent('didMinimize'); // A late completion must be ignored.
      expect(tester.getSize(platformView), expandedSize);
      await drag(-120);
      expect(bar().minimized, isTrue);
      await nativeEvent('expand');
      expect(bar().minimized, isFalse);
      expect(bar().selectedIndex, 3);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'iPhone fallback keeps the account button clear and responds to the keyboard',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(type),
        (call) async => false,
      );
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      await startApp(tester);
      final bar = find.byType(CupertinoTabBar);
      expect(bar, findsOneWidget);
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
