import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../providers/analysis_provider.dart';
import 'components/ios_tab_bar.dart';
import 'components/app_controls.dart';
import 'home/analysis_page.dart';
import 'home/home_page.dart';
import 'search_page.dart';
import 'accounts/accounts_page.dart';
import 'settings/settings_page.dart';
import '../l10n/app_localizations.dart';

class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  final GlobalKey<SearchPageState> _searchPageKey = GlobalKey();
  late final AnimationController _tabAnimController;
  late final Animation<double> _tabFadeAnim;
  late final Animation<double> _tabScaleAnim;

  @override
  void initState() {
    super.initState();
    _tabAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _tabAnimController,
      curve: Curves.easeOutCubic,
    );
    _tabFadeAnim = Tween<double>(begin: 0.25, end: 1.0).animate(curved);
    _tabScaleAnim = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
  }

  @override
  void dispose() {
    _tabAnimController.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    if (_selectedIndex == index) {
      if (index == 1) {
        _searchPageKey.currentState?.requestSearchFocus();
      }
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _selectedIndex = index;
    });

    if (MediaQuery.disableAnimationsOf(context)) {
      _tabAnimController.value = 1.0;
    } else {
      _tabAnimController.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final useSideNav = TabBarInsets.useRail(context);
    final useIosTabBar = TabBarInsets.overlaysBody(context);

    final List<Widget> pages = <Widget>[
      HomePage(onNavigateToAccounts: () => _onItemTapped(2)),
      SearchPage(key: _searchPageKey),
      AccountsPage(useSideNav: useSideNav),
      const SettingsPage(),
    ];

    final pageView = FadeTransition(
      opacity: _tabFadeAnim,
      child: ScaleTransition(
        scale: _tabScaleAnim,
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            for (final (index, page) in pages.indexed)
              HeroMode(enabled: index == _selectedIndex, child: page),
          ],
        ),
      ),
    );

    final Color navigationBackgroundColor =
        theme.navigationBarTheme.backgroundColor ??
        theme.colorScheme.surfaceContainer;

    return Scaffold(
      extendBody: useIosTabBar,
      body: Stack(
        children: [
          Row(
            children: [
              if (useSideNav)
                LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: NavigationRail(
                            backgroundColor: navigationBackgroundColor,
                            selectedIndex: _selectedIndex,
                            onDestinationSelected: _onItemTapped,
                            labelType: NavigationRailLabelType.all,
                            groupAlignment: -1.0,
                            destinations: [
                              NavigationRailDestination(
                                icon: const Icon(Icons.home_outlined),
                                selectedIcon: const Icon(Icons.home),
                                label: Text(l10n.home),
                              ),
                              NavigationRailDestination(
                                icon: const Icon(Icons.search_outlined),
                                selectedIcon: const Icon(Icons.search),
                                label: Text(l10n.search),
                              ),
                              NavigationRailDestination(
                                icon: const Icon(Icons.people_alt_outlined),
                                selectedIcon: const Icon(Icons.people_alt),
                                label: Text(l10n.accounts),
                              ),
                              NavigationRailDestination(
                                icon: const Icon(Icons.settings_outlined),
                                selectedIcon: const Icon(Icons.settings),
                                label: Text(l10n.settings),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Expanded(child: TabBarInsets(child: pageView)),
            ],
          ),
          _SyncIndicator(onAccountsTab: _selectedIndex == 2),
        ],
      ),
      bottomNavigationBar: useSideNav
          ? null
          : useIosTabBar
          ? IosTabBar(
              selectedIndex: _selectedIndex,
              onTap: _onItemTapped,
              titles: [l10n.home, l10n.search, l10n.accounts, l10n.settings],
              brightness: theme.brightness,
              tint: theme.colorScheme.primary,
            )
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onItemTapped,
              animationDuration: const Duration(milliseconds: 350),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              backgroundColor: navigationBackgroundColor,
              destinations: <NavigationDestination>[
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: l10n.home,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.search_outlined),
                  selectedIcon: const Icon(Icons.search),
                  label: l10n.search,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.people_alt_outlined),
                  selectedIcon: const Icon(Icons.people_alt),
                  label: l10n.accounts,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings),
                  label: l10n.settings,
                ),
              ],
            ),
    );
  }
}

class _SyncIndicator extends ConsumerWidget {
  const _SyncIndicator({required this.onAccountsTab});

  final bool onAccountsTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (isSyncing, isPaused) = ref.watch(
      analysisServiceProvider.select(
        (state) => (state.isProcessing, state.status == AnalysisStatus.paused),
      ),
    );
    final l10n = AppLocalizations.of(context)!;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      right: AppMetrics.inset,
      bottom: TabBarInsets.listBottom(
        context,
        standard: onAccountsTab && AppPage.usesFloatingAction
            ? AppMetrics.stackedActionBottom
            : AppMetrics.inset,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: isSyncing
            ? AppProgressAction(
                key: const ValueKey('active_sync_indicator'),
                paused: isPaused,
                label: l10n.sync_overall_progress,
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const AnalysisPage())),
              )
            : const SizedBox.shrink(key: ValueKey('no_sync_indicator')),
      ),
    );
  }
}
