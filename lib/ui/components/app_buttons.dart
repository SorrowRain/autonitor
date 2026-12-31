import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

/// Existing screens use Material identifiers. Keep their Cupertino equivalents
/// in one place, including symbols used in both menus and their toolbars.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  static IconData _cupertino(IconData icon) => switch (icon) {
    Icons.add_rounded => ios.CupertinoIcons.plus,
    Icons.compare_arrows_rounded => ios.CupertinoIcons.arrow_left_right,
    Icons.history_rounded => ios.CupertinoIcons.clock,
    Icons.sync_rounded => ios.CupertinoIcons.arrow_2_circlepath,
    Icons.swap_horiz => ios.CupertinoIcons.arrow_swap,
    Icons.visibility_outlined => ios.CupertinoIcons.eye,
    Icons.badge_outlined => ios.CupertinoIcons.person_crop_rectangle,
    Icons.person_add_alt_1_outlined ||
    Icons.person_add_outlined => ios.CupertinoIcons.person_badge_plus,
    Icons.group_add_outlined =>
      ios.CupertinoIcons.person_crop_circle_badge_plus,
    Icons.person_remove_outlined => ios.CupertinoIcons.person_badge_minus,
    Icons.person_off_outlined || Icons.no_accounts_outlined =>
      ios.CupertinoIcons.person_crop_circle_badge_xmark,
    Icons.group_off_rounded || Icons.group_off_outlined =>
      ios.CupertinoIcons.person_crop_circle_badge_minus,
    Icons.lock_person_outlined => ios.CupertinoIcons.shield_lefthalf_fill,
    Icons.lock_open_outlined => ios.CupertinoIcons.lock_open,
    Icons.lock_outline || Icons.lock_outline_rounded => ios.CupertinoIcons.lock,
    Icons.warning_amber_rounded => ios.CupertinoIcons.exclamationmark_triangle,
    Icons.refresh_rounded => ios.CupertinoIcons.arrow_clockwise,
    Icons.restart_alt_rounded => ios.CupertinoIcons.arrow_counterclockwise,
    Icons.help_outline => ios.CupertinoIcons.question_circle,
    Icons.folder_off_outlined => ios.CupertinoIcons.folder,
    Icons.group_outlined ||
    Icons.people_outline_rounded => ios.CupertinoIcons.person_2,
    Icons.login => ios.CupertinoIcons.arrow_right_square,
    Icons.check_rounded || Icons.done_rounded => ios.CupertinoIcons.checkmark,
    Icons.check_circle => ios.CupertinoIcons.checkmark_circle,
    Icons.edit_note => ios.CupertinoIcons.square_pencil,
    Icons.edit_outlined => ios.CupertinoIcons.pencil,
    Icons.delete_outline => ios.CupertinoIcons.trash,
    Icons.copy => ios.CupertinoIcons.doc_on_doc,
    Icons.web => ios.CupertinoIcons.globe,
    Icons.close_rounded => ios.CupertinoIcons.xmark,
    Icons.more_horiz || Icons.more_vert => ios.CupertinoIcons.ellipsis,
    Icons.search_rounded ||
    Icons.manage_search_rounded => ios.CupertinoIcons.search,
    Icons.tune_rounded => ios.CupertinoIcons.slider_horizontal_3,
    Icons.person_outline_rounded ||
    Icons.person_rounded => ios.CupertinoIcons.person,
    Icons.account_circle_outlined => ios.CupertinoIcons.person_crop_circle,
    Icons.north_west_rounded => ios.CupertinoIcons.arrow_up_left,
    Icons.verified_user_outlined => ios.CupertinoIcons.shield,
    Icons.verified_outlined => ios.CupertinoIcons.checkmark_seal,
    Icons.fingerprint_rounded => ios.CupertinoIcons.viewfinder,
    Icons.chevron_right => ios.CupertinoIcons.chevron_forward,
    _ => icon,
  };

  @override
  Widget build(BuildContext context) =>
      Icon(AppUi.isIOS ? _cupertino(icon) : icon, size: size, color: color);
}

class AppAction extends StatelessWidget {
  const AppAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!AppUi.isIOS) {
      return IconButton(
        icon: Icon(icon),
        tooltip: label,
        color: destructive
            ? colors.error
            : selected
            ? colors.primary
            : null,
        onPressed: onPressed,
      );
    }
    return Semantics(
      label: label,
      selected: selected ? true : null,
      child: ios.CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(ios.kMinInteractiveDimensionCupertino),
        onPressed: onPressed,
        child: AppIcon(
          icon,
          size: AppMetrics.toolbarIcon,
          color: onPressed == null
              ? null
              : destructive
              ? ios.CupertinoColors.systemRed.resolveFrom(context)
              : selected
              ? ios.CupertinoTheme.of(context).primaryColor
              : ios.CupertinoColors.label.resolveFrom(context),
        ),
      ),
    );
  }
}

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final child = icon == null
        ? Text(label, textAlign: TextAlign.center)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon!, size: AppMetrics.iconSize),
              const SizedBox(width: AppMetrics.smallGap),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
    if (AppUi.isIOS) {
      if (filled && !destructive) {
        return ios.CupertinoButton.filled(onPressed: onPressed, child: child);
      }
      final red = destructive
          ? ios.CupertinoColors.systemRed.resolveFrom(context)
          : null;
      return ios.CupertinoButton(
        onPressed: onPressed,
        color: filled ? red : null,
        foregroundColor: filled ? null : red,
        padding: const EdgeInsets.symmetric(horizontal: AppMetrics.smallGap),
        child: child,
      );
    }
    final colors = Theme.of(context).colorScheme;
    if (filled) {
      return FilledButton(
        style: destructive
            ? FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              )
            : null,
        onPressed: onPressed,
        child: child,
      );
    }
    return TextButton(
      style: destructive
          ? TextButton.styleFrom(foregroundColor: colors.error)
          : null,
      onPressed: onPressed,
      child: child,
    );
  }
}

/// Reopen a running task. Visibility and navigation belong to the caller.
class AppProgressAction extends StatelessWidget {
  const AppProgressAction({
    super.key,
    required this.paused,
    required this.label,
    required this.onPressed,
  });

  final bool paused;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (AppUi.isIOS) {
      return Semantics(
        label: label,
        child: ios.CupertinoButton.filled(
          onPressed: onPressed,
          minimumSize: const Size.square(ios.kMinInteractiveDimensionCupertino),
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(AppMetrics.groupRadius),
          child: paused
              ? const Icon(
                  ios.CupertinoIcons.pause_fill,
                  size: AppMetrics.iconSize,
                )
              : const ios.CupertinoActivityIndicator(
                  color: ios.CupertinoColors.white,
                ),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    return FloatingActionButton(
      heroTag: null,
      shape: const CircleBorder(),
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
      tooltip: label,
      onPressed: onPressed,
      child: paused
          ? const Icon(Icons.pause_rounded)
          : SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.onSecondaryContainer,
              ),
            ),
    );
  }
}
