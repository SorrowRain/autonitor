import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/services/settings_service.dart';
import 'package:autonitor/ui/settings/settings_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoIcons,
        CupertinoNavigationBar,
        CupertinoNavigationBarBackButton,
        CupertinoPageRoute,
        CupertinoTextField,
        CupertinoTextFormFieldRow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

Future<AppLocalizations> _openSettings(
  WidgetTester tester, {
  double width = 390,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(
      child: MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(SettingsPage)))!;
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('iOS language swipe cancels, selection saves and returns', (
    tester,
  ) async {
    final l10n = await _openSettings(tester);
    expect(find.byType(SettingsList), findsOneWidget);
    expect(find.byType(CupertinoNavigationBar), findsOneWidget);

    final language = find.text(l10n.language);
    await _tap(tester, language);
    final english = find.text('English');
    expect(ModalRoute.of(tester.element(english)), isA<CupertinoPageRoute>());
    await tester.dragFrom(const Offset(1, 300), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

    await _tap(tester, language);
    await _tap(tester, english);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(english, findsOneWidget);
    expect((await SettingsService().loadSettings()).locale, const Locale('en'));
  }, variant: _ios);

  testWidgets('iOS theme mode back cancels, selection saves and returns', (
    tester,
  ) async {
    final l10n = await _openSettings(tester);
    final mode = find.text(l10n.theme_mode);
    await _tap(tester, mode);
    await _tap(tester, find.byType(CupertinoNavigationBarBackButton));
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

    await _tap(tester, mode);
    await _tap(tester, find.text(l10n.theme_mode_dark));
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text(l10n.theme_mode_dark), findsOneWidget);
    expect((await SettingsService().loadSettings()).themeMode, ThemeMode.dark);

    await _tap(tester, mode);
    final checked = find.widgetWithIcon(SettingsTile, CupertinoIcons.checkmark);
    expect(checked, findsOneWidget);
    expect(
      find.descendant(of: checked, matching: find.text(l10n.theme_mode_dark)),
      findsOneWidget,
    );
  }, variant: _ios);

  testWidgets('iOS avatar switch controls quality on a narrow English screen', (
    tester,
  ) async {
    final l10n = await _openSettings(tester, width: 320);
    expect(find.text(l10n.schedule_unavailable_ios), findsOneWidget);
    final avatar = find.widgetWithText(SettingsTile, l10n.save_avatar_history);
    await _scrollTo(tester, avatar);
    final toggle = find.descendant(
      of: avatar,
      matching: find.byType(CupertinoSettingsSwitch),
    );
    final quality = find.text(l10n.avatar_quality);
    expect(quality, findsOneWidget);
    await _tap(tester, toggle);
    expect(quality, findsNothing);
    expect((await SettingsService().loadSettings()).saveAvatarHistory, isFalse);
    await _tap(tester, toggle);
    expect(quality, findsOneWidget);
    expect((await SettingsService().loadSettings()).saveAvatarHistory, isTrue);
  }, variant: _ios);

  testWidgets('remote service validates its URL and keeps the key obscured', (
    tester,
  ) async {
    final l10n = await _openSettings(tester);
    await _tap(tester, find.text(l10n.api_request_mode));
    await _tap(tester, find.text('curl_cffi (remote)'));
    final inputs = find.byType(CupertinoTextFormFieldRow);
    await _scrollTo(tester, inputs.first);
    final fields = find.byType(EditableText);
    expect(tester.widget<EditableText>(fields.last).obscureText, isTrue);
    await tester.enterText(fields.first, 'invalid');
    await tester.pumpAndSettle();
    expect(find.text(l10n.invalid_fastapi_url), findsOneWidget);
    const url = 'https://example.org/fetch';
    await tester.enterText(fields.first, url);
    await tester.pumpAndSettle();
    expect(find.text(l10n.invalid_fastapi_url), findsNothing);
    expect((await SettingsService().loadSettings()).remoteFastApiUrl, url);
  }, variant: _ios);

  testWidgets('iOS trusted circle adds a handle and lets the user remove it', (
    tester,
  ) async {
    final l10n = await _openSettings(tester);
    final scope = find.text(l10n.media_save_scope);
    await _scrollTo(tester, scope);
    await _tap(tester, scope);
    await _tap(tester, find.text(l10n.media_save_trusted_circle));
    final add = find.text(l10n.trusted_circle_add_handle);
    await _scrollTo(tester, add);
    await _tap(tester, add);
    await tester.enterText(find.byType(CupertinoTextField), 'example');
    await _tap(tester, find.text(l10n.save));
    expect(find.text('@example'), findsOneWidget);
    await _tap(tester, find.byIcon(CupertinoIcons.minus_circle_fill));
    expect(find.text('@example'), findsNothing);
    expect(
      (await SettingsService().loadSettings()).trustedCircleHandles,
      isEmpty,
    );
  }, variant: _ios);

  testWidgets('iOS subpage uses a back control and returns to settings', (
    tester,
  ) async {
    final l10n = await _openSettings(tester);
    await _tap(tester, find.text(l10n.graphql_path_config));
    expect(find.byType(CupertinoNavigationBar), findsOneWidget);
    await _tap(tester, find.byType(CupertinoNavigationBarBackButton));
    expect(find.byType(SettingsList), findsOneWidget);
  }, variant: _ios);

  testWidgets('Android keeps Material dropdowns and switches', (tester) async {
    final l10n = await _openSettings(tester);
    expect(find.byType(SettingsList), findsNothing);
    expect(find.byType(DropdownButton<ThemeMode>), findsOneWidget);
    await _tap(tester, find.text(l10n.theme_mode));
    await _tap(tester, find.text(l10n.theme_mode_dark).hitTestable());
    expect((await SettingsService().loadSettings()).themeMode, ThemeMode.dark);

    final avatar = find.widgetWithText(
      SwitchListTile,
      l10n.save_avatar_history,
    );
    await _scrollTo(tester, avatar);
    await _tap(tester, avatar);
    expect((await SettingsService().loadSettings()).saveAvatarHistory, isFalse);
    expect(find.text(l10n.avatar_quality), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
