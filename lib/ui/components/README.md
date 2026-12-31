# UI 组件约定

页面负责数据、文案、校验与操作。平台外观和交互由共用组件处理。新增设置时，iOS、Android 和桌面端共用一份选项与回调。

## 修改入口

| 要调整的内容 | 修改位置 |
| --- | --- |
| 标题、正文、当前值、说明的字号与字重 | [AppType](../../theme/app_ui.dart) |
| 分组间距、图标、圆角、窄屏与大字时的排版 | [AppMetrics](../../theme/app_ui.dart) |
| 全局导航标题、普通列表行、卡片、菜单和底部面板 | [AppTheme.buildTheme](../../theme/app_theme.dart) |
| 主标签页、工具栏、主操作在两端的位置、二级页 | [AppPage 和 AppNavigation](app_navigation.dart) |
| 分组外观、列表行、账号信息、空状态 | [GroupStyle、AppGroup、AppRow、AppIdentity、AppEmptyState](app_group.dart) |
| 图标映射、工具栏操作、普通按钮、进行中任务入口 | [AppIcon、AppAction、AppButton、AppProgressAction](app_buttons.dart) |
| 即时选择、确认后生效的选择、可滚动面板 | [AppChoices 和 AppSheet](app_choices.dart) |
| 搜索框、多选、分段选择 | [AppSearchBar 和 AppSegmentedRow](app_search.dart) |
| 多行编辑、复制、异步保存失败重试 | [AppTextEditor](app_text_editor.dart) |
| 搜索、资料变更、历史和关注列表中的用户行 | [UserListTile](user_list_tile.dart) |
| 分组、跳转、开关、单选、表单、可编辑列表 | [preferences](preferences/preferences.dart) |
| 设置图标的 iOS 符号与颜色 | [preference_icon](preferences/preference_icon.dart) |
| 普通确认、危险操作、单行输入 | [AppDialog](app_dialog.dart) |
| 异步任务的进度弹窗 | [withTaskProgress](task_progress_dialog.dart) |
| 浮动底栏占用的空间 | [TabBarInsets.listBottom](tab_bar_insets.dart) |

## 修改主标签页

首页、搜索、账号从 [app_controls.dart](app_controls.dart) 导入通用组件。每个操作只声明一次。给 `AppPage.primaryAction` 传入 `AppAction`，iOS 在导航栏中展示，Material 使用悬浮按钮。列表使用 `AppPage.listPadding` 避让底栏和操作按钮。短菜单用 `AppChoices.show`，有草稿的确认操作用 `AppChoices.confirm`，长列表给 `AppSheet.show` 传入 `ListView.builder`。

| 业务变更 | 维护入口 |
| --- | --- |
| 调整报告分类、顺序、标题、图标、计数和跳转键 | [首页的 _categories](../home/home_widgets.dart) 同时驱动全量和对比视图，列表页直接使用传入的标题 |
| 变更同步模式的可用条件 | [AppSettings.supportsSyncMode](../../models/app_settings.dart)，选项、确认和保存值回退共用 |
| 变更筛选条件、计数或重置行为 | [SearchParam](../../providers/search_provider.dart)，[筛选页](../search_filters_page.dart) 确认后才返回草稿 |
| 变更账号的显示、登录入口和选中状态 | [accountIdentity](../accounts/account_identity.dart)、[AccountLogin](../accounts/account_login.dart)、[auth_provider](../../providers/auth_provider.dart) |
| 调整历史关系与用户资料的合并规则 | [FollowUserMapping](../../utils/follow_user_mapper.dart)，首页、历史和搜索共用 |
| 同步、切换历史或回滚后刷新列表 | 数据写入成功后由 Provider 调用 [invalidateRelationshipViews](../../providers/report_providers.dart)，保留在后台的搜索页也从第一页重载 |

共用控件接收数据与回调。网络、数据库、账号选择和持久化留在业务层。平台差异优先放在通用控件里，账号列表和登录浏览器这类特有布局及能力检查分别放在 `account_list.dart` 和 `account_login.dart`。

## 文字层级

- 导航标题用 `navigationTitle`，普通列表的标题用 `rowTitle`。iOS 设置项和选项用常规字重的 `body`。设置当前值用 `preferenceValue`，与标题同字号、同字重，用系统次要文字色区分。普通列表的副标题仍用 `value`。
- 分组标题用 `section`，说明用 `footnote`。图表刻度用 `chartLabel`，避免改设置值时连带改变图表。
- 优先继承平台主题。需要指定样式时选用文字角色，按需调整颜色和等宽字体。页面内不写字号数字，不关掉系统文字缩放。
- iOS 分组行的最低高度由 `AppMetrics.groupRowHeight` 控制，长文本和大字可以撑高整行。跳转和单选共用 `_disclosure`。新增行使用 `_rowContent` 并将 `titlePadding` 设为零，避免叠加组件库的默认留白。
- 单选行按标题与当前值的实际宽度排版。放不下、窄屏或使用大字时，当前值移到标题下方。页面无需按语言指定行数。

## 添加一个设置

在页面库导入 `package:autonitor/ui/components/preferences/preferences.dart` 并命名为 `prefs`。把新行放到已有的 `prefs.section` 中，传入当前值和保存回调。

```dart
prefs.choice<ThemeMode>(
  context,
  title: l10n.theme_mode,
  icon: Icons.brightness_6_outlined,
  currentValue: settings.themeMode,
  options: {
    ThemeMode.system: l10n.follow_system,
    ThemeMode.light: l10n.theme_mode_light,
    ThemeMode.dark: l10n.theme_mode_dark,
  },
  onChanged: (mode) {
    if (mode != null) ref.read(settingsProvider.notifier).updateThemeMode(mode);
  },
)
```

iOS 进入带勾选的选项页，返回时保留原值。Android 使用整行可点击的 Material 下拉框。第三方 `settings_ui` 的默认值、颜色和排版差异只在组件库处理。

## 交互和验证

- 普通二级页用 `AppNavigation.bar`。有多选、搜索等特殊操作的工具栏从主题继承标题样式。WebView 的后退和关闭仍由登录流程处理。
- 删除和回滚传入 `destructive: true`，仅在返回值为 `true` 时执行操作。进度弹窗用 `withTaskProgress`，任务结束时只移除自己的路由。
- 新增可复用样式时先检查现有角色和组件。仅在交互确实不同且无法由现有组件表达时扩展接口。组件库不读取业务 Provider。
- 运行 `flutter analyze` 和 `flutter test`。日常修改可先跑 `flutter test test/ui_conventions_test.dart test/home_page_test.dart test/search_page_test.dart test/accounts_page_test.dart test/settings_page_test.dart test/ios_tab_bar_test.dart`。这些 Flutter 测试在开发机上切换目标平台，检查依赖边界、布局、文字缩放和交互，不需要 Xcode。
- 变更原生桥接时再检查 iOS 构建。底栏收起、WebView 返回手势、键盘避让与系统字体的实际观感需要 iPhone 确认。
