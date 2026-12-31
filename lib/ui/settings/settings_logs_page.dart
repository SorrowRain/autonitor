part of 'settings_page.dart';

prefs.Section _buildLogsSection(
  BuildContext context,
  AppLocalizations l10n,
  VoidCallback onLogTap,
) {
  return prefs.section(context, l10n.log, [
    prefs.link(context, Icons.view_list_outlined, l10n.view_log, onLogTap),
  ]);
}
