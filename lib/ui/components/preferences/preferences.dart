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

Widget list(List<Section> sections, {required double bottom}) {
  final padding = EdgeInsets.only(bottom: bottom);
  if (!AppUi.isIOS) return ListView(padding: padding, children: sections);
  return Builder(
    builder: (context) {
      final type = ios.CupertinoTheme.of(context).textTheme;
      final theme = ui.SettingsThemeData(
        titleTextStyle: type.navTitleTextStyle.merge(AppType.section),
        tileTextStyle: type.textStyle.merge(AppType.body),
        tileDescriptionTextStyle: AppType.footnote,
        leadingIconsColor: ios.CupertinoColors.tertiaryLabel.resolveFrom(
          context,
        ),
        dividerColor: ios.CupertinoColors.separator
            .resolveFrom(context)
            .withValues(alpha: 0.15),
      );
      return DividerTheme(
        data: DividerTheme.of(
          context,
        ).copyWith(endIndent: AppMetrics.sectionInset),
        child: ui.SettingsList(
          lightTheme: theme,
          darkTheme: theme,
          sections: sections,
          contentPadding: padding,
        ),
      );
    },
  );
}

Section section(BuildContext context, String title, List<Widget> rows) {
  if (AppUi.isIOS) {
    return ui.SettingsSection(
      margin: AppMetrics.preferenceMargin,
      titlePadding: AppMetrics.preferenceSectionPadding,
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

// The grouped row is taller than the minimum touch target. Keep its
// padding inside the hit area and let long labels and Dynamic Type grow.
Widget _rowContent(Widget child) => Container(
  constraints: const BoxConstraints(minHeight: AppMetrics.preferenceRowHeight),
  alignment: AlignmentDirectional.centerStart,
  padding: const EdgeInsets.symmetric(vertical: AppMetrics.rowGap),
  child: child,
);

Widget _choiceContent(BuildContext context, String title, String value) {
  final labels = [
    Text(title),
    Text(
      value,
      style: AppType.preferenceValue.copyWith(
        color: ios.CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
    ),
  ];
  // Use the rendered widths of both translations. A short selection can
  // share the row even when another option in the same menu is much longer.
  return AppMetrics.stackValue(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppMetrics.preferenceLineGap,
          children: labels,
        )
      : OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.start,
          overflowSpacing: AppMetrics.preferenceLineGap,
          spacing: AppMetrics.smallGap,
          children: labels,
        );
}

// The package's navigation tile adds another inset after its chevron.
// Keep both kinds of disclosure rows on the same trailing alignment.
ui.SettingsTile _disclosure(
  BuildContext context,
  IconData icon,
  Widget content, {
  required ValueChanged<BuildContext> onPressed,
  String? description,
}) => ui.SettingsTile(
  leading: _iosIcon(icon),
  leadingPadding: AppMetrics.preferenceIconPadding,
  titlePadding: EdgeInsets.zero,
  title: _rowContent(content),
  trailingPadding: AppMetrics.preferenceChevronPadding,
  trailing: Icon(
    Directionality.of(context) == TextDirection.rtl
        ? ios.CupertinoIcons.chevron_back
        : ios.CupertinoIcons.chevron_forward,
    size: AppMetrics.preferenceGlyph,
  ),
  descriptionPadding: AppMetrics.preferenceFooterPadding,
  description: description == null ? null : Text(description),
  onPressed: onPressed,
);

Widget link(
  BuildContext context,
  IconData icon,
  String title,
  VoidCallback open, {
  String? subtitle,
  bool showChevron = false,
}) {
  if (AppUi.isIOS) {
    return _disclosure(context, icon, Text(title), onPressed: (_) => open());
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
      leadingPadding: AppMetrics.preferenceIconPadding,
      titlePadding: EdgeInsets.zero,
      title: _rowContent(Text(title)),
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
  return _disclosure(
    context,
    icon,
    _choiceContent(context, title, options[currentValue] ?? ''),
    description: description,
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
                size: AppMetrics.iconSize,
                color: swatch(key) ?? ios.CupertinoColors.systemGrey,
              )
            : null,
        titlePadding: EdgeInsets.zero,
        title: _rowContent(
          Semantics(selected: key == currentValue, child: Text(label)),
        ),
        trailingPadding: const EdgeInsetsDirectional.only(
          start: AppMetrics.smallGap,
        ),
        trailing: key == currentValue
            ? Icon(
                ios.CupertinoIcons.checkmark,
                size: AppMetrics.preferenceGlyph,
                color: ios.CupertinoTheme.of(context).primaryColor,
              )
            : null,
        onPressed: (_) => Navigator.pop(context, key),
      ),
  ];
  return AppNavigation.groupedPage(
    title,
    list([
      ui.SettingsSection(margin: AppMetrics.preferenceMargin, tiles: tiles),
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
      leadingPadding: AppMetrics.preferenceIconPadding,
      titlePadding: EdgeInsets.zero,
      title: _rowContent(Text(title)),
      descriptionPadding: AppMetrics.preferenceFooterPadding,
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
