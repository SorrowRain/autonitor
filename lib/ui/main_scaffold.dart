import 'package:material_ui/material_ui.dart';
import 'components/ios_tab_bar.dart';
import 'components/tab_bar_insets.dart';
import 'home/home_page.dart';
import 'search_page.dart';
import 'accounts/accounts_page.dart';
import 'settings/settings_page.dart';
import '../l10n/app_localizations.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  bool _canMinimize = false;
  bool _tabBarMinimized = false;
  double _dragDistance = 0;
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _canMinimize =
        TabBarInsets.overlaysBody(context) &&
        MediaQuery.viewInsetsOf(context).bottom == 0 &&
        !MediaQuery.accessibleNavigationOf(context);
    if (!_canMinimize) {
      _tabBarMinimized = false;
      _dragDistance = 0;
    }
  }

  void _setMinimized(bool minimized) {
    _dragDistance = 0;
    if (_tabBarMinimized != minimized) {
      setState(() => _tabBarMinimized = minimized);
    }
  }

  // Flutter lists don't drive UITabBarController's native scroll observer.
  // Only send changes of state to UIKit. Ignore nested lists and bounce.
  bool _onPageScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (event.depth != 0 || metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    if (event is ScrollStartNotification) _dragDistance = 0;
    if (event is! ScrollUpdateNotification) return false;
    if (metrics.extentBefore <= 0) {
      _setMinimized(false);
    } else if (event.dragDetails != null && !metrics.outOfRange) {
      final delta = event.scrollDelta ?? 0;
      if (delta == 0) return false;
      if ((delta > 0) == _tabBarMinimized) {
        _dragDistance = 0;
      } else {
        // Reveal faster than we hide, so a small reversal restores navigation.
        _dragDistance += delta.abs();
        if (_dragDistance >= (_tabBarMinimized ? 12 : 32)) {
          _setMinimized(!_tabBarMinimized);
        }
      }
    }
    return false;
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
      _tabBarMinimized = false;
      _dragDistance = 0;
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
              HeroMode(
                enabled: index == _selectedIndex,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _canMinimize && index == _selectedIndex
                      ? _onPageScroll
                      : null,
                  child: page,
                ),
              ),
          ],
        ),
      ),
    );

    final Color navigationBackgroundColor =
        theme.navigationBarTheme.backgroundColor ??
        theme.colorScheme.surfaceContainer;

    return Scaffold(
      extendBody: useIosTabBar,
      body: Row(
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
      bottomNavigationBar: useSideNav
          ? null
          : useIosTabBar
          ? Offstage(
              offstage: MediaQuery.viewInsetsOf(context).bottom > 0,
              child: IosTabBar(
                selectedIndex: _selectedIndex,
                onTap: _onItemTapped,
                minimized: _tabBarMinimized,
                onExpand: () => _setMinimized(false),
                titles: [l10n.home, l10n.search, l10n.accounts, l10n.settings],
                brightness: theme.brightness,
                tint: theme.colorScheme.primary,
              ),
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
