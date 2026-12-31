part of 'settings_page.dart';

// Keep the same sections, callbacks and stored values on both platforms.
// The existing Material rows are also used on desktop and wide Android screens.
bool get _iosSettings => defaultTargetPlatform == TargetPlatform.iOS;

ui.AbstractSettingsSection _section(
  BuildContext context,
  String title,
  List<Widget> rows,
) {
  if (_iosSettings) {
    return ui.SettingsSection(
      title: Text(title),
      tiles: [
        for (final row in rows)
          if (row is ui.AbstractSettingsTile)
            row
          else
            ui.CustomSettingsTile(child: row),
      ],
    );
  }
  return ui.CustomSettingsSection(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_buildSectionHeader(context, title), ...rows],
    ),
  );
}

Widget _iosSettingsPage(String title, Widget body, {Widget? trailing}) {
  return ios.CupertinoPageScaffold(
    backgroundColor: ios.CupertinoColors.systemGroupedBackground,
    navigationBar: ios.CupertinoNavigationBar(
      backgroundColor: ios.CupertinoColors.systemGroupedBackground,
      middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      transitionBetweenRoutes: false,
    ),
    child: SafeArea(bottom: false, child: body),
  );
}

// Material identifiers are already part of the shared setting definitions.
Widget _iosIcon(IconData icon) {
  final (symbol, color) = switch (icon) {
    Icons.language => (
      ios.CupertinoIcons.globe,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.format_color_fill_outlined => (
      ios.CupertinoIcons.paintbrush_fill,
      ios.CupertinoColors.systemOrange,
    ),
    Icons.brightness_6_outlined => (
      ios.CupertinoIcons.circle_lefthalf_fill,
      ios.CupertinoColors.systemIndigo,
    ),
    Icons.schedule_rounded => (
      ios.CupertinoIcons.clock_fill,
      ios.CupertinoColors.systemGrey,
    ),
    Icons.api_outlined => (
      ios.CupertinoIcons.cube_box_fill,
      ios.CupertinoColors.systemPurple,
    ),
    Icons.build_circle_outlined => (
      ios.CupertinoIcons.hammer_fill,
      ios.CupertinoColors.systemGrey,
    ),
    Icons.code_outlined => (
      ios.CupertinoIcons.arrow_left_right,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.person_outline_outlined => (
      ios.CupertinoIcons.person_crop_circle_fill,
      ios.CupertinoColors.systemBlue,
    ),
    Icons.high_quality => (
      ios.CupertinoIcons.slider_horizontal_3,
      ios.CupertinoColors.systemIndigo,
    ),
    Icons.image_outlined => (
      ios.CupertinoIcons.photo_fill,
      ios.CupertinoColors.systemGreen,
    ),
    Icons.group_outlined => (
      ios.CupertinoIcons.person_2_fill,
      ios.CupertinoColors.systemPurple,
    ),
    Icons.view_list_outlined => (
      ios.CupertinoIcons.doc_text_fill,
      ios.CupertinoColors.systemOrange,
    ),
    Icons.settings_backup_restore_outlined => (
      ios.CupertinoIcons.arrow_2_circlepath,
      ios.CupertinoColors.systemGreen,
    ),
    Icons.info_outline => (
      ios.CupertinoIcons.info_circle_fill,
      ios.CupertinoColors.systemBlue,
    ),
    _ => (icon, ios.CupertinoColors.systemGrey),
  };
  return Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Icon(symbol, size: 20, color: ios.CupertinoColors.white),
  );
}

Widget _settingsLink(
  BuildContext context,
  IconData icon,
  String title,
  VoidCallback open, {
  String? subtitle,
}) {
  if (_iosSettings) {
    return ui.SettingsTile.navigation(
      leading: _iosIcon(icon),
      title: Text(title),
      onPressed: (_) => open(),
    );
  }
  return ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    onTap: open,
  );
}

Widget _settingsSwitch(
  BuildContext context,
  IconData icon,
  String title,
  bool value,
  ValueChanged<bool> onChanged,
) {
  if (_iosSettings) {
    return ui.SettingsTile.switchTile(
      leading: _iosIcon(icon),
      title: Text(title),
      initialValue: value,
      onToggle: onChanged,
    );
  }
  return SwitchListTile(
    secondary: Icon(
      icon,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    title: Text(title),
    value: value,
    onChanged: onChanged,
  );
}

Widget _choice<T extends Object>(
  BuildContext context, {
  required String title,
  required IconData icon,
  required T currentValue,
  required Map<T, String> options,
  required ValueChanged<T?> onChanged,
  String? helpText,
  String? description,
  bool multiline = false,
}) {
  if (!_iosSettings) {
    return _SettingsDropdownTile<T>(
      title: title,
      icon: icon,
      currentValue: currentValue,
      options: options,
      onChanged: onChanged,
      helpText: helpText,
    );
  }
  // A side-by-side value leaves little room for the label at large text sizes.
  final stacked =
      multiline ||
      MediaQuery.sizeOf(context).width < 370 ||
      MediaQuery.textScalerOf(context).scale(17) > 19;
  final value = Text(options[currentValue] ?? '');
  return ui.SettingsTile.navigation(
    leading: _iosIcon(icon),
    title: Text(title),
    value: stacked ? null : value,
    titleDescription: stacked ? value : null,
    description: description == null ? null : Text(description),
    onPressed: (context) async {
      final choice = await Navigator.of(context).push<T>(
        ios.CupertinoPageRoute<T>(
          title: title,
          builder: (page) =>
              _iosChoicePage(page, title, options, currentValue, helpText),
        ),
      );
      if (context.mounted && choice != null && choice != currentValue) {
        onChanged(choice);
      }
    },
  );
}

Widget _iosChoicePage<T extends Object>(
  BuildContext context,
  String title,
  Map<T, String> options,
  T currentValue,
  String? helpText,
) {
  final tiles = [
    for (final MapEntry(key: key, value: label) in options.entries)
      ui.SettingsTile(
        leading: key is ThemeColor
            ? Icon(
                ios.CupertinoIcons.circle_fill,
                size: 22,
                color:
                    AppTheme.getSeedColor(key) ??
                    ios.CupertinoColors.systemGrey,
              )
            : null,
        title: Semantics(selected: key == currentValue, child: Text(label)),
        trailing: key == currentValue
            ? Icon(
                ios.CupertinoIcons.checkmark,
                size: 19,
                color: ios.CupertinoTheme.of(context).primaryColor,
              )
            : null,
        onPressed: (_) => Navigator.pop(context, key),
      ),
  ];
  return _iosSettingsPage(
    title,
    ui.SettingsList(
      contentPadding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 16,
      ),
      sections: [ui.SettingsSection(tiles: tiles)],
    ),
    trailing: helpText == null
        ? null
        : ios.CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _openRequestHelp,
            child: Icon(
              ios.CupertinoIcons.question_circle,
              semanticLabel: helpText,
            ),
          ),
  );
}

PreferredSizeWidget _settingsBar(String title) {
  if (!_iosSettings) return AppBar(title: Text(title));
  return ios.CupertinoNavigationBar(
    backgroundColor: ios.CupertinoColors.systemBackground,
    middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    transitionBetweenRoutes: false,
  );
}
