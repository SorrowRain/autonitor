import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

/// Shared title sizing and back behavior for pushed pages and sheet headers.
abstract final class AppNavigation {
  static PreferredSizeWidget bar(String title) =>
      AppUi.isIOS ? cupertinoBar(title) : AppBar(title: Text(title));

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

  static Widget groupedPage(String title, Widget body, {Widget? trailing}) {
    if (!AppUi.isIOS) return Scaffold(appBar: bar(title), body: body);
    return ios.CupertinoPageScaffold(
      backgroundColor: ios.CupertinoColors.systemGroupedBackground,
      navigationBar: cupertinoBar(title, grouped: true, trailing: trailing),
      child: SafeArea(bottom: false, child: body),
    );
  }
}
