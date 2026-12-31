part of 'settings_page.dart';

ui.AbstractSettingsSection _buildNetworkSection(
  BuildContext context,
  AppLocalizations l10n,
  VoidCallback onGqlPathTap,
  VoidCallback onGeneratorTap,
  WidgetRef ref,
  AppSettings settings,
  TextEditingController remoteFastApiUrlController,
  TextEditingController fastApiApiKeyController,
) {
  final colorScheme = Theme.of(context).colorScheme;
  final textTheme = Theme.of(context).textTheme;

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

  return _section(context, l10n.api_request_settings, [
    _settingsLink(
      context,
      Icons.api_outlined,
      l10n.graphql_path_config,
      onGqlPathTap,
    ),
    _settingsLink(
      context,
      Icons.build_circle_outlined,
      l10n.xclient_generator_title,
      onGeneratorTap,
    ),
    _choice<String>(
      context,
      title: l10n.api_request_mode,
      multiline: true,
      icon: Icons.code_outlined,
      currentValue: settings.apiRequestMode,
      helpText: l10n.view_on_github,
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
    if (settings.apiRequestMode == "curl_cffi" && _iosSettings) ...[
      ui.SettingsTile(
        title: Text(l10n.remote_fastapi_service_url),
        titleDescription: ios.CupertinoTextFormFieldRow(
          padding: EdgeInsets.zero,
          controller: remoteFastApiUrlController,
          placeholder: 'http://192.168.1.2:8000/fetch',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: validateRemoteFastApiUrl,
          onChanged: saveUrl,
        ),
      ),
      ui.SettingsTile(
        title: Text(l10n.fastapi_api_key),
        titleDescription: ios.CupertinoTextFormFieldRow(
          padding: EdgeInsets.zero,
          controller: fastApiApiKeyController,
          placeholder: l10n.fastapi_api_key_optional,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onChanged: saveKey,
        ),
      ),
    ] else if (settings.apiRequestMode == "curl_cffi") ...[
      const SizedBox(height: 8),
      Card(
        elevation: 0,
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.remote_fastapi_service_url,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: remoteFastApiUrlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: InputDecoration(
                  labelText: l10n.remote_fastapi_service_url,
                  hintText: 'http://127.0.0.1:8000/fetch',
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: validateRemoteFastApiUrl,
                onChanged: saveUrl,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.fastapi_api_key,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: fastApiApiKeyController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.done,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.fastapi_api_key,
                  hintText: l10n.fastapi_api_key_optional,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: saveKey,
              ),
            ],
          ),
        ),
      ),
    ],
  ]);
}
