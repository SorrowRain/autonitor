part of 'settings_page.dart';

ui.AbstractSettingsSection _buildStorageSection(
  BuildContext context,
  WidgetRef ref,
  AppSettings settings,
  AppLocalizations l10n,
) {
  return _section(context, l10n.storage_settings, [
    _settingsSwitch(
      context,
      Icons.person_outline_outlined,
      l10n.save_avatar_history,
      settings.saveAvatarHistory,
      (v) => ref.read(settingsProvider.notifier).updateSaveAvatarHistory(v),
    ),
    if (settings.saveAvatarHistory)
      _choice<AvatarQuality>(
        context,
        title: l10n.avatar_quality,
        icon: Icons.high_quality,
        currentValue: settings.avatarQuality,
        options: {
          AvatarQuality.high: l10n.quality_high,
          AvatarQuality.low: l10n.quality_low,
        },
        onChanged: (v) {
          if (v != null) {
            ref.read(settingsProvider.notifier).updateAvatarQuality(v);
          }
        },
      ),
    _settingsSwitch(
      context,
      Icons.image_outlined,
      l10n.save_banner_history,
      settings.saveBannerHistory,
      (v) => ref.read(settingsProvider.notifier).updateSaveBannerHistory(v),
    ),
    _choice<MediaSaveScope>(
      context,
      title: l10n.media_save_scope,
      multiline: true,
      icon: Icons.group_outlined,
      currentValue: settings.mediaSaveScope,
      description: settings.mediaSaveScope == MediaSaveScope.trustedCircle
          ? l10n.trusted_circle_handles_hint
          : null,
      options: {
        MediaSaveScope.all: l10n.media_save_all,
        MediaSaveScope.followingOnly: l10n.media_save_following_only,
        MediaSaveScope.mutualOnly: l10n.media_save_mutual_only,
        MediaSaveScope.trustedCircle: l10n.media_save_trusted_circle,
      },
      onChanged: (value) {
        if (value != null) {
          ref.read(settingsProvider.notifier).updateMediaSaveScope(value);
        }
      },
    ),
    if (settings.mediaSaveScope == MediaSaveScope.trustedCircle)
      ..._trustedAccounts(context, ref, settings.trustedCircleHandles, l10n),
  ]);
}

List<Widget> _trustedAccounts(
  BuildContext context,
  WidgetRef ref,
  List<String> handles,
  AppLocalizations l10n,
) {
  void remove(String handle) {
    ref
        .read(settingsProvider.notifier)
        .updateTrustedCircleHandles(List.of(handles)..remove(handle));
  }

  Future<void> add() async {
    var name = '';
    final added = await showAdaptiveDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog.adaptive(
        title: Text(l10n.trusted_circle_handles),
        content: _iosSettings
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.trusted_circle_limit_hint),
                  const SizedBox(height: 10),
                  ios.CupertinoTextField(
                    autofocus: true,
                    autocorrect: false,
                    placeholder: '@username',
                    onChanged: (value) => name = value,
                    onSubmitted: (value) => Navigator.pop(dialog, value),
                  ),
                ],
              )
            : TextField(
                autofocus: true,
                onChanged: (value) => name = value,
                decoration: InputDecoration(
                  prefixText: '@',
                  hintText: 'username',
                  helperText: l10n.trusted_circle_limit_hint,
                ),
              ),
        actions: [
          if (_iosSettings) ...[
            ios.CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n.cancel),
            ),
            ios.CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(dialog, name),
              child: Text(l10n.save),
            ),
          ] else ...[
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, name),
              child: Text(l10n.save),
            ),
          ],
        ],
      ),
    );
    if (context.mounted && added != null && added.trim().isNotEmpty) {
      ref.read(settingsProvider.notifier).updateTrustedCircleHandles([
        ...handles,
        added,
      ]);
    }
  }

  if (_iosSettings) {
    return [
      for (final handle in handles)
        ui.SettingsTile(
          title: Text('@$handle'),
          trailing: ios.CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => remove(handle),
            child: Icon(
              ios.CupertinoIcons.minus_circle_fill,
              color: ios.CupertinoColors.systemRed,
              semanticLabel: '${l10n.delete} @$handle',
            ),
          ),
        ),
      if (handles.length < 10)
        ui.SettingsTile(
          title: Text(
            l10n.trusted_circle_add_handle,
            style: TextStyle(
              color: ios.CupertinoTheme.of(context).primaryColor,
            ),
          ),
          leading: const Icon(
            ios.CupertinoIcons.add_circled_solid,
            color: ios.CupertinoColors.systemGreen,
          ),
          onPressed: (_) => add(),
        ),
    ];
  }
  final theme = Theme.of(context);
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.trusted_circle_handles_hint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final handle in handles)
                InputChip(
                  label: Text('@$handle'),
                  onDeleted: () => remove(handle),
                ),
              if (handles.length < 10)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: Text(l10n.trusted_circle_add_handle),
                  onPressed: add,
                ),
            ],
          ),
        ],
      ),
    ),
  ];
}
