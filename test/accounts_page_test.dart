import 'dart:async';

import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/ui/accounts/accounts_page.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Accounts extends StateNotifier<List<Account>>
    implements AccountsNotifier {
  _Accounts(super.accounts);

  final added = <String>[];
  final edits = <(String, String)>[];
  final removed = <String>[];
  int refreshes = 0;
  int reloads = 0;
  Completer<void>? pending;
  Object? error;

  @override
  Future<void> addAccount(String cookie) async {
    added.add(cookie);
    await pending?.future;
  }

  @override
  Future<void> updateAccountCookie(String id, String cookie) async {
    edits.add((id, cookie));
    if (error case final failure?) throw failure;
  }

  @override
  Future<void> removeAccount(String id) async {
    removed.add(id);
    state = state.where((account) => account.id != id).toList();
  }

  @override
  Future<List<RefreshResult>> refreshAllAccountProfiles(
    List<Account> accounts,
  ) async {
    refreshes++;
    await pending?.future;
    return [
      for (final account in accounts)
        RefreshResult(
          accountId: account.id,
          success: false,
          error: 'private header',
        ),
    ];
  }

  @override
  Future<void> loadAccounts() async => reloads++;

  @override
  Future<void> reloadAccountsAfterRestore() async {}
}

final _account = Account(
  id: '42',
  cookie: 'original',
  name: 'Test',
  screenName: 'test',
);
const _mobile = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

Future<AppLocalizations> _open(
  WidgetTester tester,
  _Accounts accounts, {
  double width = 390,
  double scale = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountsProvider.overrideWith((_) => accounts),
        appSupportDirProvider.overrideWith((_) async => ''),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(
          ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: AccountsPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(AccountsPage)))!;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _action(String label) =>
    AppUi.isIOS ? find.bySemanticsLabel(label) : find.byTooltip(label);

Finder _row(String label) =>
    AppUi.isIOS ? find.text(label) : find.byTooltip(label);

void main() {
  testWidgets('desktop offers manual input without mobile WebView login', (
    tester,
  ) async {
    final l10n = await _open(tester, _Accounts([]), width: 900);
    await _tap(tester, _action(l10n.new_account));
    expect(find.text(l10n.manual_cookie), findsOneWidget);
    expect(find.text(l10n.browser_login), findsNothing);
    await _tap(tester, find.text(l10n.cancel));
    expect(find.byType(AppTextEditor), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('mobile actions and identity use the platform layout', (
    tester,
  ) async {
    final l10n = await _open(
      tester,
      _Accounts([_account]),
      width: 320,
      scale: 1.5,
    );
    expect(find.byType(AppIdentity), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
    expect(find.text('@test'), findsOneWidget);
    expect(find.text('ID: 42'), findsOneWidget);
    expect(
      find.byType(FloatingActionButton),
      AppUi.isIOS ? findsNothing : findsOneWidget,
    );
    expect(find.byType(AppGroup), AppUi.isIOS ? findsOneWidget : findsNothing);
    expect(find.byType(GridView), AppUi.isIOS ? findsNothing : findsOneWidget);
    expect(_row(l10n.cookie), findsOneWidget);
    expect(_row(l10n.delete), findsOneWidget);
    expect(find.text('original'), findsNothing);
  }, variant: _mobile);

  testWidgets('manual input rejects blank text and only submits once', (
    tester,
  ) async {
    final accounts = _Accounts([])..pending = Completer<void>();
    final l10n = await _open(tester, accounts);
    expect(find.text(l10n.no_accounts_added), findsOneWidget);
    await _tap(tester, _action(l10n.new_account));
    expect(find.text(l10n.browser_login), findsOneWidget);
    await _tap(tester, find.text(l10n.manual_cookie));
    expect(
      find.byType(AppUi.isIOS ? ios.CupertinoTextField : TextField),
      findsOneWidget,
    );
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    await _tap(tester, find.text(l10n.ok));
    expect(find.text(l10n.no_cookie_found), findsOneWidget);
    expect(accounts.added, isEmpty);
    await tester.enterText(find.byType(EditableText), ' sample ');
    await tester.tap(find.text(l10n.ok));
    await tester.tap(find.text(l10n.ok));
    await tester.pump();
    expect(accounts.added, ['sample']);
    accounts.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AppTextEditor), findsNothing);
    expect(find.text(l10n.account_added_successfully), findsOneWidget);
  }, variant: _mobile);

  testWidgets('restore keeps input on failure without exposing raw errors', (
    tester,
  ) async {
    final accounts = _Accounts([_account.copyWith(cookie: '')])
      ..error = Exception('private header');
    final l10n = await _open(tester, accounts);
    await _tap(tester, _row(l10n.cookie));
    expect(find.text(l10n.restored_account_cookie_required), findsOneWidget);
    expect(find.text(l10n.copy), findsNothing);
    await tester.enterText(find.byType(EditableText), ' updated ');
    await _tap(tester, find.text(l10n.ok));
    expect(find.textContaining('private header'), findsNothing);
    expect(find.text(l10n.browser_login_error), findsOneWidget);
    expect(find.text(' updated '), findsOneWidget);
    accounts.error = AccountCookieError.wrongAccount;
    await _tap(tester, find.text(l10n.ok));
    expect(find.text(l10n.cookie_wrong_account), findsOneWidget);
    accounts.error = null;
    await _tap(tester, find.text(l10n.ok));
    expect(accounts.edits.last, ('42', 'updated'));
    expect(accounts.added, isEmpty);
    expect(find.byType(AppTextEditor), findsNothing);
  }, variant: _mobile);

  testWidgets('a late save only closes its own editor route', (tester) async {
    final accounts = _Accounts([])..pending = Completer<void>();
    final l10n = await _open(tester, accounts);
    await _tap(tester, _action(l10n.new_account));
    await _tap(tester, find.text(l10n.manual_cookie));
    await tester.enterText(find.byType(EditableText), 'sample');
    await tester.tap(find.text(l10n.ok));
    await tester.pump();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pump();
    expect(find.byType(AppTextEditor), findsOneWidget);
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('New route')),
      ),
    );
    await tester.pump();
    accounts.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('New route'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(AppTextEditor), findsNothing);
    expect(find.byType(AccountsPage), findsOneWidget);
  }, variant: _mobile);

  testWidgets('copy uses the edited value and cancelling does not save', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
        return null;
      },
    );
    final accounts = _Accounts([_account]);
    final l10n = await _open(tester, accounts);
    await _tap(tester, _row(l10n.cookie));
    expect(find.text('original'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'changed');
    await _tap(tester, find.text(l10n.copy));
    expect(copied, 'changed');
    await _tap(tester, find.text(l10n.cancel));
    expect(accounts.edits, isEmpty);
    await _tap(tester, _row(l10n.cookie));
    expect(find.text('original'), findsOneWidget);
    await _tap(tester, find.text(l10n.cancel));
  }, variant: _mobile);

  testWidgets('delete requires explicit confirmation', (tester) async {
    final accounts = _Accounts([_account]);
    final l10n = await _open(tester, accounts);
    await _tap(tester, _row(l10n.delete));
    await _tap(tester, find.text(l10n.cancel));
    expect(accounts.removed, isEmpty);
    await _tap(tester, _row(l10n.delete));
    await _tap(
      tester,
      find.widgetWithText(
        AppUi.isIOS ? ios.CupertinoDialogAction : FilledButton,
        l10n.delete,
      ),
    );
    expect(accounts.removed, ['42']);
    expect(find.text(l10n.no_accounts_added), findsOneWidget);
  }, variant: _mobile);

  testWidgets('refresh is exclusive, reloads once and omits raw errors', (
    tester,
  ) async {
    final accounts = _Accounts([_account])..pending = Completer<void>();
    final l10n = await _open(tester, accounts);
    final refresh = tester
        .widget<AppAction>(
          find.byWidgetPredicate(
            (w) => w is AppAction && w.label == l10n.refresh,
          ),
        )
        .onPressed!;
    refresh();
    refresh();
    await tester.pump();
    expect(accounts.refreshes, 1);
    accounts.pending!.complete();
    await tester.pumpAndSettle();
    expect(accounts.reloads, 1);
    expect(find.textContaining('private header'), findsNothing);
    expect(find.textContaining('0 / 1'), findsOneWidget);
  }, variant: _mobile);
}
