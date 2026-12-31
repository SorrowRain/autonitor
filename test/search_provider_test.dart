import 'dart:async';

import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/providers/search_provider.dart';
import 'package:autonitor/repositories/search_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SearchRepository extends Fake implements SearchRepository {
  final offsets = <int>[];
  final requests = <Completer<List<TwitterUser>>>[];

  @override
  Future<List<TwitterUser>> searchUsersInContext(
    String ownerId,
    SearchParam param, {
    int? limit,
    int offset = 0,
  }) {
    offsets.add(offset);
    final request = Completer<List<TwitterUser>>();
    requests.add(request);
    return request.future;
  }
}

List<TwitterUser> _users(String prefix, [int count = 20]) => List.generate(
  count,
  (index) => TwitterUser(restId: '$prefix-$index', screenName: prefix),
);

void main() {
  const param = SearchParam(ownerId: 'owner', query: 'user');
  final provider = searchResultsProvider(param);
  late _SearchRepository repository;
  late ProviderContainer container;
  late SearchResultsNotifier notifier;

  setUp(() {
    repository = _SearchRepository();
    container = ProviderContainer(
      overrides: [searchRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});
    notifier = container.read(provider.notifier);
  });

  test(
    'family invalidation refreshes all keys and ignores a late first page',
    () async {
      final other = searchResultsProvider(param.copyWith(query: 'other'));
      container.listen(other, (_, _) {});
      container.invalidate(searchResultsProvider);
      final fresh = container.read(provider.future);
      final freshOther = container.read(other.future);
      unawaited(notifier.fetchMore());
      expect(repository.offsets, [0, 0, 0, 0]);

      final first = _users('fresh');
      repository.requests[2].complete(first);
      repository.requests[3].complete(_users('other', 1));
      expect(await fresh, first);
      expect((await freshOther).single.screenName, 'other');
      repository.requests[0].complete(_users('old', 1));
      repository.requests[1].completeError(StateError('stale first page'));
      await container.pump();
      expect(notifier.hasMore(), isTrue);
      expect(container.read(other).requireValue.single.screenName, 'other');
      expect(container.read(other.notifier).hasMore(), isFalse);
      final more = notifier.fetchMore();
      expect(repository.offsets.last, first.length);
      final last = _users('last', 1);
      repository.requests.last.complete(last);
      await more;
      expect(container.read(provider).requireValue, [...first, ...last]);
    },
  );

  for (final failed in [false, true]) {
    test(
      'late pagination (failed: $failed) cannot write or unlock a new request',
      () async {
        repository.requests.single.complete(_users('old'));
        await container.read(provider.future);
        final pending = notifier.fetchMore();
        container.invalidate(searchResultsProvider);
        unawaited(notifier.fetchMore());
        final fresh = container.read(provider.future);
        unawaited(notifier.fetchMore());
        expect(repository.offsets, [0, 20, 0]);
        final first = _users('fresh');
        repository.requests[2].complete(first);
        await fresh;
        final more = notifier.fetchMore();
        if (failed) {
          repository.requests[1].completeError(StateError('stale page'));
        } else {
          repository.requests[1].complete(_users('stale page'));
        }
        await pending;
        expect(container.read(provider).requireValue, first);
        unawaited(notifier.fetchMore());
        expect(repository.offsets, [0, 20, 0, 20]);
        final last = _users('last', 1);
        repository.requests.last.complete(last);
        await more;
        expect(container.read(provider).requireValue, [...first, ...last]);
        expect(notifier.hasMore(), isFalse);
      },
    );
  }

  test('a late first page cannot revive an auto-disposed search', () async {
    final other = searchResultsProvider(param.copyWith(query: 'disposable'));
    final subscription = container.listen(other, (_, _) {});
    final old = container.read(other.notifier);
    subscription.close();
    await container.pump();
    expect(container.exists(other), isFalse);
    repository.requests.last.complete(_users('late'));
    await container.pump();
    expect(old.hasMore(), isFalse);
    await old.fetchMore();
    expect(repository.offsets, [0, 0]);
  });

  test('auto-disposed pagination cannot publish or start more work', () async {
    final other = searchResultsProvider(param.copyWith(query: 'disposable'));
    final subscription = container.listen(other, (_, _) {});
    final old = container.read(other.notifier);
    repository.requests.last.complete(_users('first'));
    await container.read(other.future);
    final pending = old.fetchMore();
    subscription.close();
    await container.pump();
    expect(container.exists(other), isFalse);
    repository.requests.last.complete(_users('late'));
    await pending;
    expect(old.hasMore(), isFalse);
    await old.fetchMore();
    expect(repository.offsets, [0, 0, 20]);
  });
}
