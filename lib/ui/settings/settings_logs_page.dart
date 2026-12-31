part of 'settings_page.dart';

ui.AbstractSettingsSection _buildLogsSection(
  BuildContext context,
  AppLocalizations l10n,
  VoidCallback onLogTap,
) {
  return _section(context, l10n.log, [
    _settingsLink(context, Icons.view_list_outlined, l10n.view_log, onLogTap),
  ]);
}
