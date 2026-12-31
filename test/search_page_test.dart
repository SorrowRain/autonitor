import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/providers/search_history_provider.dart';
import 'package:autonitor/providers/search_provider.dart';
import 'package:autonitor/repositories/search_repository.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:autonitor/ui/components/user_list_tile.dart';
import 'package:autonitor/ui/search_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoIcons,
        CupertinoSearchTextField,
        CupertinoSlidingSegmentedControl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

final _account = StateProvider((_) => Account(id: 'owner', cookie: ''));

class _Repository extends Fake implements SearchRepository {
  _Repository({this.paginate = false});
  final bool paginate;
  final queries = <SearchParam>[];
  final offsets = <int>[];

  @override
  Future<List<TwitterUser>> searchUsersInContext(
    String ownerId,
    SearchParam param, {
    int? limit,
    int offset = 0,
  }) async {
    queries.add(param);
    offsets.add(offset);
    return List.generate(
      paginate && offset == 0 ? limit! : 1,
      (i) => TwitterUser(
        restId: '${i + offset}',
        name: 'User ${i + offset}',
        screenName: 'user${i + offset}',
      ),
    );
  }
}

Future<AppLocalizations> _open(
  WidgetTester tester,
  _Repository repository, {
  double width = 390,
  double scale = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 844);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeAccountProvider.overrideWith((ref) => ref.watch(_account)),
        appSupportDirProvider.overrideWith((_) async => ''),
        searchRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(
          ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const SearchPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(SearchPage)))!;
}

Finder _action(IconData icon) =>
    find.byWidgetPredicate((w) => w is AppAction && w.icon == icon);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'filter count, reset and equality are independent of selection order',
    () {
      const initial = SearchParam(ownerId: 'owner', query: 'a');
      final filtered = initial.copyWith(
        searchFields: {SearchField.bio, SearchField.name},
        isFollowing: FilterState.yes,
        isProtected: FilterState.no,
        statuses: {AccountStatus.suspended, AccountStatus.normal},
      );
      final reversed = filtered.copyWith(
        searchFields: filtered.searchFields.toList().reversed.toSet(),
        statuses: filtered.statuses.toList().reversed.toSet(),
      );
      expect({filtered: true}[reversed], isTrue);
      expect(filtered.activeFilterCount, 3);
      expect(filtered.resetFilters(), initial);
      final all = filtered.copyWith(statuses: AccountStatus.values.toSet());
      expect(all.normalizeFilters().statuses, isEmpty);
      expect(all.activeFilterCount, 2);
    },
  );

  testWidgets('reselect, debounce, paginate, submit, back and clear history', (
    tester,
  ) async {
    final repository = _Repository(paginate: true);
    final l10n = await _open(tester, repository);
    final native = AppUi.isIOS;
    expect(
      find.byType(native ? CupertinoSearchTextField : TextField),
      findsOneWidget,
    );
    tester.state<SearchPageState>(find.byType(SearchPage)).requestSearchFocus();
    await tester.pumpAndSettle();
    final input = find.byType(EditableText);
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
    await tester.enterText(input, 'us');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(input, 'user');
    await tester.pump(const Duration(milliseconds: 399));
    expect(repository.queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    // The next-page indicator animates until the final page is requested.
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(repository.queries.single.query, 'user');
    final first = tester.widget<UserListTile>(find.byType(UserListTile).first);
    expect(first.highlightQuery, 'user');
    expect(first.customHeroTag, 'search_res_0');
    await tester.drag(find.byType(ListView), const Offset(0, -1600));
    await tester.pumpAndSettle();
    expect(repository.offsets, [0, 20]);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppRow, 'user'), findsOneWidget);
    await tester.tap(_action(Icons.north_west_rounded));
    await tester.pump();
    expect(tester.widget<EditableText>(input).controller.text, 'user');
    await _tap(tester, find.text(l10n.cancel));
    await tester.pump(const Duration(milliseconds: 450));
    expect(repository.offsets, [0, 20]);
    await tester.longPress(find.text('user'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.no_recent_searches), findsOneWidget);
  }, variant: _platforms);

  testWidgets('filters apply the latest query, discard on back and reset', (
    tester,
  ) async {
    final repository = _Repository();
    final l10n = await _open(
      tester,
      repository,
      width: 320,
      scale: 1.3,
      locale: const Locale('zh'),
    );
    final filter = _action(Icons.tune_rounded);
    await tester.enterText(find.byType(EditableText), 'user');
    await tester.pump();
    await _tap(tester, filter);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    await _tap(tester, find.text(l10n.bio));
    await tester.ensureVisible(find.text(l10n.filters_yes).first);
    await tester.pumpAndSettle();
    expect(
      find.byType(
        AppUi.isIOS
            ? CupertinoSlidingSegmentedControl<FilterState>
            : SegmentedButton<FilterState>,
      ),
      findsWidgets,
    );
    await _tap(tester, find.text(l10n.filters_yes).first);
    await tester.scrollUntilVisible(
      find.text(l10n.suspended),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text(l10n.suspended));
    await _tap(tester, find.text(l10n.apply));
    final applied = repository.queries.last;
    expect(applied.query, 'user');
    expect(
      applied.searchFields,
      containsAll([SearchField.bio, SearchField.restId]),
    );
    expect(applied.statuses, {AccountStatus.suspended});
    expect(applied.isFollower, FilterState.yes);
    expect(
      tester.widget<AppSearchBar>(find.byType(AppSearchBar)).filterCount,
      2,
    );
    await _tap(tester, filter);
    await _tap(tester, _action(Icons.restart_alt_rounded));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(repository.queries.last, applied);
    await _tap(tester, filter);
    await _tap(tester, _action(Icons.restart_alt_rounded));
    await _tap(tester, find.text(l10n.apply));
    expect(repository.queries.last, applied.resetFilters());
    expect(
      tester.widget<AppSearchBar>(find.byType(AppSearchBar)).filterCount,
      0,
    );
  }, variant: _platforms);

  testWidgets('an open filter draft cannot change another account', (
    tester,
  ) async {
    final repo = _Repository();
    final l10n = await _open(tester, repo);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SearchPage)),
      listen: false,
    );
    await tester.enterText(find.byType(EditableText), 'user');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    await _tap(tester, _action(Icons.tune_rounded));
    await _tap(tester, find.text(l10n.bio));
    container.read(_account.notifier).state = Account(id: 'other', cookie: '');
    await tester.pumpAndSettle();
    await _tap(tester, find.text(l10n.apply));
    expect(
      repo.queries.last,
      const SearchParam(ownerId: 'other', query: 'user'),
    );
    expect(repo.queries, hasLength(2));
  }, variant: _platforms);

  testWidgets('clearing history also removes recent users', (tester) async {
    final l10n = await _open(tester, _Repository(), width: 320, scale: 1.5);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SearchPage)),
      listen: false,
    );
    await container
        .read(searchHistoryProvider.notifier)
        .addSearchTerm('example');
    await container
        .read(recentUsersProvider.notifier)
        .addUser(
          const TwitterUser(
            restId: 'recent',
            name: 'Recent',
            screenName: 'recent',
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('@recent'), findsOneWidget);
    expect(find.text('example'), findsOneWidget);
    await _tap(tester, _action(Icons.delete_outline));
    expect(container.read(searchHistoryProvider), isEmpty);
    expect(container.read(recentUsersProvider), isEmpty);
    expect(find.text(l10n.no_recent_searches), findsOneWidget);
  }, variant: _platforms);

  testWidgets('clear during debounce keeps history usable above the keyboard', (
    tester,
  ) async {
    final repo = _Repository();
    final l10n = await _open(tester, repo, width: 320, scale: 1.3);
    tester.view.viewInsets = const FakeViewPadding(bottom: 550);
    await tester.enterText(find.byType(EditableText), 'typing');
    await tester.pump();
    final clear = AppUi.isIOS
        ? find.descendant(
            of: find.byType(CupertinoSearchTextField),
            matching: find.byIcon(CupertinoIcons.xmark_circle_fill),
          )
        : find.byIcon(Icons.close_rounded);
    await tester.tap(clear);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(repo.queries, isEmpty);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(find.text(l10n.no_recent_searches), findsOneWidget);
  }, variant: _platforms);
}
