import 'dart:async';

import 'package:autonitor/ui/components/task_progress_dialog.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoAlertDialog;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final dismissed in [true, false]) {
    testWidgets(
      'progress finishing leaves the next route intact (dismissed: $dismissed)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: Text('root')));
        final context = tester.element(find.text('root'));
        final navigator = Navigator.of(context);
        final pending = Completer<int>();
        final result = withTaskProgress(
          context,
          'working',
          () => pending.future,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('working'), findsOneWidget);
        if (Theme.of(context).platform == TargetPlatform.iOS) {
          expect(find.byType(CupertinoAlertDialog), findsOneWidget);
        } else {
          expect(find.byType(AlertDialog), findsOneWidget);
        }
        if (dismissed) {
          navigator.pop();
          await tester.pumpAndSettle();
        }
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Text('next')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        pending.complete(42);
        expect(await result, 42);
        await tester.pumpAndSettle();
        expect(find.text('next'), findsOneWidget);
        navigator.pop();
        await tester.pumpAndSettle();
        expect(find.text('root'), findsOneWidget);
        expect(navigator.canPop(), isFalse);
      },
      variant: TargetPlatformVariant(<TargetPlatform>{
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );
  }
}
