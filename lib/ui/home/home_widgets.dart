part of 'home_page.dart';

extension _HomePageWidgets on _HomePageState {
  Widget _noAccount(AppLocalizations l10n) => AppEmptyState(
    icon: Icons.group_outlined,
    title: l10n.login_first,
    message: l10n.login_first_description,
    action: AppButton(
      icon: Icons.login,
      label: l10n.log_in,
      filled: true,
      onPressed: widget.onNavigateToAccounts,
    ),
  ).centered(padding: AppPage.listPadding(context));

  Widget _accountView(
    Account account,
    HomeCompareMode mode,
    AppLocalizations l10n,
  ) {
    final cacheAsync = ref.watch(cacheProvider);
    final cached = cacheAsync.valueOrNull;
    final cache = cached?.accountId == account.id ? cached : null;
    final mediaDir = ref.watch(appSupportDirProvider).valueOrNull;
    final viewing = ref.watch(viewingRunProvider(account.id)).valueOrNull;
    final comparison = mode.isCompareMode
        ? ref.watch(homeCompareResultProvider)
        : null;
    final result = comparison?.asData?.value;
    final error = cacheAsync.error ?? comparison?.error;

    return ListView(
      key: ValueKey((
        account.id,
        viewing,
        mode.isCompareMode,
        mode.targetRunId,
      )),
      padding: AppPage.listPadding(context, standardBottom: 88),
      children: [
        if (viewing != null)
          _notice(
            Icons.visibility_outlined,
            l10n.viewing_history_banner(viewing),
            [
              AppButton(
                label: l10n.switch_back_latest,
                onPressed: () => _switchBack(account.id),
              ),
            ],
          ),
        if (mode.isCompareMode)
          _notice(
            Icons.compare_arrows_rounded,
            result != null
                ? l10n.compare_mode_banner(result.fromRunId, result.toRunId)
                : viewing == null
                ? l10n.compare_mode_last
                : l10n.compare_with_latest,
            [
              if (viewing == null)
                AppButton(
                  label: l10n.compare_mode_pick,
                  onPressed: () => _pickSnapshot(account.id),
                ),
              AppButton(
                label: l10n.switch_back_full,
                onPressed: () =>
                    ref.read(homeCompareModeProvider.notifier).state =
                        const HomeCompareMode.full(),
              ),
            ],
          ),
        _profile(account, cache, mediaDir, l10n),
        const SizedBox(height: AppMetrics.sectionGap),
        if (error != null)
          AppEmptyState(
            icon: Icons.warning_amber_rounded,
            title: l10n.failed_to_load_user_list,
          )
        else if (cacheAsync.isLoading || (comparison?.isLoading ?? false))
          Center(
            child: Column(
              children: [
                const CircularProgressIndicator.adaptive(),
                if (mode.isCompareMode) ...[
                  const SizedBox(height: AppMetrics.rowGap),
                  Text(l10n.compare_with_latest, style: AppType.value),
                ],
              ],
            ),
          )
        else if (cache == null)
          AppEmptyState(
            icon: Icons.folder_off_outlined,
            title: l10n.no_data,
            message: l10n.no_data_description,
          )
        else ...[
          _reports(cache, result, l10n),
          const SizedBox(height: AppMetrics.sectionGap),
          AppGroup(
            children: [
              AppRow(
                title: _lastUpdated(l10n, cache.lastUpdateTime),
                subtitle: cache.lastRunId,
                leading: const AppIcon(Icons.history_rounded),
                disclosure: true,
                onTap: () => _openHistory(account.id),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _notice(IconData icon, String text, List<Widget> actions) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppMetrics.rowGap),
      child: AppSurface(
        padding: const EdgeInsets.fromLTRB(
          AppMetrics.inset,
          AppMetrics.rowGap,
          AppMetrics.inset,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIcon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: AppMetrics.rowGap),
                Expanded(child: Text(text, style: AppType.body)),
              ],
            ),
            Wrap(alignment: WrapAlignment.end, children: actions),
          ],
        ),
      ),
    );
  }

  Widget _profile(
    Account account,
    CacheData? cache,
    String? mediaDir,
    AppLocalizations l10n,
  ) {
    Widget statistic(String key, String label, int? count) => Expanded(
      child: AppButton(
        label: '${count ?? "--"}\n$label',
        onPressed: () => _openUserList(account.id, key, label),
      ),
    );

    return AppGroup(
      children: [
        accountIdentity(
          account,
          mediaDir,
          heroTag: 'avatar_${account.id}',
          onTap: () => _openProfile(account),
          trailing: AppAction(
            icon: Icons.swap_horiz,
            label: l10n.switch_account,
            onPressed: () => _switchAccount(account.id),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppMetrics.smallGap),
          child: Row(
            children: [
              statistic('following', l10n.following, cache?.followingCount),
              statistic('followers', l10n.followers, cache?.followersCount),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reports(
    CacheData cache,
    HistoryCompareResult? comparison,
    AppLocalizations l10n,
  ) {
    final colors = Theme.of(context).colorScheme;
    return AppGroup(
      dividerInset: AppMetrics.groupLabelInset,
      children: [
        for (final (key, icon, title, fullCount) in _categories(l10n, cache))
          AppRow(
            leading: AppIcon(icon, color: colors.primary),
            title: title,
            trailing: Text(
              (comparison == null
                      ? fullCount
                      : comparison.categories[key]?.length ?? 0)
                  .toString(),
              style: AppType.preferenceValue.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: GroupStyle.secondary(context),
              ),
            ),
            disclosure: true,
            onTap: () => _openUserList(
              cache.accountId,
              key,
              title,
              comparison: comparison,
            ),
          ),
      ],
    );
  }
}

String _lastUpdated(AppLocalizations l10n, String value) {
  final time = DateTime.tryParse(value)?.toLocal();
  return l10n.last_updated_at(
    time == null
        ? (value.isEmpty ? 'N/A' : 'Invalid Date')
        : DateFormat.yMd().add_Hms().format(time),
  );
}

class _AccountPicker extends ConsumerWidget {
  const _AccountPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    final active = ref.watch(activeAccountProvider);
    final mediaDir = ref.watch(appSupportDirProvider).valueOrNull;
    return ListView(
      shrinkWrap: true,
      children: [
        AppGroup(
          children: [
            for (final account in accounts)
              accountIdentity(
                account,
                mediaDir,
                trailing: active?.id == account.id
                    ? AppIcon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(account.id),
              ),
          ],
        ),
      ],
    );
  }
}

// The key drives both cached navigation and the corresponding comparison list.
typedef _Category = (String key, IconData icon, String title, int fullCount);

List<_Category> _categories(AppLocalizations l10n, CacheData cache) => [
  (
    'profile_update',
    Icons.badge_outlined,
    l10n.profile_updates,
    cache.profileUpdatedCount,
  ),
  (
    'new_followers_following',
    Icons.person_add_alt_1_outlined,
    l10n.new_followers_following,
    cache.newFollowersCount,
  ),
  (
    'be_followed_back',
    Icons.group_add_outlined,
    l10n.be_followed_back,
    cache.refollowedCount,
  ),
  (
    'followed_back',
    Icons.person_add_outlined,
    l10n.followed_back,
    cache.followedBackCount,
  ),
  (
    'normal_unfollowed',
    Icons.person_remove_outlined,
    l10n.normal_unfollowed,
    cache.unfollowedCount,
  ),
  (
    'self_unfollowed',
    Icons.person_off_outlined,
    l10n.self_unfollowed,
    cache.selfUnfollowedCount,
  ),
  (
    'mutual_unfollowed',
    Icons.group_off_rounded,
    l10n.mutual_unfollowed,
    cache.mutualUnfollowedCount,
  ),
  (
    'oneway_unfollowed',
    Icons.group_off_outlined,
    l10n.oneway_unfollowed,
    cache.singleUnfollowedCount,
  ),
  (
    'locked',
    Icons.lock_person_outlined,
    l10n.protected_locked,
    cache.lockedCount,
  ),
  (
    'unlocked',
    Icons.lock_open_outlined,
    l10n.protected_unlocked,
    cache.unlockedCount,
  ),
  (
    'temporarily_restricted',
    Icons.warning_amber_rounded,
    l10n.temporarily_restricted,
    cache.temporarilyRestrictedCount,
  ),
  ('suspended', Icons.lock_outline, l10n.suspended, cache.frozenCount),
  (
    'deactivated',
    Icons.no_accounts_outlined,
    l10n.deactivated,
    cache.deactivatedCount,
  ),
  ('recovered', Icons.refresh_rounded, l10n.recovered, cache.recoveredCount),
  (
    'other_reasons',
    Icons.help_outline,
    l10n.other_reasons,
    cache.otherReasonsCount,
  ),
];
