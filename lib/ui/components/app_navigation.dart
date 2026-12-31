import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import 'app_buttons.dart';
import 'tab_bar_insets.dart';

/// Shared title sizing and back behavior for pushed pages and sheet headers.
abstract final class AppNavigation {
  static PreferredSizeWidget bar(
    String title, {
    List<Widget> actions = const [],
  }) => AppUi.isIOS
      ? cupertinoBar(title, trailing: _actions(actions))
      : AppBar(title: Text(title), actions: actions);

  static Widget? _actions(List<Widget> actions) => actions.isEmpty
      ? null
      : Row(mainAxisSize: MainAxisSize.min, children: actions);

  static ios.CupertinoNavigationBar cupertinoBar(
    String title, {
    bool grouped = false,
    Widget? leading,
    Widget? trailing,
  }) => ios.CupertinoNavigationBar(
    backgroundColor: grouped
        ? ios.CupertinoColors.systemGroupedBackground
        : ios.CupertinoColors.systemBackground,
    automaticallyImplyLeading: leading == null,
    leading: leading,
    middle: Text(
      title,
      style: AppType.navigationTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: trailing,
    transitionBetweenRoutes: false,
  );

  static Widget groupedPage(
    String title,
    Widget body, {
    Widget? leading,
    Widget? trailing,
  }) {
    if (!AppUi.isIOS) return Scaffold(appBar: bar(title), body: body);
    return ios.CupertinoPageScaffold(
      backgroundColor: ios.CupertinoColors.systemGroupedBackground,
      navigationBar: cupertinoBar(
        title,
        grouped: true,
        leading: leading,
        trailing: trailing,
      ),
      child: SafeArea(bottom: false, child: body),
    );
  }
}

/// Root tab layout. The same primary action is a navigation item on iOS
/// and a floating button on Material. No per-tab platform branches.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.primaryAction,
    this.materialAppBar = true,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final AppAction? primaryAction;
  final bool materialAppBar;

  static bool get usesFloatingAction => !AppUi.isIOS;

  static EdgeInsets listPadding(
    BuildContext context, {
    double standardBottom = AppMetrics.actionClearance + AppMetrics.inset,
    double top = 14,
  }) => EdgeInsets.fromLTRB(
    AppMetrics.inset,
    top,
    AppMetrics.inset,
    TabBarInsets.listBottom(
      context,
      standard: standardBottom,
      clearance: AppMetrics.actionClearance + AppMetrics.inset,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final action = primaryAction;
    if (!usesFloatingAction) {
      final tools = AppNavigation._actions(actions);
      return AppNavigation.groupedPage(
        title,
        Material(type: MaterialType.transparency, child: body),
        leading: tools,
        trailing: action,
      );
    }
    return Scaffold(
      appBar: materialAppBar
          ? AppNavigation.bar(title, actions: actions)
          : null,
      body: materialAppBar ? body : SafeArea(child: body),
      floatingActionButton: action == null
          ? null
          : FloatingActionButton(
              heroTag: null,
              tooltip: action.label,
              onPressed: action.onPressed,
              shape: const CircleBorder(),
              child: Icon(action.icon),
            ),
    );
  }
}
