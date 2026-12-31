import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import 'app_buttons.dart';
import 'app_group.dart';

/// The caller owns the query and focus. Editing, clearing and cancelling all
/// update the same controller, including the built-in Cupertino clear button.
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    required this.cancelLabel,
    required this.filterLabel,
    required this.filterCount,
    required this.onFilter,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final String cancelLabel;
  final String filterLabel;
  final int filterCount;
  final VoidCallback? onFilter;
  final ValueChanged<String> onSubmitted;

  void _cancel() {
    controller.clear();
    focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final native = AppUi.isIOS;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: ListenableBuilder(
            listenable: Listenable.merge([controller, focusNode]),
            builder: (context, _) => Row(
              children: [
                Expanded(
                  child: native
                      ? ios.CupertinoSearchTextField(
                          controller: controller,
                          focusNode: focusNode,
                          placeholder: placeholder,
                          onSubmitted: onSubmitted,
                        )
                      : _materialField(theme),
                ),
                const SizedBox(width: 4),
                Badge(
                  isLabelVisible: filterCount > 0,
                  label: Text('$filterCount'),
                  offset: const Offset(-8, 4),
                  child: AppAction(
                    icon: Icons.tune_rounded,
                    label: filterLabel,
                    selected: filterCount > 0,
                    onPressed: onFilter,
                  ),
                ),
                if (focusNode.hasFocus || controller.text.isNotEmpty)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.3,
                    ),
                    child: native
                        ? ios.CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _cancel,
                            child: Text(
                              cancelLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: _cancel,
                            child: Text(
                              cancelLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
              ],
            ),
          ),
        ),
        if (!native) const Divider(height: 1),
      ],
    );
  }

  Widget _materialField(ThemeData theme) => Container(
    constraints: const BoxConstraints(minHeight: 44),
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(22),
    ),
    child: TextField(
      focusNode: focusNode,
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      style: theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 11),
        hintText: placeholder,
        hintStyle: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 42,
          minHeight: 42,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: controller.clear,
              )
            : null,
      ),
    ),
  );
}

Color appFilterBackground(BuildContext context) => AppUi.isIOS
    ? ios.CupertinoColors.systemGroupedBackground.resolveFrom(context)
    : Theme.of(context).colorScheme.surface;

/// Return rows for an AppGroup. Fields outside [options] may be controlled by
/// another row (for example, a separate switch) and must remain selected.
List<Widget> appMultiSelectRows<T extends Object>({
  required Map<T, String> options,
  required Set<T> selected,
  required ValueChanged<Set<T>> onChanged,
}) {
  void toggle(T value) {
    final next = {...selected};
    if (!next.remove(value)) next.add(value);
    onChanged(next);
  }

  if (AppUi.isIOS) {
    return [
      for (final entry in options.entries)
        AppRow(
          title: entry.value,
          selected: selected.contains(entry.key),
          onTap: () => toggle(entry.key),
        ),
    ];
  }
  return [
    Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppMetrics.inset,
        vertical: AppMetrics.rowGap,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: AppMetrics.smallGap,
          runSpacing: AppMetrics.smallGap,
          children: [
            for (final entry in options.entries)
              FilterChip(
                label: Text(entry.value),
                selected: selected.contains(entry.key),
                onSelected: (_) => toggle(entry.key),
                showCheckmark: false,
                avatar: selected.contains(entry.key)
                    ? const Icon(Icons.check_rounded, size: 18)
                    : null,
              ),
          ],
        ),
      ),
    ),
  ];
}

class AppSegmentedRow<T extends Object> extends StatelessWidget {
  const AppSegmentedRow({
    super.key,
    required this.title,
    required this.icon,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final IconData icon;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selector = AppUi.isIOS
        ? ios.CupertinoSlidingSegmentedControl<T>(
            groupValue: value,
            children: {
              for (final entry in options.entries)
                entry.key: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppMetrics.smallGap,
                  ),
                  child: Text(entry.value),
                ),
            },
            onValueChanged: (next) {
              if (next != null) onChanged(next);
            },
          )
        : SegmentedButton<T>(
            segments: [
              for (final entry in options.entries)
                ButtonSegment(value: entry.key, label: Text(entry.value)),
            ],
            selected: {value},
            onSelectionChanged: (next) => onChanged(next.single),
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12),
              ),
              textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
            ),
          );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppUi.isIOS ? AppMetrics.sectionInset : AppMetrics.inset,
        vertical: AppMetrics.rowGap,
      ),
      child: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        spacing: AppMetrics.rowGap,
        overflowSpacing: AppMetrics.rowGap,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                icon,
                size: AppMetrics.iconSize,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppMetrics.rowGap),
              Flexible(
                child: Text(
                  title,
                  style: AppUi.isIOS
                      ? GroupStyle.body(context)
                      : theme.textTheme.bodyLarge,
                ),
              ),
            ],
          ),
          selector,
        ],
      ),
    );
  }
}
