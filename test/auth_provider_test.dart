import 'dart:async';

import 'package:autonitor/models/account.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/repositories/account_repository.dart';
import 'package:autonitor/services/secure_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends Fake implements AccountRepository {
  List<Account> accounts = [];
  bool failRead = false;
  bool failDelete = false;
  Completer<List<Account>>? pending;

  @override
  Future<List<Account>> getAllAccounts() async {
    if (failRead) throw StateError('database unavailable');
    if (pending != null) return pending!.future;
    return accounts.toList();
  }

  @override
  Future<void> removeAccount(String id) async {
    if (failDelete) throw StateError('deletion failed');
    accounts.removeWhere((account) => account.id == id);
  }
}

class _Storage extends Fake implements SecureStorageService {
  String? id;
  bool failRead = false;
  Completer<void>? writing;
  final writes = <String?>[];

  @override
  Future<String?> readActiveAccountId() async {
    if (failRead) throw StateError('storage unavailable');
    return id;
  }

  @override
  Future<void> saveActiveAccountId(String value) async {
    await writing?.future;
    writes.add(value);
    id = value;
  }

  @override
  Future<void> deleteActiveAccountId() async {
    writes.add(null);
    id = null;
  }
}

void main() {
  final a = Account(id: 'a', cookie: '');
  final b = Account(id: 'b', cookie: '');
  late ProviderContainer container;
  late _Repository repository;
  late _Storage storage;
  AccountsNotifier accounts() => container.read(accountsProvider.notifier);
  Account? current() => container.read(activeAccountProvider);

  setUp(() {
    repository = _Repository()..accounts = [a, b];
    storage = _Storage()..id = b.id;
    container = ProviderContainer(
      overrides: [
        accountRepositoryProvider.overrideWithValue(repository),
        secureStorageServiceProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);
  });

  test(
    'deleting the active and then the last account persists both changes',
    () async {
      await accounts().loadAccounts();
      expect(current(), same(b));
      await accounts().removeAccount(b.id);
      expect(current(), same(a));
      expect(storage.id, a.id);
      await accounts().removeAccount(a.id);
      expect(current(), isNull);
      expect(container.read(activeAccountStateProvider).isInitialized, isTrue);
      expect(container.read(accountsProvider), isEmpty);
      expect(storage.id, isNull);
      expect(storage.writes, ['a', null]);

      repository.accounts.add(b);
      await accounts().loadAccounts();
      expect(current(), same(b));
      expect(storage.id, b.id);
    },
  );

  test(
    'deleting another account and refreshing preserve the selection',
    () async {
      await accounts().loadAccounts();
      await accounts().removeAccount(a.id);
      final updated = b.copyWith(name: 'Updated');
      repository.accounts = [updated];
      await accounts().loadAccounts();
      expect(current(), same(updated));
      expect(storage.writes, isEmpty);
    },
  );

  test(
    'explicit clear survives refresh and cannot be undone by a late write',
    () async {
      await accounts().loadAccounts();
      final selection = container.read(activeAccountStateProvider.notifier);
      storage.writing = Completer<void>();
      final switchAccount = selection.setActive(a);
      final clear = selection.setActive(null);
      expect(current(), isNull);
      storage.writing!.complete();
      await Future.wait([switchAccount, clear]);
      await accounts().loadAccounts();
      expect(current(), isNull);
      expect(storage.writes, ['a', null]);
      expect(storage.id, isNull);
    },
  );

  test(
    'failed reload and failed deletion preserve both list and selection',
    () async {
      await accounts().loadAccounts();
      repository
        ..failRead = true
        ..failDelete = true;
      await accounts().loadAccounts();
      await expectLater(accounts().removeAccount(b.id), throwsStateError);
      expect(container.read(accountsProvider), [a, b]);
      expect(current(), same(b));
      expect(storage.writes, isEmpty);
      expect(storage.id, b.id);
    },
  );

  test(
    'a failed initial selection read can retry without replacing the stored ID',
    () async {
      storage.failRead = true;
      await accounts().loadAccounts();
      expect(storage.writes, isEmpty);
      expect(current(), isNull);
      expect(container.read(activeAccountStateProvider).loadFailed, isTrue);
      storage.failRead = false;
      await accounts().loadAccounts();
      expect(current(), same(b));
      expect(container.read(activeAccountStateProvider).loadFailed, isFalse);
      storage.failRead = true;
      await accounts().loadAccounts();
      expect(current(), same(b));
      expect(storage.writes, isEmpty);
    },
  );

  test('an older read cannot bring back a deleted account', () async {
    repository.accounts = [b];
    await accounts().loadAccounts();
    repository.pending = Completer<List<Account>>();
    final reload = accounts().loadAccounts();
    await accounts().removeAccount(b.id);
    repository.pending!.complete([b]);
    await reload;
    expect(container.read(accountsProvider), isEmpty);
    expect(current(), isNull);
    expect(storage.id, isNull);
  });

  test('reading the selection alone bootstraps a stale saved ID', () async {
    storage.id = 'missing';
    expect(current(), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(current(), same(a));
    expect(storage.writes, ['a']);
  });

  test('an empty database clears a stale stored ID', () async {
    repository.accounts = [];
    await accounts().loadAccounts();
    expect(current(), isNull);
    expect(storage.writes, [null]);
  });

  test('restore chooses the first restored account and persists it', () async {
    await accounts().loadAccounts();
    await accounts().reloadAccountsAfterRestore();
    expect(current(), same(a));
    expect(storage.id, a.id);
  });
}
