import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/services/settings_service.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/theme/app_ui.dart';
import 'package:autonitor/ui/settings/settings_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoColors,
        CupertinoIcons,
        CupertinoNavigationBar,
        CupertinoNavigationBarBackButton,
        CupertinoPageRoute,
        CupertinoTextField,
        CupertinoTextFormFieldRow;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
const _referenceRowHeight = 53.3;

Future<AppLocalizations> _openSettings(
  WidgetTester tester, {
  double width = 390,
  Locale locale = const Locale('en'),
  double scale = 1,
  Brightness brightness = Brightness.light,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        locale: locale,
        theme: AppTheme.buildTheme(
          ColorScheme.fromSeed(seedColor: Colors.blue, brightness: brightness),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsPage(),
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
  testWidgets('iOS settings and choices match the native grouped layout', (
    tester,
  ) async {
    // Match the reference phone in logical points. Short labels fit on one
    // line even with the widget test font.
    const width = 402.0;
    final l10n = await _openSettings(
      tester,
      width: width,
      locale: const Locale('zh'),
    );

    Rect expectSingleLineRow(String label) {
      final bounds = tester.getRect(find.widgetWithText(SettingsTile, label));
      expect(bounds.height, closeTo(_referenceRowHeight, 2), reason: label);
      expect(bounds.left, closeTo(16, 1), reason: label);
      expect(width - bounds.right, closeTo(16, 1), reason: label);
      return bounds;
    }

    final icon = tester.getRect(find.byIcon(CupertinoIcons.globe));
    expect(icon.left, closeTo(34, 1));
    expect(icon.width, closeTo(28, 1));
    final title = tester.getRect(find.text(l10n.language));
    final value = tester.getRect(
      find.descendant(
        of: find.widgetWithText(SettingsTile, l10n.language),
        matching: find.text(l10n.follow_system),
      ),
    );
    expect(title.left, closeTo(76, 1));
    expect(value.left, greaterThan(title.right));
    expect(value.right, closeTo(346, 1));
    final divider = tester.element(find.byType(Divider).first);
    expect(DividerTheme.of(divider).endIndent, closeTo(20, 1));
    expect(value.center.dy, closeTo(title.center.dy, 2));
    expect(tester.getTopLeft(find.text(l10n.general)).dx, closeTo(36, 1));
    expectSingleLineRow(l10n.view_log);
    expectSingleLineRow(l10n.save_avatar_history);
    expectSingleLineRow(l10n.api_request_mode);
    expectSingleLineRow(l10n.media_save_scope);
    final mode = expectSingleLineRow(l10n.theme_mode);

    // Tap below the text to exercise the padded part of the row.
    await tester.tapAt(mode.bottomCenter - const Offset(0, 4));
    await tester.pumpAndSettle();
    expectSingleLineRow(l10n.follow_system);
    expectSingleLineRow(l10n.theme_mode_dark);
  }, variant: _ios);

  for (final width in [390.0, 320.0]) {
    testWidgets('iOS renders the settings type hierarchy at width $width', (
      tester,
    ) async {
      final l10n = await _openSettings(tester, width: width);

      TextStyle expectType(String label, TextStyle role, {String? row}) {
        final text = find.text(label, findRichText: true);
        final target = row == null
            ? text
            : find.descendant(
                of: find.widgetWithText(SettingsTile, row),
                matching: text,
              );
        final style = tester.renderObject<RenderParagraph>(target).text.style!;
        final reason = row == null ? label : '$row / $label';
        expect(style.fontSize, role.fontSize, reason: reason);
        if (role.fontWeight case final weight?) {
          expect(style.fontWeight ?? FontWeight.normal, weight, reason: reason);
        }
        return style;
      }

      final navigation = expectType(l10n.settings, AppType.navigationTitle);
      final section = expectType(l10n.general, AppType.section);
      final footnote = expectType(
        l10n.schedule_unavailable_ios,
        AppType.footnote,
      );
      expect(section.fontSize, closeTo(17, 0.5));
      expect(section.fontWeight, FontWeight.w600);
      expect(section.fontSize, greaterThan(footnote.fontSize!));
      for (final row in [l10n.language, l10n.theme_mode]) {
        final title = expectType(row, AppType.body);
        final value = expectType(
          l10n.follow_system,
          AppType.preferenceValue,
          row: row,
        );
        expect(
          navigation.fontSize,
          greaterThanOrEqualTo(title.fontSize!),
          reason: row,
        );
        expect(title.fontSize, section.fontSize, reason: row);
        expect(
          title.fontWeight ?? FontWeight.normal,
          FontWeight.normal,
          reason: row,
        );
        expect(value.fontSize, title.fontSize, reason: row);
        expect(
          value.fontWeight ?? FontWeight.normal,
          FontWeight.normal,
          reason: row,
        );
        expect(value.color, isNot(title.color), reason: row);
        expect(
          value.color,
          CupertinoColors.secondaryLabel.resolveFrom(
            tester.element(find.text(row)),
          ),
          reason: row,
        );
      }

      await _tap(tester, find.text(l10n.theme_mode));
      expectType(l10n.theme_mode, AppType.navigationTitle);
      for (final option in [
        l10n.follow_system,
        l10n.theme_mode_light,
        l10n.theme_mode_dark,
      ]) {
        expectType(option, AppType.body);
      }
    }, variant: _ios);
  }

  testWidgets('iOS large Chinese text stacks secondary values in dark mode', (
    tester,
  ) async {
    final l10n = await _openSettings(
      tester,
      locale: const Locale('zh'),
      scale: 1.5,
      brightness: Brightness.dark,
    );
    final row = find.widgetWithText(SettingsTile, l10n.language);
    final title = find.text(l10n.language);
    final value = find.descendant(
      of: row,
      matching: find.text(l10n.follow_system),
    );
    expect(
      tester.getTopLeft(value).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
    );
    final bounds = tester.getRect(row);
    expect(bounds.height, greaterThan(_referenceRowHeight));
    expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(bounds.top));
    expect(tester.getBottomLeft(value).dy, lessThanOrEqualTo(bounds.bottom));
    final primary = tester.renderObject<RenderParagraph>(title);
    final secondary = tester.renderObject<RenderParagraph>(value);
    expect(primary.text.style!.fontSize, AppType.body.fontSize);
    expect(secondary.text.style!.fontSize, AppType.preferenceValue.fontSize);
    expect(secondary.text.style!.color, isNot(primary.text.style!.color));
    expect(primary.textScaler.scale(10), 15);
    expect(secondary.textScaler.scale(10), 15);
    await _tap(tester, title);
    expect(
      find.widgetWithIcon(SettingsTile, CupertinoIcons.checkmark),
      findsOneWidget,
    );
  }, variant: _ios);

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
    final option = find.text(l10n.media_save_trusted_circle);
    expect(
      tester.renderObject<RenderParagraph>(option).didExceedMaxLines,
      isFalse,
    );
    expect(
      tester.getSize(option).height,
      greaterThan(tester.getSize(find.text(l10n.media_save_all)).height),
    );
    await _tap(tester, option);
    final longValue = find.text(l10n.media_save_trusted_circle);
    expect(
      tester.getTopLeft(longValue).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(scope).dy),
    );
    expect(
      tester.renderObject<RenderParagraph>(longValue).didExceedMaxLines,
      isFalse,
    );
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
