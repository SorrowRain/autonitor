part of 'settings_page.dart';

prefs.Section _buildNetworkSection(
  BuildContext context,
  AppLocalizations l10n,
  VoidCallback onGqlPathTap,
  VoidCallback onGeneratorTap,
  WidgetRef ref,
  AppSettings settings,
  TextEditingController remoteFastApiUrlController,
  TextEditingController fastApiApiKeyController,
) {
  String? validateRemoteFastApiUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    final isValid =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;

    return isValid ? null : l10n.invalid_fastapi_url;
  }

  void saveUrl(String value) {
    if (validateRemoteFastApiUrl(value) == null) {
      ref.read(settingsProvider.notifier).updateRemoteFastApiUrl(value.trim());
    }
  }

  void saveKey(String value) {
    ref.read(settingsProvider.notifier).updateFastApiApiKey(value.trim());
  }

  if (remoteFastApiUrlController.text != settings.remoteFastApiUrl) {
    remoteFastApiUrlController.text = settings.remoteFastApiUrl;
  }
  if (fastApiApiKeyController.text != settings.fastApiApiKey) {
    fastApiApiKeyController.text = settings.fastApiApiKey;
  }

  return prefs.section(context, l10n.api_request_settings, [
    prefs.link(
      context,
      Icons.api_outlined,
      l10n.graphql_path_config,
      onGqlPathTap,
    ),
    prefs.link(
      context,
      Icons.build_circle_outlined,
      l10n.xclient_generator_title,
      onGeneratorTap,
    ),
    prefs.choice<String>(
      context,
      title: l10n.api_request_mode,
      multiline: true,
      icon: Icons.code_outlined,
      currentValue: settings.apiRequestMode,
      help: (label: l10n.view_on_github, open: _openRequestHelp),
      options: {
        "dio": "dio",
        "native": "native (built-in)",
        "curl_cffi": "curl_cffi (remote)",
      },
      onChanged: (newValue) {
        if (newValue == null) return;
        ref.read(settingsProvider.notifier).updateApiRequestMode(newValue);
      },
    ),
    if (settings.apiRequestMode == 'curl_cffi')
      ...prefs.fieldGroup(context, [
        prefs.textField(
          context,
          title: l10n.remote_fastapi_service_url,
          controller: remoteFastApiUrlController,
          hint: AppUi.isIOS
              ? 'http://192.168.1.2:8000/fetch'
              : 'http://127.0.0.1:8000/fetch',
          keyboardType: TextInputType.url,
          next: true,
          validator: validateRemoteFastApiUrl,
          onChanged: saveUrl,
        ),
        prefs.textField(
          context,
          title: l10n.fastapi_api_key,
          controller: fastApiApiKeyController,
          hint: l10n.fastapi_api_key_optional,
          secret: true,
          onChanged: saveKey,
        ),
      ]),
  ]);
}
