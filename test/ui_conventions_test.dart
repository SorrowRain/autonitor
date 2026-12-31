import 'dart:io';

import 'package:autonitor/ui/components/app_dialog.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('pages use shared typography and platform components', () {
    final violations = <String>[];
    final numericSize = RegExp(r'\bfontSize\s*:\s*\d');
    final cupertinoBar = RegExp(r'\bCupertinoNavigationBar\s*\(');
    for (final file in Directory(
      'lib/ui',
    ).listSync(recursive: true).whereType<File>()) {
      final path = file.uri.path;
      if (!path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      if (numericSize.hasMatch(source)) {
        violations.add('$path: use AppType or the platform text theme');
      }
      if (!path.endsWith('/components/preferences/preferences.dart') &&
          source.contains('package:settings_ui/')) {
        violations.add('$path: import preferences.dart instead');
      }
      if (!path.endsWith('/components/app_navigation.dart') &&
          cupertinoBar.hasMatch(source)) {
        violations.add('$path: use AppNavigation');
      }
    }
    expect(violations, isEmpty);
  });

  test('tab actions are platform neutral and controls own no app state', () {
    const screens = [
      'home/home_page.dart',
      'home/home_widgets.dart',
      'search_page.dart',
      'search_filters_page.dart',
      'accounts/accounts_page.dart',
    ];
    final platformBranch = RegExp(
      r'\b(?:AppUi\.isIOS|defaultTargetPlatform|TargetPlatform\.|Platform\.is\w+|Cupertino\w+\s*\()',
    );
    for (final screen in screens) {
      expect(
        File('lib/ui/$screen').readAsStringSync(),
        isNot(matches(platformBranch)),
        reason: '$screen: put platform layout in a control or feature adapter',
      );
    }

    final businessImport = RegExp(
      r'''(?:import|export)\s+['"](?:package:flutter_riverpod/|(?:package:autonitor/|(?:\.\./)+)(?:providers|repositories|services|ui/(?:accounts|home|subpages))/)''',
    );
    for (final file in Directory(
      'lib/ui/components',
    ).listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.startsWith('app_') && name != 'user_list_tile.dart') continue;
      expect(
        file.readAsStringSync(),
        isNot(matches(businessImport)),
        reason:
            '$name: accept data and callbacks instead of importing app state or pages',
      );
    }
  });

  testWidgets(
    'destructive confirmations emphasize cancel and require an explicit choice',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Text('root')));
      final context = tester.element(find.text('root'));
      for (final accept in [false, true]) {
        final result = AppDialog.confirm(
          context,
          title: 'Delete account?',
          content: const Text('This removes the account.'),
          cancel: 'Cancel',
          accept: 'Delete',
          destructive: true,
        );
        await tester.pumpAndSettle();
        if (Theme.of(context).platform == TargetPlatform.iOS) {
          final cancel = tester.widget<CupertinoDialogAction>(
            find.widgetWithText(CupertinoDialogAction, 'Cancel'),
          );
          final remove = tester.widget<CupertinoDialogAction>(
            find.widgetWithText(CupertinoDialogAction, 'Delete'),
          );
          expect(cancel.isDefaultAction, isTrue);
          expect(remove.isDefaultAction, isFalse);
          expect(remove.isDestructiveAction, isTrue);
        } else {
          expect(find.widgetWithText(FilledButton, 'Delete'), findsOneWidget);
        }
        await tester.tap(find.text(accept ? 'Delete' : 'Cancel'));
        await tester.pumpAndSettle();
        expect(await result, accept);
      }
    },
    variant: TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
