part of 'settings_page.dart';

prefs.Section _buildStorageSection(
  BuildContext context,
  WidgetRef ref,
  AppSettings settings,
  AppLocalizations l10n,
) {
  return prefs.section(context, l10n.storage_settings, [
    prefs.toggle(
      context,
      Icons.person_outline_outlined,
      l10n.save_avatar_history,
      settings.saveAvatarHistory,
      (v) => ref.read(settingsProvider.notifier).updateSaveAvatarHistory(v),
    ),
    if (settings.saveAvatarHistory)
      prefs.choice<AvatarQuality>(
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
    prefs.toggle(
      context,
      Icons.image_outlined,
      l10n.save_banner_history,
      settings.saveBannerHistory,
      (v) => ref.read(settingsProvider.notifier).updateSaveBannerHistory(v),
    ),
    prefs.choice<MediaSaveScope>(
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
    final added = await AppDialog.prompt(
      context,
      title: l10n.trusted_circle_handles,
      hint: l10n.trusted_circle_limit_hint,
      placeholder: 'username',
      prefix: '@',
      cancel: l10n.cancel,
      accept: l10n.save,
    );
    if (context.mounted && added != null && added.trim().isNotEmpty) {
      ref.read(settingsProvider.notifier).updateTrustedCircleHandles([
        ...handles,
        added,
      ]);
    }
  }

  return prefs.editableList(
    context,
    items: handles,
    label: (handle) => '@$handle',
    hint: l10n.trusted_circle_handles_hint,
    deleteLabel: l10n.delete,
    addLabel: l10n.trusted_circle_add_handle,
    add: handles.length < 10 ? add : null,
    remove: remove,
  );
}
