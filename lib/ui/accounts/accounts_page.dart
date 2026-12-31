import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:autonitor/ui/components/task_progress_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account_list.dart';
import 'account_login.dart';

class AccountsPage extends ConsumerStatefulWidget {
  final bool useSideNav;
  const AccountsPage({super.key, this.useSideNav = false});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  bool _busy = false;

  void _notify(String message, {bool failure = false}) {
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              color: failure
                  ? colors.onErrorContainer
                  : colors.onPrimaryContainer,
            ),
          ),
          backgroundColor: failure
              ? colors.errorContainer
              : colors.primaryContainer,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // Lock the entire operation, including the chooser and confirmation, before
  // awaiting anything. A second tap can arrive before the next frame.
  Future<void> _run(Future<void> Function() action, String fallback) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) _notify(_safeError(error, fallback), failure: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeError(Object error, String fallback) {
    if (!mounted) return fallback;
    final l10n = AppLocalizations.of(context)!;
    return switch (error) {
      AccountCookieError.missingId => l10n.cookie_missing_account_id,
      AccountCookieError.wrongAccount => l10n.cookie_wrong_account,
      AccountCookieError.wrongProfile => l10n.cookie_wrong_profile,
      _ => fallback,
    };
  }

  Future<void> _saveCookie(String input, [Account? account]) async {
    if (!mounted) return;
    final notifier = ref.read(accountsProvider.notifier);
    final cookie = input.trim();
    if (account == null) {
      await notifier.addAccount(cookie);
    } else {
      await notifier.updateAccountCookie(account.id, cookie);
    }
  }

  Future<void> _addAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final method = await AccountLogin.choose(context);
    if (!mounted || method == null) return;
    if (method == AccountLogin.manual) {
      if (await _editCookie() != true) return;
    } else {
      final cookie = await AccountLogin.openBrowser(context);
      if (!mounted || cookie == null || cookie.isEmpty) return;
      await withTaskProgress(
        context,
        l10n.saving_account,
        () => _saveCookie(cookie),
      );
    }
    if (mounted) _notify(l10n.account_added_successfully);
  }

  Future<bool?> _editCookie([Account? account]) {
    final l10n = AppLocalizations.of(context)!;
    return AppTextEditor(
      title: account == null ? l10n.manual_cookie : l10n.cookie,
      initialValue: account?.cookie ?? '',
      placeholder: 'auth_token=...; twid=u%3D...',
      helper: account?.cookie.isEmpty == true
          ? l10n.restored_account_cookie_required
          : null,
      style: AppType.footnote.copyWith(
        fontFamily: 'monospace',
        fontFamilyFallback: AppTheme.monospaceFallback,
      ),
      copy: account?.cookie.isNotEmpty == true ? l10n.copy : null,
      cancel: l10n.cancel,
      accept: l10n.ok,
      emptyError: l10n.no_cookie_found,
      errorMessage: (error) => _safeError(error, l10n.browser_login_error),
      onSave: (input) => _saveCookie(input, account),
    ).show(context);
  }

  Future<void> _delete(Account account) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialog.confirm(
      context,
      title: l10n.delete,
      content: Text(l10n.confirm_delete_account(account.id)),
      cancel: l10n.cancel,
      accept: l10n.delete,
      destructive: true,
    );
    if (mounted && confirmed == true) {
      await ref.read(accountsProvider.notifier).removeAccount(account.id);
    }
  }

  Future<void> _refresh() async {
    final accounts = ref.read(accountsProvider);
    if (accounts.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final notifier = ref.read(accountsProvider.notifier);
    final results = await withTaskProgress(
      context,
      l10n.sync_stage_refreshing_profile,
      () async {
        final results = await notifier.refreshAllAccountProfiles(accounts);
        if (mounted) await notifier.loadAccounts();
        return results;
      },
    );
    if (!mounted) return;
    final successes = results.where((r) => r.success).length;
    final failures = results.length - successes;
    _notify(
      [
        '${l10n.refresh} · $successes / ${results.length}',
        if (failures > 0) '${l10n.sync_stage_failed} · $failures',
      ].join('   '),
      failure: failures > 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accounts = ref.watch(accountsProvider);
    final mediaDir = ref.watch(appSupportDirProvider).value;
    return AppPage(
      title: l10n.accounts,
      actions: [
        if (accounts.isNotEmpty)
          AppAction(
            icon: Icons.refresh_rounded,
            label: l10n.refresh,
            onPressed: _busy
                ? null
                : () => _run(_refresh, l10n.sync_stage_failed),
          ),
      ],
      primaryAction: AppAction(
        icon: Icons.add_rounded,
        label: l10n.new_account,
        onPressed: _busy
            ? null
            : () => _run(_addAccount, l10n.browser_login_error),
      ),
      body: accounts.isEmpty
          ? AppEmptyState(
              icon: Icons.no_accounts_outlined,
              title: l10n.no_accounts_added,
            ).centered()
          : AccountList(
              accounts: accounts,
              mediaDir: mediaDir,
              useSideNav: widget.useSideNav,
              onEdit: _busy
                  ? null
                  : (account) => _run(
                      () => _editCookie(account),
                      l10n.browser_login_error,
                    ),
              onDelete: _busy
                  ? null
                  : (account) => _run(
                      () => _delete(account),
                      '${l10n.save_error}${l10n.accounts}',
                    ),
            ),
    );
  }
}
