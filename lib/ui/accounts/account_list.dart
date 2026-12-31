import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/models/account.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'account_identity.dart';

/// Account presentation only. Both arrangements use the same identity and
/// expose the same two actions, without changing the active account.
class AccountList extends StatelessWidget {
  const AccountList({
    super.key,
    required this.accounts,
    required this.mediaDir,
    required this.useSideNav,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Account> accounts;
  final String? mediaDir;
  final bool useSideNav;
  final ValueChanged<Account>? onEdit;
  final ValueChanged<Account>? onDelete;

  @override
  Widget build(BuildContext context) {
    if (AppUi.isIOS) {
      return ListView.separated(
        padding: AppPage.listPadding(context),
        itemCount: accounts.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppMetrics.sectionGap),
        itemBuilder: _item,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = useSideNav || TabBarInsets.useRail(context);
        // Keep the Material grid's original height at normal text size. Allow
        // three lines of identity text (including line spacing) to grow.
        final size = AppType.body.fontSize!;
        final growth = MediaQuery.textScalerOf(context).scale(size) - size;
        return GridView.builder(
          padding: AppPage.listPadding(
            context,
            standardBottom: AppMetrics.stackedActionClearance,
            top: AppMetrics.inset,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: wide
                ? (constraints.maxWidth ~/ 320).clamp(2, 4)
                : 1,
            mainAxisExtent: 160 + (growth > 0 ? 3 * 1.5 * growth : 0),
            mainAxisSpacing: AppMetrics.rowGap,
            crossAxisSpacing: AppMetrics.rowGap,
          ),
          itemCount: accounts.length,
          itemBuilder: _item,
        );
      },
    );
  }

  Widget _item(BuildContext context, int index) {
    final account = accounts[index];
    final l10n = AppLocalizations.of(context)!;
    final edit = onEdit == null ? null : () => onEdit!(account);
    final delete = onDelete == null ? null : () => onDelete!(account);
    final identity = accountIdentity(account, mediaDir);
    if (AppUi.isIOS) {
      return AppGroup(
        dividerInset: AppMetrics.groupLabelInset,
        children: [
          identity,
          AppRow(
            leading: const AppIcon(Icons.edit_outlined),
            title: l10n.cookie,
            onTap: edit,
            disclosure: true,
          ),
          AppRow(
            leading: const AppIcon(Icons.delete_outline),
            title: l10n.delete,
            onTap: delete,
            destructive: true,
          ),
        ],
      );
    }

    final colors = Theme.of(context).colorScheme;
    return AppSurface(
      child: Column(
        children: [
          Expanded(child: identity),
          Padding(
            padding: const EdgeInsets.only(
              right: AppMetrics.inset,
              bottom: AppMetrics.rowGap,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton.filledTonal(
                  onPressed: edit,
                  tooltip: l10n.cookie,
                  iconSize: AppMetrics.iconSize,
                  icon: const Icon(Icons.edit_outlined),
                ),
                const SizedBox(width: AppMetrics.smallGap),
                IconButton.filledTonal(
                  onPressed: delete,
                  tooltip: l10n.delete,
                  iconSize: AppMetrics.iconSize,
                  style: IconButton.styleFrom(
                    foregroundColor: colors.error,
                    backgroundColor: colors.errorContainer.withValues(
                      alpha: 0.3,
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
