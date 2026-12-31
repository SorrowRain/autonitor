import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/models/app_settings.dart';
import 'package:autonitor/models/cache_data.dart';
import 'package:autonitor/models/sync_progress.dart';
import 'package:autonitor/providers/analysis_provider.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/commits_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/providers/report_providers.dart';
import 'package:autonitor/providers/settings_provider.dart';
import 'package:autonitor/repositories/account_repository.dart';
import 'package:autonitor/services/database.dart';
import 'package:autonitor/services/secure_storage_service.dart';
import 'package:autonitor/services/settings_service.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:autonitor/ui/home/home_page.dart';
import 'package:autonitor/ui/subpages/user/user_list_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
final _mobile = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

class _Accounts extends Fake implements AccountRepository {
  @override
  Future<List<Account>> getAllAccounts() async => [
    Account(id: 'a', cookie: '', name: 'Alpha', screenName: 'alpha'),
    Account(id: 'b', cookie: '', name: 'Beta', screenName: 'beta'),
  ];
}

class _Storage extends Fake implements SecureStorageService {
  @override
  Future<String?> readActiveAccountId() async => 'a';

  @override
  Future<void> saveActiveAccountId(String id) async {}
}

class _Sync extends StateNotifier<AnalysisState> implements AnalysisService {
  _Sync() : super(AnalysisState());
  final runs = <(String, SyncFetchMode)>[];

  @override
  Future<void> runAnalysis(Account account, SyncFetchMode mode) async {
    runs.add((account.id, mode));
    state = AnalysisState(
      status: AnalysisStatus.completed,
      progress: const SyncProgress(stage: SyncStage.completed),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unexpected sync operation: ${invocation.memberName}',
  );
}

class _Users extends UserListNotifier {
  @override
  Future<UserPagedListState> build(UserListParam arg) async =>
      const UserPagedListState();
}

class _Logs extends SyncLogsNotifier {
  @override
  Stream<List<SyncLogsEntry>> build(String ownerId) => Stream.value([
    for (final id in [3, 2, 1])
      SyncLogsEntry(
        id: id,
        runId: 'R$id',
        timestamp: DateTime.utc(2026, 1, id),
        status: 1,
        ownerId: ownerId,
      ),
  ]);
}

// Deliberately use distinct counts to catch fields accidentally swapped between rows.
CacheData _cache(String ownerId) => CacheData(
  accountId: ownerId,
  accountName: ownerId,
  lastRunId: 'R3',
  lastUpdateTime: '2026-01-03T00:00:00Z',
  followingCount: 101,
  followersCount: 102,
  profileUpdatedCount: 1,
  newFollowersCount: 2,
  refollowedCount: 3,
  followedBackCount: 4,
  unfollowedCount: 5,
  selfUnfollowedCount: 6,
  mutualUnfollowedCount: 7,
  singleUnfollowedCount: 8,
  lockedCount: 9,
  unlockedCount: 10,
  temporarilyRestrictedCount: 11,
  frozenCount: 12,
  deactivatedCount: 13,
  recoveredCount: 14,
  otherReasonsCount: 15,
);

Future<({AppLocalizations l10n, _Sync sync, ProviderContainer container})>
_open(WidgetTester tester, {String transport = 'dio', String? viewing}) async {
  SharedPreferences.setMockInitialValues({});
  await SettingsService().saveSettings(AppSettings(apiRequestMode: transport));
  final sync = _Sync();
  final container = ProviderContainer(
    overrides: [
      accountRepositoryProvider.overrideWithValue(_Accounts()),
      secureStorageServiceProvider.overrideWithValue(_Storage()),
      analysisServiceProvider.overrideWith((_) => sync),
      appSupportDirProvider.overrideWith((_) async => ''),
      cacheProvider.overrideWith(
        (ref) async => _cache(ref.watch(activeAccountProvider)!.id),
      ),
      userListProvider.overrideWith(_Users.new),
      viewingRunProvider.overrideWith((_, _) async => viewing),
      syncLogsProvider.overrideWith(_Logs.new),
      homeCompareResultProvider.overrideWith(
        (ref) async => HistoryCompareResult(
          fromRunId:
              viewing ?? ref.watch(homeCompareModeProvider).targetRunId ?? 'R2',
          toRunId: 'R3',
          isViewingSnapshot: viewing != null,
          gainedFollowers: const [],
          lostFollowers: const [],
          gainedFollowing: const [],
          lostFollowing: const [],
          profileChanged: const [],
          categories: const {
            'profile_update': [
              FollowUser(
                ownerId: 'a',
                userId: 'changed',
                name: 'Updated profile',
                isFollower: true,
                isFollowing: true,
              ),
            ],
            'oneway_unfollowed': [
              FollowUser(
                ownerId: 'a',
                userId: 'old',
                name: 'Snapshot',
                isFollower: false,
                isFollowing: true,
              ),
              FollowUser(
                ownerId: 'a',
                userId: 'raw',
                latestRawJson:
                    '{"rest_id":"raw","name":"Saved","is_follower":true}',
                isFollower: false,
                isFollowing: true,
              ),
            ],
          },
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.read(settingsProvider);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(402, 874);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.buildTheme(
          ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: HomePage(onNavigateToAccounts: () {})),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final l10n = AppLocalizations.of(tester.element(find.byType(HomePage)))!;
  return (l10n: l10n, sync: sync, container: container);
}

Finder _action(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is AppAction && widget.label == label ||
      widget is FloatingActionButton && widget.tooltip == label,
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<UserListPage> _visitList(WidgetTester tester, Finder target) async {
  await _tap(tester, target);
  final route = find.byType(UserListPage);
  final page = tester.widget<UserListPage>(route);
  Navigator.of(tester.element(route)).pop();
  await tester.pumpAndSettle();
  return page;
}

void main() {
  testWidgets(
    'every cached count opens its own category for the current owner',
    (tester) async {
      final l10n = (await _open(tester)).l10n;
      final rows = [
        (l10n.profile_updates, 'profile_update'),
        (l10n.new_followers_following, 'new_followers_following'),
        (l10n.be_followed_back, 'be_followed_back'),
        (l10n.followed_back, 'followed_back'),
        (l10n.normal_unfollowed, 'normal_unfollowed'),
        (l10n.self_unfollowed, 'self_unfollowed'),
        (l10n.mutual_unfollowed, 'mutual_unfollowed'),
        (l10n.oneway_unfollowed, 'oneway_unfollowed'),
        (l10n.protected_locked, 'locked'),
        (l10n.protected_unlocked, 'unlocked'),
        (l10n.temporarily_restricted, 'temporarily_restricted'),
        (l10n.suspended, 'suspended'),
        (l10n.deactivated, 'deactivated'),
        (l10n.recovered, 'recovered'),
        (l10n.other_reasons, 'other_reasons'),
      ];
      for (final (index, (title, key)) in rows.indexed) {
        final row = find.widgetWithText(AppRow, title);
        expect(
          find.descendant(of: row, matching: find.text('${index + 1}')),
          findsOneWidget,
          reason: key,
        );
        final page = await _visitList(tester, row);
        expect(page.ownerId, 'a');
        expect(page.categoryKey, key);
        expect(page.title, title);
        expect(page.overrideUsers, isNull);
      }
    },
    variant: _ios,
  );

  testWidgets(
    'comparison excludes latest, opens snapshot users and resets on account switch',
    (tester) async {
      final (:l10n, sync: _, :container) = await _open(tester);
      await _tap(tester, _action(l10n.compare_with_latest));
      await _tap(tester, find.text(l10n.compare_mode_pick));
      expect(find.text('R3').hitTestable(), findsNothing);
      expect(find.text('R2'), findsOneWidget);
      await _tap(tester, find.text('R1'));
      expect(container.read(homeCompareModeProvider).targetRunId, 'R1');
      final row = find.widgetWithText(AppRow, l10n.oneway_unfollowed);
      expect(
        find.descendant(of: row, matching: find.text('2')),
        findsOneWidget,
      );
      final page = await _visitList(tester, row);
      expect(page.categoryKey, 'oneway_unfollowed');
      expect(page.subtitle, l10n.compare_mode_banner('R1', 'R3'));
      final users = page.overrideUsers!;
      expect(users.map((user) => user.restId), ['old', 'raw']);
      expect(users.map((user) => user.name), ['Snapshot', 'Saved']);
      expect(
        users.every((user) => user.isFollowing && !user.isFollower),
        isTrue,
      );
      await tester.scrollUntilVisible(
        _action(l10n.switch_account),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, _action(l10n.switch_account));
      await _tap(tester, find.text('@beta'));
      expect(container.read(activeAccountProvider)?.id, 'b');
      expect(container.read(homeCompareModeProvider).isCompareMode, isFalse);
      expect(find.text('@beta'), findsOneWidget);
    },
    variant: _ios,
  );

  testWidgets('profile totals still open full lists during comparison', (
    tester,
  ) async {
    final l10n = (await _open(tester)).l10n;
    await _tap(tester, _action(l10n.compare_with_latest));
    await _tap(tester, find.text(l10n.compare_mode_last));
    expect(find.text(l10n.compare_mode_banner('R2', 'R3')), findsOneWidget);
    for (final (title, key) in [
      (l10n.following, 'following'),
      (l10n.followers, 'followers'),
    ]) {
      final page = await _visitList(tester, find.textContaining(title));
      expect(page.categoryKey, key);
      expect(page.overrideUsers, isNull);
      expect(page.subtitle, isNull);
    }
    await _tap(tester, find.text(l10n.switch_back_full));
    expect(find.text(l10n.compare_mode_banner('R2', 'R3')), findsNothing);
  }, variant: _ios);

  testWidgets(
    'unsupported modes cannot be selected and cancellation never syncs',
    (tester) async {
      final (:l10n, :sync, container: _) = await _open(tester);
      await _tap(tester, _action(l10n.run));
      expect(find.text(l10n.sync_mode_requires_curl_cffi), findsNWidgets(2));
      for (final unavailable in [
        l10n.sync_mode_expert,
        l10n.sync_mode_fastest,
      ]) {
        await _tap(tester, find.text(unavailable));
        final row = tester.widget<AppRow>(
          find.widgetWithText(AppRow, unavailable),
        );
        expect(row.selected, isFalse, reason: unavailable);
      }
      await _tap(tester, find.text(l10n.cancel));
      expect(sync.runs, isEmpty);
      await _tap(tester, _action(l10n.run));
      await _tap(tester, find.text(l10n.sync_mode_fastest));
      await _tap(tester, find.text(l10n.run));
      expect(sync.runs, [('a', SyncFetchMode.fast)]);
    },
    variant: _mobile,
  );

  testWidgets(
    'supported mode is saved and started only after explicit confirmation',
    (tester) async {
      final (:l10n, :sync, container: _) = await _open(
        tester,
        transport: 'native',
      );
      await _tap(tester, _action(l10n.run));
      await _tap(tester, find.text(l10n.sync_mode_expert));
      expect(sync.runs, isEmpty);
      await _tap(tester, find.text(l10n.cancel));
      expect(
        (await SettingsService().loadSettings()).syncFetchMode,
        SyncFetchMode.fast,
      );
      expect(sync.runs, isEmpty);
      await _tap(tester, _action(l10n.run));
      await _tap(tester, find.text(l10n.sync_mode_fastest));
      expect(sync.runs, isEmpty);
      await _tap(tester, find.text(l10n.run));
      expect(sync.runs, [('a', SyncFetchMode.fastest)]);
      expect(
        (await SettingsService().loadSettings()).syncFetchMode,
        SyncFetchMode.fastest,
      );
    },
    variant: _mobile,
  );

  testWidgets('compared profiles without a field diff still render as users', (
    tester,
  ) async {
    final l10n = (await _open(tester)).l10n;
    await _tap(tester, _action(l10n.compare_with_latest));
    await _tap(tester, find.text(l10n.compare_mode_last));
    await _tap(tester, find.widgetWithText(AppRow, l10n.profile_updates));
    expect(find.text('Updated profile', findRichText: true), findsOneWidget);
  }, variant: _ios);

  testWidgets('a viewed snapshot can only be compared with the latest run', (
    tester,
  ) async {
    final l10n = (await _open(tester, viewing: 'R2')).l10n;
    expect(find.text(l10n.viewing_history_banner('R2')), findsOneWidget);
    await _tap(tester, _action(l10n.compare_with_latest));
    expect(find.text(l10n.compare_mode_full), findsOneWidget);
    expect(find.text(l10n.compare_mode_pick), findsNothing);
    expect(find.text(l10n.compare_mode_last), findsNothing);
    // The sheet title and the action can have the same label.
    await _tap(tester, find.text(l10n.compare_with_latest).last);
    expect(find.text(l10n.compare_mode_banner('R2', 'R3')), findsOneWidget);
    expect(find.text(l10n.switch_back_full), findsOneWidget);
    expect(find.text(l10n.compare_mode_pick), findsNothing);
  }, variant: _ios);

  testWidgets('viewing history blocks sync before any mode is chosen', (
    tester,
  ) async {
    final (:l10n, :sync, container: _) = await _open(tester, viewing: 'R1');
    expect(find.text(l10n.viewing_history_banner('R1')), findsOneWidget);
    await _tap(tester, _action(l10n.run));
    expect(find.text(l10n.viewing_history_sync_blocked), findsOneWidget);
    expect(find.text(l10n.sync_mode_title), findsNothing);
    expect(sync.runs, isEmpty);
  }, variant: _ios);

  testWidgets('confirmation cannot start a sync for a different account', (
    tester,
  ) async {
    final (:l10n, :sync, :container) = await _open(
      tester,
      transport: 'curl_cffi',
    );
    await _tap(tester, _action(l10n.run));
    await _tap(tester, find.text(l10n.sync_mode_expert));
    await container
        .read(activeAccountStateProvider.notifier)
        .setActive(container.read(accountsProvider).last);
    await tester.pumpAndSettle();
    await _tap(tester, find.text(l10n.run));
    expect(container.read(activeAccountProvider)?.id, 'b');
    expect(sync.runs, isEmpty);
    expect(
      (await SettingsService().loadSettings()).syncFetchMode,
      SyncFetchMode.fast,
    );
  }, variant: _ios);
}
