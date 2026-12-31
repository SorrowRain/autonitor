import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:settings_ui/settings_ui.dart' as ui;

import 'package:autonitor/models/app_settings.dart';
import 'package:autonitor/models/graphql_operation.dart';
import 'package:autonitor/providers/x_client_transaction_provider.dart';
import 'package:autonitor/theme/app_theme.dart';
import 'package:autonitor/ui/components/tab_bar_insets.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/log_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../../services/x_client_transaction_service.dart';
import '../../services/backup_restore_service.dart';
import '../../services/file_export_service.dart';
import '../../services/log_file_service.dart';
import '../../services/log_service.dart';
import '../../main.dart';
import '../../providers/graphql_queryid_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../models/sync_schedule.dart';
import '../../services/scheduled_sync_service.dart';
import 'subpages/scheduled_sync_page.dart';

// 引入拆分后的各个部分
part 'settings_widget.dart';
part 'settings_adaptive.dart';
part 'settings_general_page.dart';
part 'settings_logs_page.dart';
part 'settings_network_page.dart';
part 'settings_storage_page.dart';
part 'subpages/graphql_path_page.dart';
part 'subpages/log_viewer.dart';
part 'subpages/xct_generator_page.dart';
part 'subpages/settings_about_page.dart';
part 'subpages/back_restore_page.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late TextEditingController _remoteFastApiUrlController;
  late TextEditingController _fastApiApiKeyController;

  @override
  void initState() {
    super.initState();
    _remoteFastApiUrlController = TextEditingController();
    _fastApiApiKeyController = TextEditingController();
  }

  @override
  void dispose() {
    _remoteFastApiUrlController.dispose();
    _fastApiApiKeyController.dispose();
    super.dispose();
  }

  // 页面跳转逻辑保持在主 State 中，或者也可以传参给子组件
  void _openGeneratePage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GeneratorPage()),
    );
  }

  void _openGqlPathPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GraphQLPathPage()),
    );
  }

  void _openLogPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LogViewerPage()),
    );
  }

  void _openBackupRestorePage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const BackupRestorePage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsValue = ref.watch(settingsProvider);

    final body = settingsValue.when(
      loading: () => const Center(child: CircularProgressIndicator.adaptive()),
      error: (error, stackTrace) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text('Error: $error'),
        ),
      ),
      data: (settings) {
        final sections = [
          // 1. General Section
          _buildGeneralSection(context, ref, settings, l10n),

          // 2. Network / API Section
          _buildNetworkSection(
            context,
            l10n,
            _openGqlPathPage,
            _openGeneratePage,
            ref,
            settings,
            _remoteFastApiUrlController,
            _fastApiApiKeyController,
          ),

          // 3. Storage Section
          _buildStorageSection(context, ref, settings, l10n),

          // 4. Logs / Search Section
          _buildLogsSection(context, l10n, _openLogPage),
          _section(context, l10n.others, [
            _settingsLink(
              context,
              Icons.settings_backup_restore_outlined,
              l10n.backup_and_restore,
              _openBackupRestorePage,
            ),
            _settingsLink(
              context,
              Icons.info_outline,
              l10n.about,
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutPage()),
              ),
              subtitle: "${l10n.about} ${l10n.app_title}",
            ),
          ]),
        ];
        final padding = EdgeInsets.only(
          // Keep the last disclosure indicator clear of the floating sync action.
          bottom: TabBarInsets.listBottom(
            context,
            standard: _iosSettings ? 56 : 24,
          ),
        );
        return _iosSettings
            ? ui.SettingsList(sections: sections, contentPadding: padding)
            : ListView(padding: padding, children: sections);
      },
    );
    if (_iosSettings) return _iosSettingsPage(l10n.settings, body);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: body,
    );
  }
}
