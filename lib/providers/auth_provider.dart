import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/account.dart';
import '../services/secure_storage_service.dart';
import '../repositories/account_repository.dart';
import 'package:async/async.dart';
import 'package:async_locks/async_locks.dart';
import 'package:autonitor/services/log_service.dart';

class RefreshResult {
  final String accountId;
  final bool success;
  final String? error;
  RefreshResult({required this.accountId, required this.success, this.error});
}

class ActiveAccountState {
  const ActiveAccountState.loading() : this._(null, false, false);
  const ActiveAccountState.failed() : this._(null, false, true);
  const ActiveAccountState.ready(Account? account)
    : this._(account, true, false);
  const ActiveAccountState._(this.account, this.isInitialized, this.loadFailed);

  final Account? account;
  final bool isInitialized;
  final bool loadFailed;
}

final accountsProvider = StateNotifierProvider<AccountsNotifier, List<Account>>(
  AccountsNotifier.new,
);

class ActiveAccountNotifier extends StateNotifier<ActiveAccountState> {
  ActiveAccountNotifier(Ref ref)
    : _storage = ref.read(secureStorageServiceProvider),
      super(const ActiveAccountState.loading());

  final SecureStorageService _storage;
  final _writes = Lock();

  void _initialLoadFailed() {
    if (!state.isInitialized) state = const ActiveAccountState.failed();
  }

  Future<void> setActive(Account? account) {
    state = ActiveAccountState.ready(account);
    // Keep keychain writes in selection order, including a subsequent clear.
    return _writes.run(
      () => account == null
          ? _storage.deleteActiveAccountId()
          : _storage.saveActiveAccountId(account.id),
    );
  }

  Future<void> _reconcile(
    List<Account> accounts, {
    String? storedId,
    required bool wasEmpty,
    bool afterRestore = false,
  }) async {
    // A deliberate clear survives a profile refresh. Adding the first
    // account or restoring a database starts a new selection.
    if (!afterRestore &&
        state.isInitialized &&
        state.account == null &&
        !wasEmpty) {
      return;
    }
    final id = state.isInitialized ? state.account?.id : storedId;
    final selected = afterRestore
        ? accounts.firstOrNull
        : accounts.where((account) => account.id == id).firstOrNull ??
              accounts.firstOrNull;
    if (afterRestore || selected?.id != id) {
      await setActive(selected);
    } else if (!state.isInitialized || !identical(state.account, selected)) {
      state = ActiveAccountState.ready(selected);
    }
  }
}

final activeAccountStateProvider =
    StateNotifierProvider<ActiveAccountNotifier, ActiveAccountState>((ref) {
      // Reading the selection alone must start the initial list load.
      ref.read(accountsProvider.notifier);
      return ActiveAccountNotifier(ref);
    });

final activeAccountProvider = Provider<Account?>((ref) {
  return ref.watch(activeAccountStateProvider).account;
});

class AccountsNotifier extends StateNotifier<List<Account>> {
  final Ref _ref;
  final AccountRepository _accountRepository;
  int _revision = 0;

  AccountsNotifier(this._ref)
    : _accountRepository = _ref.read(accountRepositoryProvider),
      super([]) {
    loadAccounts();
  }

  Future<void> loadAccounts() => _loadAccounts();

  Future<void> _loadAccounts({bool afterRestore = false}) async {
    final revision = ++_revision;
    final List<Account> accounts;
    String? storedId;
    try {
      accounts = await _accountRepository.getAllAccounts();
    } catch (error) {
      _readFailed(revision, error);
      return;
    }
    if (!mounted || revision != _revision) return;
    if (!afterRestore && !_ref.read(activeAccountStateProvider).isInitialized) {
      final storage = _ref.read(secureStorageServiceProvider);
      try {
        storedId = await storage.readActiveAccountId();
      } catch (error) {
        _readFailed(revision, error);
        return;
      }
      if (!mounted || revision != _revision) return;
    }
    await _publish(accounts, storedId: storedId, afterRestore: afterRestore);
  }

  // Preserve an existing selection on transient read failures. A cold start
  // needs a retry action instead of an endless loading indicator.
  void _readFailed(int revision, Object error) {
    if (!mounted || revision != _revision) return;
    logger.e('Could not load accounts or selection (${error.runtimeType}).');
    _ref.read(activeAccountStateProvider.notifier)._initialLoadFailed();
  }

  Future<void> _publish(
    List<Account> accounts, {
    String? storedId,
    bool afterRestore = false,
  }) {
    final wasEmpty = state.isEmpty;
    state = accounts;
    return _ref
        .read(activeAccountStateProvider.notifier)
        ._reconcile(
          accounts,
          storedId: storedId,
          wasEmpty: wasEmpty,
          afterRestore: afterRestore,
        );
  }

  Future<void> addAccount(String cookie) async {
    await _accountRepository.addAccount(cookie);
    await loadAccounts();
  }

  Future<void> updateAccountCookie(String id, String cookie) async {
    if (cookie.trim().isEmpty) {
      throw ArgumentError.value(cookie, 'cookie', 'Cookie cannot be empty.');
    }
    await _accountRepository.updateAccountCookie(id, cookie.trim());
    await loadAccounts();
  }

  /// Reloads restored account profiles while preserving credentials already
  /// stored on this device. Backups never include cookies, so an existing
  /// cookie is the only valid credential for a restored account.
  Future<void> reloadAccountsAfterRestore() =>
      _loadAccounts(afterRestore: true);

  Future<void> removeAccount(String id) async {
    await _accountRepository.removeAccount(id);
    if (!mounted) return;
    // Commit the known deletion even if the next database read fails. An
    // older profile refresh must not bring this account back into the UI.
    _revision++;
    await _publish(state.where((account) => account.id != id).toList());
  }

  Future<List<RefreshResult>> refreshAllAccountProfiles(
    List<Account> accounts,
  ) async {
    final semaphore = Semaphore(5);
    final group = FutureGroup<RefreshResult>();
    for (final account in accounts) {
      group.add(
        Future(() async {
          await semaphore.acquire();
          try {
            await _accountRepository.refreshAccountProfile(account);
            return RefreshResult(accountId: account.id, success: true);
          } catch (e) {
            return RefreshResult(
              accountId: account.id,
              success: false,
              error: e.toString(),
            );
          } finally {
            semaphore.release();
          }
        }),
      );
    }
    group.close();
    return await group.future;
  }
}
