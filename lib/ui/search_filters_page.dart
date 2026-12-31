import 'package:autonitor/l10n/app_localizations.dart';
import 'package:autonitor/providers/search_provider.dart';
import 'package:autonitor/ui/components/app_controls.dart';
import 'package:material_ui/material_ui.dart';

class SearchFiltersPage extends StatefulWidget {
  final SearchParam initialParam;

  const SearchFiltersPage({super.key, required this.initialParam});

  @override
  State<SearchFiltersPage> createState() => _SearchFiltersPageState();
}

class _SearchFiltersPageState extends State<SearchFiltersPage> {
  late SearchParam _draft = widget.initialParam;

  void _update(SearchParam param) => setState(() => _draft = param);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final states = {
      FilterState.all: l10n.filters_all,
      FilterState.yes: l10n.filters_yes,
      FilterState.no: l10n.filters_no,
    };

    Widget condition(
      String label,
      IconData icon,
      FilterState value,
      SearchParam Function(FilterState) change,
    ) => AppSegmentedRow(
      title: label,
      icon: icon,
      options: states,
      value: value,
      onChanged: (state) => _update(change(state)),
    );

    return Scaffold(
      backgroundColor: appFilterBackground(context),
      appBar: AppNavigation.bar(
        l10n.filter,
        actions: [
          AppAction(
            icon: Icons.restart_alt_rounded,
            label: l10n.reset,
            onPressed: () => _update(_draft.resetFilters()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppGroup(
            title: l10n.search_fields,
            children: [
              AppRow(
                leading: const AppIcon(Icons.fingerprint_rounded),
                title: l10n.enable_restid_searching,
                subtitle: l10n.enable_restid_searching_subtitle,
                trailing: Switch.adaptive(
                  value: _draft.searchFields.contains(SearchField.restId),
                  onChanged: (_) => _toggleRestId(),
                ),
                onTap: _toggleRestId,
              ),
              ...appMultiSelectRows(
                options: {
                  SearchField.screenName: l10n.screen_name,
                  SearchField.name: l10n.name,
                  SearchField.bio: l10n.bio,
                  SearchField.location: l10n.location,
                  SearchField.link: l10n.link,
                },
                selected: _draft.searchFields,
                onChanged: (fields) =>
                    _update(_draft.copyWith(searchFields: fields)),
              ),
            ],
          ),
          const SizedBox(height: AppMetrics.inset),
          AppGroup(
            title: l10n.followers,
            children: [
              condition(
                l10n.followers,
                Icons.person_outline_rounded,
                _draft.isFollower,
                (state) => _draft.copyWith(isFollower: state),
              ),
              condition(
                l10n.following,
                Icons.person_rounded,
                _draft.isFollowing,
                (state) => _draft.copyWith(isFollowing: state),
              ),
            ],
          ),
          const SizedBox(height: AppMetrics.inset),
          AppGroup(
            title: l10n.attributes,
            children: [
              condition(
                l10n.protected,
                Icons.lock_outline_rounded,
                _draft.isProtected,
                (state) => _draft.copyWith(isProtected: state),
              ),
              condition(
                l10n.verified,
                Icons.verified_outlined,
                _draft.isVerified,
                (state) => _draft.copyWith(isVerified: state),
              ),
            ],
          ),
          const SizedBox(height: AppMetrics.inset),
          AppGroup(
            title: l10n.account_status,
            children: appMultiSelectRows(
              options: {
                AccountStatus.normal: l10n.account_status_normal,
                AccountStatus.suspended: l10n.suspended,
                AccountStatus.deactivated: l10n.deactivated,
                AccountStatus.temporarilyRestricted:
                    l10n.temporarily_restricted,
              },
              selected: _draft.statuses,
              onChanged: (statuses) =>
                  _update(_draft.copyWith(statuses: statuses)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: AppButton(
            onPressed: () => Navigator.pop(context, _draft.normalizeFilters()),
            icon: Icons.done_rounded,
            label: l10n.apply,
            filled: true,
          ),
        ),
      ),
    );
  }

  void _toggleRestId() {
    final fields = {..._draft.searchFields};
    if (!fields.remove(SearchField.restId)) fields.add(SearchField.restId);
    _update(_draft.copyWith(searchFields: fields));
  }
}
