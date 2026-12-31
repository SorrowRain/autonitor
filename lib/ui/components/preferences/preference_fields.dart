part of 'preferences.dart';

Widget textField(
  BuildContext context, {
  required String title,
  required String hint,
  required TextEditingController controller,
  required ValueChanged<String> onChanged,
  TextInputType keyboardType = TextInputType.text,
  FormFieldValidator<String>? validator,
  bool next = false,
  bool secret = false,
}) {
  if (AppUi.isIOS) {
    return ui.SettingsTile(
      compact: true,
      title: Text(title),
      titleDescription: ios.CupertinoTextFormFieldRow(
        padding: EdgeInsets.zero,
        controller: controller,
        placeholder: hint,
        keyboardType: keyboardType,
        textInputAction: next ? TextInputAction.next : TextInputAction.done,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: !secret,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: validator,
        onChanged: onChanged,
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: AppMetrics.smallGap),
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.done,
        obscureText: secret,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: validator,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: title,
          hintText: hint,
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppMetrics.fieldRadius),
          ),
        ),
      ),
    ],
  );
}

List<Widget> fieldGroup(BuildContext context, List<Widget> rows) {
  if (AppUi.isIOS) return rows;
  final colors = Theme.of(context).colorScheme;
  return [
    const SizedBox(height: AppMetrics.smallGap),
    Card(
      elevation: 0,
      color: colors.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppMetrics.inset,
          0,
          AppMetrics.inset,
          AppMetrics.inset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows) ...[
              const SizedBox(height: AppMetrics.rowGap),
              row,
            ],
          ],
        ),
      ),
    ),
  ];
}

List<Widget> editableList<T>(
  BuildContext context, {
  required List<T> items,
  required String Function(T) label,
  required String hint,
  required String deleteLabel,
  required String addLabel,
  required VoidCallback? add,
  required ValueChanged<T> remove,
}) {
  if (AppUi.isIOS) {
    return [
      for (final item in items)
        ui.SettingsTile(
          titlePadding: EdgeInsets.zero,
          title: _rowContent(Text(label(item))),
          trailingPadding: EdgeInsets.zero,
          trailing: ios.CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => remove(item),
            child: Icon(
              ios.CupertinoIcons.minus_circle_fill,
              color: ios.CupertinoColors.systemRed,
              semanticLabel: '$deleteLabel ${label(item)}',
            ),
          ),
        ),
      if (add != null)
        ui.SettingsTile(
          titlePadding: EdgeInsets.zero,
          title: _rowContent(
            Text(
              addLabel,
              style: TextStyle(
                color: ios.CupertinoTheme.of(context).primaryColor,
              ),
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
            hint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppMetrics.smallGap),
          Wrap(
            spacing: AppMetrics.smallGap,
            runSpacing: 6,
            children: [
              for (final item in items)
                InputChip(
                  label: Text(label(item)),
                  onDeleted: () => remove(item),
                ),
              if (add != null)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: Text(addLabel),
                  onPressed: add,
                ),
            ],
          ),
        ],
      ),
    ),
  ];
}
