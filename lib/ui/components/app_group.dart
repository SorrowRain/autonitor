import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import 'app_buttons.dart';

/// The settings package and the rest of the app share these resolved styles.
/// Use the Cupertino typeface and tracking without overriding Dynamic Type.
abstract final class GroupStyle {
  static TextStyle body(BuildContext context) =>
      ios.CupertinoTheme.of(context).textTheme.textStyle.merge(AppType.body);

  static TextStyle heading(BuildContext context) => ios.CupertinoTheme.of(
    context,
  ).textTheme.navTitleTextStyle.merge(AppType.section);

  static Color secondary(BuildContext context) => AppUi.isIOS
      ? ios.CupertinoColors.secondaryLabel.resolveFrom(context)
      : Theme.of(context).colorScheme.onSurfaceVariant;

  static Color separator(BuildContext context) => ios.CupertinoColors.separator
      .resolveFrom(context)
      .withValues(alpha: 0.15);

  static Icon chevron(BuildContext context) => Icon(
    Directionality.of(context) == TextDirection.rtl
        ? ios.CupertinoIcons.chevron_back
        : ios.CupertinoIcons.chevron_forward,
    size: AppMetrics.preferenceGlyph,
    color: disclosure(context),
  );

  static Color disclosure(BuildContext context) =>
      ios.CupertinoColors.tertiaryLabel.resolveFrom(context);
}

class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = AppUi.isIOS
        ? GroupStyle.heading(
            context,
          ).copyWith(color: GroupStyle.secondary(context))
        : theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          );
    return Padding(
      padding: AppUi.isIOS
          ? AppMetrics.preferenceSectionPadding
          : const EdgeInsets.only(bottom: AppMetrics.smallGap),
      child: Row(
        children: [
          Expanded(child: Text(title, style: style)),
          ?trailing,
        ],
      ),
    );
  }
}

class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    final surface = onTap == null
        ? content
        : InkWell(onTap: onTap, child: content);
    if (!AppUi.isIOS) {
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: surface,
      );
    }
    return Material(
      color: ios.CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
        context,
      ),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(AppMetrics.groupRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: surface,
    );
  }
}

class AppGroup extends StatelessWidget {
  const AppGroup({
    super.key,
    required this.children,
    this.title,
    this.dividerInset = AppMetrics.sectionInset,
  });

  final List<Widget> children;
  final String? title;
  final double dividerInset;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final divider = Divider(
      height: 0,
      indent: dividerInset,
      endIndent: AppUi.isIOS ? AppMetrics.sectionInset : 0,
      color: AppUi.isIOS ? GroupStyle.separator(context) : null,
    );
    final group = AppSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) divider,
            child,
          ],
        ],
      ),
    );
    if (title == null) return group;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [AppSectionTitle(title!), group],
    );
  }
}

/// Standard list row. Only the text expands vertically, so a long translation
/// doesn't push the trailing control beyond the edge of the card.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.disclosure = false,
    this.selected = false,
    this.destructive = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool disclosure;
  final bool selected;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final end =
        trailing ??
        (selected ? AppIcon(Icons.check_rounded, color: colors.primary) : null);
    if (!AppUi.isIOS) {
      return ListTile(
        leading: leading,
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: disclosure && !selected
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [?end, const Icon(Icons.chevron_right)],
              )
            : end,
        onTap: onTap,
        selected: selected,
        textColor: destructive ? colors.error : null,
        iconColor: destructive ? colors.error : null,
      );
    }
    final color = destructive
        ? ios.CupertinoColors.systemRed.resolveFrom(context)
        : ios.CupertinoColors.label.resolveFrom(context);
    return Semantics(
      selected: selected ? true : null,
      button: onTap == null ? null : true,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppMetrics.groupRowHeight,
          ),
          padding: EdgeInsetsDirectional.only(
            start: leading == null ? AppMetrics.sectionInset : AppMetrics.inset,
            end: AppMetrics.inset,
            top: AppMetrics.smallGap,
            bottom: AppMetrics.smallGap,
          ),
          child: Row(
            children: [
              if (leading != null)
                Padding(
                  padding: AppMetrics.preferenceIconPadding,
                  child: SizedBox.square(
                    dimension: AppMetrics.iconBox,
                    child: Center(child: leading),
                  ),
                ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GroupStyle.body(context).copyWith(color: color),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppType.value.copyWith(
                          color: GroupStyle.secondary(context),
                        ),
                      ),
                  ],
                ),
              ),
              if (end != null) ...[
                const SizedBox(width: AppMetrics.smallGap),
                end,
              ],
              if (disclosure && !selected)
                Padding(
                  padding: AppMetrics.preferenceChevronPadding,
                  child: GroupStyle.chevron(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One identity layout for the profile, account switcher and account manager.
/// It deliberately knows nothing about storage, authentication or navigation.
class AppIdentity extends StatelessWidget {
  const AppIdentity({
    super.key,
    required this.avatar,
    required this.name,
    required this.handle,
    this.detail,
    this.trailing,
    this.onTap,
  });

  final Widget avatar;
  final String name;
  final String handle;
  final String? detail;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = GroupStyle.secondary(context);
    final heading = AppUi.isIOS
        ? GroupStyle.heading(context)
        : Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppMetrics.inset,
          vertical: AppMetrics.rowGap,
        ),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: AppMetrics.rowGap),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: heading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    handle,
                    style: AppType.value.copyWith(color: secondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: AppType.footnote.copyWith(color: secondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  /// An empty page can be shorter than its message with the keyboard open.
  Widget centered({EdgeInsetsGeometry? padding}) => Center(
    child: SingleChildScrollView(padding: padding, child: this),
  );

  @override
  Widget build(BuildContext context) {
    final secondary = GroupStyle.secondary(context);
    return Padding(
      padding: const EdgeInsets.all(AppMetrics.sectionGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: AppMetrics.emptyIcon, color: secondary),
          const SizedBox(height: AppMetrics.inset),
          Text(
            title,
            style: AppType.largeTitle.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
          if (message != null) ...[
            const SizedBox(height: AppMetrics.smallGap),
            Text(
              message!,
              style: AppType.value.copyWith(color: secondary),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppMetrics.sectionGap),
            action!,
          ],
        ],
      ),
    );
  }
}
