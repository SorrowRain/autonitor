import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import 'app_buttons.dart';
import 'app_group.dart';

class AppChoice<T extends Object> {
  const AppChoice({
    required this.value,
    required this.label,
    this.icon,
    this.subtitle,
    this.selected = false,
    this.enabled = true,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final bool destructive;

  Widget _row({required bool checked, required VoidCallback select}) {
    final row = AppRow(
      title: label,
      subtitle: subtitle,
      leading: icon == null ? null : AppIcon(icon!),
      selected: checked,
      destructive: destructive,
      onTap: enabled ? select : null,
    );
    return enabled
        ? row
        : Semantics(enabled: false, child: Opacity(opacity: 0.55, child: row));
  }
}

abstract final class AppChoices {
  /// Short menus act immediately. Use AppSheet with ListView.builder
  /// for unbounded collections such as the history of sync runs.
  static Future<T?> show<T extends Object>(
    BuildContext context, {
    required String title,
    required List<AppChoice<T>> choices,
  }) {
    if (AppUi.isIOS &&
        choices.every((item) => item.enabled && item.subtitle == null)) {
      return ios.showCupertinoModalPopup<T>(
        context: context,
        builder: (sheet) => ios.CupertinoActionSheet(
          title: Text(title),
          actions: [
            for (final choice in choices)
              ios.CupertinoActionSheetAction(
                isDefaultAction: choice.selected,
                isDestructiveAction: choice.destructive,
                onPressed: () => Navigator.pop(sheet, choice.value),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (choice.selected || choice.icon != null) ...[
                      AppIcon(
                        choice.selected ? Icons.check_rounded : choice.icon!,
                      ),
                      const SizedBox(width: AppMetrics.smallGap),
                    ],
                    Flexible(child: Text(choice.label)),
                  ],
                ),
              ),
          ],
          cancelButton: ios.CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheet),
            child: Text(AppLocalizations.of(sheet)!.cancel),
          ),
        ),
      );
    }
    return AppSheet.show<T>(
      context,
      title: title,
      child: Builder(
        builder: (sheet) => SingleChildScrollView(
          child: AppGroup(
            children: [
              for (final choice in choices)
                choice._row(
                  checked: choice.selected,
                  select: () => Navigator.pop(sheet, choice.value),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Keep the draft inside this route. Swiping down or tapping Cancel must
  /// never change the caller's saved choice or start the task.
  static Future<T?> confirm<T extends Object>(
    BuildContext context, {
    required String title,
    required List<AppChoice<T>> choices,
    required T current,
    required String accept,
  }) {
    var selected = current;
    return AppSheet.show<T>(
      context,
      title: title,
      child: StatefulBuilder(
        builder: (sheet, setDraft) {
          final canAccept = choices.any(
            (item) => item.enabled && item.value == selected,
          );
          return ListView(
            shrinkWrap: true,
            children: [
              AppGroup(
                children: [
                  for (final choice in choices)
                    choice._row(
                      checked: selected == choice.value,
                      select: () => setDraft(() => selected = choice.value),
                    ),
                ],
              ),
              const SizedBox(height: AppMetrics.inset),
              AppButton(
                filled: true,
                label: accept,
                onPressed: canAccept
                    ? () => Navigator.pop(sheet, selected)
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }
}

abstract final class AppSheet {
  /// The body owns scrolling so lazy lists don't need a second viewport.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget child,
  }) => showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: !AppUi.isIOS,
    backgroundColor: AppUi.isIOS
        ? ios.CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null,
    builder: (sheet) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppMetrics.inset,
              AppMetrics.smallGap,
              AppMetrics.inset,
              AppMetrics.inset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: AppType.navigationTitle),
                    ),
                    AppButton(
                      label: AppLocalizations.of(sheet)!.cancel,
                      onPressed: () => Navigator.pop(sheet),
                    ),
                  ],
                ),
                const SizedBox(height: AppMetrics.smallGap),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
