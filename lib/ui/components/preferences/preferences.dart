import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';
import 'package:settings_ui/settings_ui.dart' as ui;

import '../app_navigation.dart';

part 'preference_icon.dart';
part 'preference_fields.dart';
part 'material_choice.dart';

/// This is the only boundary with settings_ui. Screens supply data and actions.
typedef Section = ui.AbstractSettingsSection;

const _theme = ui.SettingsThemeData(
  titleTextStyle: AppType.section,
  tileTextStyle: AppType.rowTitle,
  tileDescriptionTextStyle: AppType.footnote,
);

Widget list(List<Section> sections, {required double bottom}) {
  final padding = EdgeInsets.only(bottom: bottom);
  if (!AppUi.isIOS) return ListView(padding: padding, children: sections);
  return ui.SettingsList(
    lightTheme: _theme,
    darkTheme: _theme,
    sections: sections,
    contentPadding: padding,
  );
}

Section section(BuildContext context, String title, List<Widget> rows) {
  if (AppUi.isIOS) {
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
      children: [sectionHeader(context, title), ...rows],
    ),
  );
}

Widget link(
  BuildContext context,
  IconData icon,
  String title,
  VoidCallback open, {
  String? subtitle,
  bool showChevron = false,
}) {
  if (AppUi.isIOS) {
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
    trailing: showChevron ? const Icon(Icons.chevron_right) : null,
    onTap: open,
  );
}

Widget toggle(
  BuildContext context,
  IconData icon,
  String title,
  bool value,
  ValueChanged<bool> onChanged,
) {
  if (AppUi.isIOS) {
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

Widget choice<T extends Object>(
  BuildContext context, {
  required String title,
  required IconData icon,
  required T currentValue,
  required Map<T, String> options,
  required ValueChanged<T?> onChanged,
  ({String label, VoidCallback open})? help,
  Color? Function(T)? swatch,
  String? description,
  bool multiline = false,
}) {
  if (!AppUi.isIOS) {
    return _MaterialChoice<T>(
      title: title,
      icon: icon,
      currentValue: currentValue,
      options: options,
      onChanged: onChanged,
      help: help,
    );
  }
  final stacked = multiline || AppMetrics.stackValue(context);
  // The package has a separate hard-coded style for inline values. Both
  // placements must use the same role, including scaled and localized text.
  final value = Text(
    options[currentValue] ?? '',
    style: AppType.value.copyWith(
      color: ios.CupertinoColors.secondaryLabel.resolveFrom(context),
    ),
  );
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
              _iosChoicePage(page, title, options, currentValue, help, swatch),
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
  ({String label, VoidCallback open})? help,
  Color? Function(T)? swatch,
) {
  final tiles = [
    for (final MapEntry(key: key, value: label) in options.entries)
      ui.SettingsTile(
        leading: swatch != null
            ? Icon(
                ios.CupertinoIcons.circle_fill,
                size: 22,
                color: swatch(key) ?? ios.CupertinoColors.systemGrey,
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
  return AppNavigation.groupedPage(
    title,
    list([
      ui.SettingsSection(tiles: tiles),
    ], bottom: MediaQuery.paddingOf(context).bottom + AppMetrics.inset),
    trailing: help == null
        ? null
        : ios.CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: help.open,
            child: Icon(
              ios.CupertinoIcons.question_circle,
              semanticLabel: help.label,
            ),
          ),
  );
}

Widget unavailable(IconData icon, String title, String explanation) {
  if (AppUi.isIOS) {
    return ui.SettingsTile(
      leading: _iosIcon(icon),
      title: Text(title),
      description: Text(explanation),
      enabled: false,
    );
  }
  return ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(explanation),
    enabled: false,
  );
}

Widget sectionHeader(BuildContext context, String title) {
  if (AppUi.isIOS) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppMetrics.sectionInset,
        AppMetrics.sectionGap,
        AppMetrics.sectionInset,
        AppMetrics.smallGap,
      ),
      child: Text(
        title,
        style: AppType.section.copyWith(
          color: ios.CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
  return Padding(
    padding: const EdgeInsets.fromLTRB(
      AppMetrics.inset,
      AppMetrics.sectionGap,
      AppMetrics.inset,
      AppMetrics.smallGap,
    ),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}
