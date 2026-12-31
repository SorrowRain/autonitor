import 'dart:async';

import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/providers/search_history_provider.dart';
import 'package:autonitor/providers/search_provider.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:autonitor/ui/components/user_list_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'search_filters_page.dart';
import 'subpages/user/profile/user_detail_page.dart';

export 'search_filters_page.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => SearchPageState();
}

class SearchPageState extends ConsumerState<SearchPage>
    with AutomaticKeepAliveClientMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late SearchParam _param;
  Timer? _debounce;
  String _lastInput = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final owner = activeAccountProvider.select((account) => account?.id);
    _param = SearchParam(ownerId: ref.read(owner) ?? '', query: '');
    ref.listenManual(owner, (_, id) {
      setState(
        () => _param = SearchParam(ownerId: id ?? '', query: _param.query),
      );
    });
    _controller.addListener(_onInput);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void requestSearchFocus() => _focusNode.requestFocus();

  void _onInput() {
    final query = _controller.text.trim();
    if (query == _lastInput) return;
    _lastInput = query;
    _debounce?.cancel();
    if (query.isEmpty) {
      _setQuery(query);
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 400),
        () => _setQuery(query),
      );
    }
  }

  void _setQuery(String query) {
    if (query == _param.query) return;
    setState(() => _param = _param.copyWith(query: query));
  }

  void _fill(String term) {
    _controller.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
  }

  void _submitSearch(String text) {
    final query = text.trim();
    if (query.isEmpty) return;
    _focusNode.unfocus();
    ref.read(searchHistoryProvider.notifier).addSearchTerm(query);
    _fill(query);
    _debounce?.cancel();
    _setQuery(query);
  }

  Future<void> openComplexSearchFilters() async {
    if (_param.ownerId.isEmpty || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    _focusNode.unfocus();
    final initial = _param;
    final result = await Navigator.push<SearchParam>(
      context,
      MaterialPageRoute(
        builder: (_) => SearchFiltersPage(initialParam: initial),
        fullscreenDialog: true,
      ),
    );
    if (!mounted || result == null || result.ownerId != _param.ownerId) return;
    // A pending edit may have finished debouncing while the sheet was open.
    setState(() => _param = result.copyWith(query: _param.query));
  }

  void _openUser(TwitterUser user, String heroTag, {String? query}) {
    if (_param.ownerId.isEmpty || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    final ownerId = _param.ownerId;
    _focusNode.unfocus();
    if (query != null) {
      ref.read(searchHistoryProvider.notifier).addSearchTerm(query);
    }
    ref.read(recentUsersProvider.notifier).addUser(user);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            UserDetailPage(user: user, ownerId: ownerId, heroTag: heroTag),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final visible = Visibility.of(context);
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, child) => PopScope(
        canPop: !visible || value.text.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (visible && !didPop) _controller.clear();
        },
        child: child!,
      ),
      child: GestureDetector(
        onTap: _focusNode.unfocus,
        child: AppPage(
          title: l10n.search,
          materialAppBar: false,
          body: Column(
            children: [
              AppSearchBar(
                controller: _controller,
                focusNode: _focusNode,
                placeholder: l10n.search,
                cancelLabel: l10n.cancel,
                filterLabel: l10n.filter,
                filterCount: _param.activeFilterCount,
                onFilter: _param.ownerId.isEmpty
                    ? null
                    : openComplexSearchFilters,
                onSubmitted: _submitSearch,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _param.query.isEmpty
                      ? KeyedSubtree(
                          key: const ValueKey('search_history'),
                          child: _buildHistoryList(context, l10n),
                        )
                      : KeyedSubtree(
                          key: const ValueKey('search_results'),
                          child: _buildPaginatedResults(context, l10n, _param),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _centered(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 800),
      child: child,
    ),
  );

  Widget _empty(IconData icon, String title) =>
      AppEmptyState(icon: icon, title: title).centered();

  Widget _buildHistoryList(BuildContext context, AppLocalizations l10n) {
    final history = ref.watch(searchHistoryProvider);
    final recentUsers = ref.watch(recentUsersProvider);
    if (history.isEmpty && recentUsers.isEmpty) {
      return _empty(Icons.search_rounded, l10n.no_recent_searches);
    }
    final mediaDir = ref.watch(appSupportDirProvider).value;
    return ListView(
      padding: AppPage.listPadding(context, standardBottom: 110),
      children: [
        _centered(
          AppSectionTitle(
            l10n.recent_searches,
            trailing: AppAction(
              icon: Icons.delete_outline,
              label: l10n.clear_search_history,
              onPressed: () {
                ref.read(searchHistoryProvider.notifier).clearHistory();
                ref.read(recentUsersProvider.notifier).clear();
              },
            ),
          ),
        ),
        if (recentUsers.isNotEmpty)
          _centered(
            RecentUserStrip(
              users: recentUsers,
              mediaDir: mediaDir,
              onOpen: _param.ownerId.isEmpty ? null : _openUser,
            ),
          ),
        if (history.isNotEmpty)
          _centered(
            AppGroup(
              children: [
                for (final term in history)
                  GestureDetector(
                    onLongPress: () => ref
                        .read(searchHistoryProvider.notifier)
                        .removeSearchTerm(term),
                    child: AppRow(
                      title: term,
                      onTap: () => _submitSearch(term),
                      trailing: AppAction(
                        icon: Icons.north_west_rounded,
                        label: term,
                        onPressed: () {
                          _fill(term);
                          requestSearchFocus();
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPaginatedResults(
    BuildContext context,
    AppLocalizations l10n,
    SearchParam param,
  ) {
    if (param.ownerId.isEmpty) {
      return _empty(Icons.person_off_outlined, l10n.no_active_account_error);
    }
    final provider = searchResultsProvider(param);
    final mediaDir = ref.watch(appSupportDirProvider).value;
    final results = ref.watch(provider);
    return results.when(
      skipLoadingOnRefresh: false,
      loading: () => const Center(child: CircularProgressIndicator.adaptive()),
      error: (_, _) =>
          _empty(Icons.warning_amber_rounded, l10n.failed_to_load_user_list),
      data: (users) {
        if (users.isEmpty) {
          return _empty(Icons.search_rounded, l10n.no_users_in_this_category);
        }
        final notifier = ref.read(provider.notifier);
        return NotificationListener<ScrollUpdateNotification>(
          onNotification: (event) {
            if (event.depth == 0 &&
                event.metrics.extentAfter <= 500 &&
                param == _param &&
                notifier.hasMore()) {
              notifier.fetchMore();
            }
            return false;
          },
          child: ListView.builder(
            primary: false,
            scrollCacheExtent: ScrollCacheExtent.pixels(8000),
            itemCount: users.length + (notifier.hasMore() ? 1 : 0),
            padding: AppPage.listPadding(
              context,
              standardBottom: 110,
              top: 0,
            ).copyWith(left: 0, right: 0),
            itemBuilder: (context, index) {
              if (index == users.length) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 3),
                    ),
                  ),
                );
              }
              final user = users[index];
              final heroTag = 'search_res_${user.restId}';
              return _centered(
                Column(
                  key: ValueKey(user.restId),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UserListTile(
                      user: user,
                      mediaDir: mediaDir,
                      customHeroTag: heroTag,
                      highlightQuery: param.query,
                      onTap: () => _openUser(user, heroTag, query: param.query),
                    ),
                    const Divider(height: 1),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
