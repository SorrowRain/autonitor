import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/models/app_settings.dart';
import 'package:autonitor/models/cache_data.dart';
import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/providers/analysis_provider.dart';
import 'package:autonitor/providers/auth_provider.dart';
import 'package:autonitor/providers/commits_provider.dart';
import 'package:autonitor/providers/media_provider.dart';
import 'package:autonitor/providers/report_providers.dart';
import 'package:autonitor/providers/settings_provider.dart';
import 'package:autonitor/services/database.dart';
import 'package:autonitor/ui/accounts/account_identity.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:autonitor/ui/subpages/user/profile/user_detail_page.dart';
import 'package:autonitor/ui/subpages/user/user_list_page.dart';
import 'package:autonitor/utils/follow_user_mapper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'analysis_page.dart';
import 'commits_page.dart';

part 'home_widgets.dart';

enum _Comparison { full, last, pick }

class HomePage extends ConsumerStatefulWidget {
  final VoidCallback onNavigateToAccounts;
  const HomePage({super.key, required this.onNavigateToAccounts});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _choosingSync = false;

  String? get _activeId => ref.read(activeAccountProvider)?.id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final selection = ref.watch(activeAccountStateProvider);
    final account = selection.account;
    final mode = ref.watch(homeCompareModeProvider);
    // A specific snapshot belongs to one account, even when the account
    // changes from another tab.
    ref.listen(activeAccountProvider.select((account) => account?.id), (_, _) {
      if (ref.read(homeCompareModeProvider).targetRunId != null) {
        ref.invalidate(homeCompareModeProvider);
      }
    });

    return AppPage(
      title: l10n.app_title,
      actions: [
        if (account != null) ...[
          AppAction(
            icon: Icons.compare_arrows_rounded,
            label: l10n.compare_with_latest,
            selected: mode.isCompareMode,
            onPressed: () => _chooseComparison(account.id, mode),
          ),
          AppAction(
            icon: Icons.history_rounded,
            label: l10n.all_db_history,
            onPressed: () => _openHistory(account.id),
          ),
        ],
      ],
      primaryAction: account == null || ref.watch(analysisIsRunningProvider)
          ? null
          : AppAction(
              icon: Icons.sync_rounded,
              label: l10n.run,
              onPressed: () => _chooseSyncMode(account.id),
            ),
      body: switch (selection) {
        ActiveAccountState(loadFailed: true) => AppEmptyState(
          icon: Icons.warning_amber_rounded,
          title: l10n.failed_to_load_user_list,
          action: AppButton(
            label: l10n.refresh,
            onPressed: () => ref.read(accountsProvider.notifier).loadAccounts(),
          ),
        ).centered(),
        ActiveAccountState(isInitialized: false) => const Center(
          child: CircularProgressIndicator.adaptive(),
        ),
        ActiveAccountState(account: final account?) => _accountView(
          account,
          mode,
          l10n,
        ),
        _ => _noAccount(l10n),
      },
    );
  }

  Future<void> _switchAccount(String ownerId) async {
    final selected = await AppSheet.show<String>(
      context,
      title: AppLocalizations.of(context)!.switch_account,
      child: const _AccountPicker(),
    );
    if (selected == null || !mounted || _activeId != ownerId) return;
    final account = ref
        .read(accountsProvider)
        .where((a) => a.id == selected)
        .firstOrNull;
    if (account != null && account.id != ownerId) {
      await ref.read(activeAccountStateProvider.notifier).setActive(account);
    }
  }

  Future<void> _openHistory(String ownerId) async {
    if (_activeId != ownerId) return;
    final cache = ref.read(cacheProvider).valueOrNull;
    final current = cache?.accountId == ownerId ? cache : null;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommitsPage(
          lastRunId: current?.lastRunId ?? '',
          lastUpdateTime: current?.lastUpdateTime,
          activeAccountId: ownerId,
        ),
      ),
    );
  }

  Future<void> _switchBack(String ownerId) async {
    if (_activeId != ownerId) return;
    await ref.read(syncLogsProvider(ownerId).notifier).switchBack();
  }

  Future<void> _chooseComparison(String ownerId, HomeCompareMode mode) async {
    final l10n = AppLocalizations.of(context)!;
    final viewing = await ref.read(viewingRunProvider(ownerId).future);
    if (!mounted || _activeId != ownerId) return;
    final selected = await AppChoices.show<_Comparison>(
      context,
      title: l10n.compare_with_latest,
      choices: [
        AppChoice(
          value: _Comparison.full,
          label: l10n.compare_mode_full,
          selected: !mode.isCompareMode,
        ),
        AppChoice(
          value: _Comparison.last,
          label: viewing == null
              ? l10n.compare_mode_last
              : l10n.compare_with_latest,
          selected: mode.isCompareMode && mode.targetRunId == null,
        ),
        if (viewing == null)
          AppChoice(
            value: _Comparison.pick,
            label: l10n.compare_mode_pick,
            icon: Icons.history_rounded,
            selected: mode.targetRunId != null,
          ),
      ],
    );
    if (selected == null || !mounted || _activeId != ownerId) return;
    if (selected == _Comparison.pick) {
      await _pickSnapshot(ownerId);
      return;
    }
    final notifier = ref.read(homeCompareModeProvider.notifier);
    notifier.state = selected == _Comparison.full
        ? const HomeCompareMode.full()
        : const HomeCompareMode.lastSnapshot();
  }

  Future<void> _pickSnapshot(String ownerId) async {
    final l10n = AppLocalizations.of(context)!;
    final logs = await ref.read(syncLogsProvider(ownerId).future);
    if (!mounted || _activeId != ownerId) return;
    // Logs are newest first. The latest run is always the comparison target.
    if (logs.length < 2) {
      _notify(l10n.no_other_snapshots);
      return;
    }
    final current = ref.read(homeCompareModeProvider).targetRunId;
    final format = DateFormat('yyyy-MM-dd HH:mm');
    final picked = await AppSheet.show<String>(
      context,
      title: l10n.pick_snapshot_title,
      child: AppSurface(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: logs.length - 1,
          itemBuilder: (sheet, index) {
            final log = logs[index + 1];
            return AppRow(
              title: log.runId,
              subtitle: format.format(log.timestamp.toLocal()),
              leading: const AppIcon(Icons.history_rounded),
              selected: log.runId == current,
              onTap: () => Navigator.pop(sheet, log.runId),
            );
          },
        ),
      ),
    );
    if (picked == null || !mounted || _activeId != ownerId) return;
    if (ref.read(viewingRunProvider(ownerId)).asData?.value != null) return;
    ref.read(homeCompareModeProvider.notifier).state = HomeCompareMode.snapshot(
      picked,
    );
  }

  void _notify(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseSyncMode(String ownerId) async {
    if (_choosingSync || _activeId != ownerId) return;
    if (ref.read(analysisIsRunningProvider)) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AnalysisPage()));
      return;
    }
    final settings = ref.read(settingsProvider).valueOrNull;
    if (settings == null) return;
    final l10n = AppLocalizations.of(context)!;
    _choosingSync = true;
    try {
      final viewing = await ref.read(viewingRunProvider(ownerId).future);
      if (!mounted || _activeId != ownerId) return;
      if (viewing != null) {
        _notify(l10n.viewing_history_sync_blocked);
        return;
      }
      final selected = await AppChoices.confirm<SyncFetchMode>(
        context,
        title: l10n.sync_mode_title,
        current: settings.effectiveSyncFetchMode,
        accept: l10n.run,
        choices: [
          for (final mode in SyncFetchMode.values)
            _syncChoice(l10n, mode, settings.supportsSyncMode(mode)),
        ],
      );
      if (selected == null || !mounted || _activeId != ownerId) return;
      final latest = ref.read(settingsProvider).valueOrNull;
      if (latest == null ||
          !latest.supportsSyncMode(selected) ||
          ref.read(analysisIsRunningProvider)) {
        return;
      }
      await ref.read(settingsProvider.notifier).updateSyncFetchMode(selected);
      if (!mounted || _activeId != ownerId) return;
      // The active account or viewed snapshot can change during confirmation.
      final currentView = await ref.read(viewingRunProvider(ownerId).future);
      if (!mounted || _activeId != ownerId) return;
      if (currentView != null) {
        _notify(l10n.viewing_history_sync_blocked);
        return;
      }
      if (ref.read(analysisIsRunningProvider)) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AnalysisPage(syncFetchMode: selected),
        ),
      );
    } finally {
      _choosingSync = false;
    }
  }

  AppChoice<SyncFetchMode> _syncChoice(
    AppLocalizations l10n,
    SyncFetchMode mode,
    bool enabled,
  ) {
    final (title, description) = switch (mode) {
      SyncFetchMode.fast => (
        l10n.sync_mode_fast,
        l10n.sync_mode_fast_description,
      ),
      SyncFetchMode.expert => (
        l10n.sync_mode_expert,
        l10n.sync_mode_expert_description,
      ),
      SyncFetchMode.fastest => (
        l10n.sync_mode_fastest,
        l10n.sync_mode_fastest_description,
      ),
    };
    return AppChoice(
      value: mode,
      label: title,
      subtitle: enabled ? description : l10n.sync_mode_requires_curl_cffi,
      enabled: enabled,
    );
  }

  void _openUserList(
    String ownerId,
    String key,
    String title, {
    HistoryCompareResult? comparison,
  }) {
    if (_activeId != ownerId) return;
    final users = comparison == null
        ? null
        : (comparison.categories[key] ?? const <FollowUser>[])
              .map((row) => row.toTwitterUser())
              .toList();
    final subtitle = comparison == null
        ? null
        : AppLocalizations.of(
            context,
          )!.compare_mode_banner(comparison.fromRunId, comparison.toRunId);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserListPage(
          ownerId: ownerId,
          categoryKey: key,
          title: title,
          overrideUsers: users,
          subtitle: subtitle,
        ),
      ),
    );
  }

  void _openProfile(Account account) {
    if (_activeId != account.id) return;
    final user = TwitterUser(
      avatarUrl: account.avatarUrl ?? '',
      avatarLocalPath: account.avatarLocalPath ?? '',
      bannerLocalPath: account.bannerLocalPath ?? '',
      name: account.name ?? 'Unknown',
      screenName: account.screenName ?? account.id,
      restId: account.id,
      joinedTime: account.joinTime ?? '',
      bio: account.bio,
      location: account.location,
      bannerUrl: account.bannerUrl,
      link: account.link,
      followersCount: account.followersCount,
      followingCount: account.followingCount,
      statusesCount: account.statusesCount,
      mediaCount: account.mediaCount,
      favouritesCount: account.favouritesCount,
      listedCount: account.listedCount,
      isProtected: account.isProtected,
      isVerified: account.isVerified,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserDetailPage(user: user, ownerId: account.id),
      ),
    );
  }
}
