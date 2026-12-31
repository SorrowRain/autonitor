part of 'preferences.dart';

class _MaterialChoice<T> extends StatelessWidget {
  final String title;
  final IconData icon;
  final T currentValue;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  final ({String label, VoidCallback open})? help;

  const _MaterialChoice({
    required this.title,
    required this.icon,
    required this.currentValue,
    required this.options,
    required this.onChanged,
    this.help,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    // Let the button own the whole row, including taps on the title. There
    // is no dependency on Flutter's private gesture detectors or widget tree.
    final row = ListTile(
      leading: Icon(icon, color: colors.onSurfaceVariant),
      title: Row(
        children: [
          Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
          if (help case final action?)
            IconButton(
              onPressed: action.open,
              icon: const Icon(Icons.help_outline, size: AppMetrics.iconSize),
              color: colors.primary,
              tooltip: action.label,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      subtitle: Text(
        options[currentValue] ?? '',
        style: valueStyle,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
    return DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        isExpanded: true,
        itemHeight: null,
        value: currentValue,
        items: [
          for (final entry in options.entries)
            DropdownMenuItem<T>(
              value: entry.key,
              child: Text(
                entry.value,
                style: theme.textTheme.bodyMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
        selectedItemBuilder: (_) => [
          for (final key in options.keys)
            key == currentValue ? row : const SizedBox.shrink(),
        ],
        icon: const SizedBox.shrink(),
        dropdownColor: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppMetrics.fieldRadius),
        style: valueStyle,
      ),
    );
  }
}
