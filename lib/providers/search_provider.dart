import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/twitter_user.dart';
import '../repositories/search_repository.dart';
import 'package:autonitor/services/log_service.dart';
import '../main.dart'; // For databaseProvider

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return SearchRepository(db);
});

enum SearchField { restId, screenName, name, bio, location, link }

enum FilterState { all, yes, no }

enum AccountStatus { normal, suspended, deactivated, temporarilyRestricted }

@immutable
class UserLookupParam {
  final String ownerId;
  final String screenName;

  const UserLookupParam({required this.ownerId, required this.screenName});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserLookupParam &&
          ownerId == other.ownerId &&
          screenName == other.screenName;

  @override
  int get hashCode => Object.hash(ownerId, screenName);
}

final localUserByScreenNameProvider =
    FutureProvider.autoDispose.family<TwitterUser?, UserLookupParam>(
      (ref, param) => ref
          .read(searchRepositoryProvider)
          .findUserByScreenName(param.ownerId, param.screenName),
    );

@immutable
class SearchParam {
  final String ownerId;
  final String query;

  // Complex Filters
  final Set<SearchField> searchFields;
  final FilterState isProtected;
  final FilterState isVerified;
  final FilterState isFollower;
  final FilterState isFollowing;
  final Set<AccountStatus> statuses;

  const SearchParam({
    required this.ownerId,
    required this.query,
    this.searchFields = const {
      SearchField.restId,
      SearchField.screenName,
      SearchField.name,
    },
    this.isProtected = FilterState.all,
    this.isVerified = FilterState.all,
    this.isFollower = FilterState.all,
    this.isFollowing = FilterState.all,
    this.statuses = const {},
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchParam &&
          runtimeType == other.runtimeType &&
          ownerId == other.ownerId &&
          query == other.query &&
          setEquals(searchFields, other.searchFields) &&
          isProtected == other.isProtected &&
          isVerified == other.isVerified &&
          isFollower == other.isFollower &&
          isFollowing == other.isFollowing &&
          setEquals(statuses, other.statuses);

  @override
  int get hashCode =>
      ownerId.hashCode ^
      query.hashCode ^
      Object.hashAllUnordered(searchFields) ^
      isProtected.hashCode ^
      isVerified.hashCode ^
      isFollower.hashCode ^
      isFollowing.hashCode ^
      Object.hashAllUnordered(statuses);

  // Search fields change where to look, not the number of active filters.
  int get activeFilterCount =>
      [isFollower, isFollowing, isProtected, isVerified]
          .where((state) => state != FilterState.all)
          .length +
      (statuses.isNotEmpty && !_allStatuses ? 1 : 0);

  bool get _allStatuses => statuses.length == AccountStatus.values.length;

  SearchParam resetFilters() => SearchParam(ownerId: ownerId, query: query);

  SearchParam normalizeFilters() =>
      _allStatuses ? copyWith(statuses: const {}) : this;

  SearchParam copyWith({
    String? ownerId,
    String? query,
    Set<SearchField>? searchFields,
    FilterState? isProtected,
    FilterState? isVerified,
    FilterState? isFollower,
    FilterState? isFollowing,
    Set<AccountStatus>? statuses,
  }) {
    return SearchParam(
      ownerId: ownerId ?? this.ownerId,
      query: query ?? this.query,
      searchFields: searchFields ?? this.searchFields,
      isProtected: isProtected ?? this.isProtected,
      isVerified: isVerified ?? this.isVerified,
      isFollower: isFollower ?? this.isFollower,
      isFollowing: isFollowing ?? this.isFollowing,
      statuses: statuses ?? this.statuses,
    );
  }
}

const int _kSearchResultsPageSize = 20; // Increased slightly

// Riverpod reuses the notifier across refreshes. Each build owns its own
// accumulator and request lock, including while the previous page is in flight.
class _SearchPages {
  final users = <TwitterUser>[];
  bool hasMore = false;
  bool fetching = false;
}

class SearchResultsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<TwitterUser>, SearchParam> {
  _SearchPages? _pages;

  @override
  Future<List<TwitterUser>> build(SearchParam arg) {
    final pages = _SearchPages();
    _pages = pages;
    ref.onDispose(() => _pages = null);
    return _fetchPage(pages);
  }

  Future<List<TwitterUser>> _fetchPage(_SearchPages pages) async {
    final repository = ref.read(searchRepositoryProvider);
    try {
      final newUsers = await repository.searchUsersInContext(
        arg.ownerId,
        arg.query.isEmpty ? SearchParam(ownerId: arg.ownerId, query: '') : arg,
        limit: _kSearchResultsPageSize,
        offset: pages.users.length,
      );

      if (_pages != pages) return newUsers;
      pages.hasMore = newUsers.length >= _kSearchResultsPageSize;
      pages.users.addAll(newUsers);
      return List<TwitterUser>.from(pages.users);
    } catch (e, s) {
      if (_pages != pages) rethrow;
      logger.e(
        "SearchResultsNotifier: Error fetching page",
        error: e,
        stackTrace: s,
      );
      rethrow;
    }
  }

  Future<void> fetchMore() async {
    final pages = _pages;
    if (pages == null || !pages.hasMore || pages.fetching || state.isLoading) {
      return;
    }
    pages.fetching = true;
    try {
      final users = await _fetchPage(pages);
      if (_pages == pages) state = AsyncData(users);
    } catch (e, s) {
      if (_pages == pages) state = AsyncValue.error(e, s);
    } finally {
      pages.fetching = false;
    }
  }

  bool hasMore() => _pages?.hasMore ?? false;
}

final searchResultsProvider = AsyncNotifierProvider.family
    .autoDispose<SearchResultsNotifier, List<TwitterUser>, SearchParam>(
      () => SearchResultsNotifier(),
    );

/// 用户曾用名（改名记录），详情页展示用。
final formerScreenNamesProvider = FutureProvider.autoDispose.family<List<String>, ({String ownerId, String userId})>((ref, key) {
  return ref.read(searchRepositoryProvider).getFormerScreenNames(key.ownerId, key.userId);
});
