import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/media/widgets/floating_player_card.dart';
import '../widgets/custom_background.dart';

final GlobalKey<ScaffoldState> appShellScaffoldKey = GlobalKey<ScaffoldState>();

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _hasActiveBottomSheet = false;

  int get _currentIndex => widget.navigationShell.currentIndex;

  static const _destinations = [
    NavigationDrawerDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: Text('首页'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.search),
      selectedIcon: Icon(Icons.search),
      label: Text('搜索'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.explore_outlined),
      selectedIcon: Icon(Icons.explore_rounded),
      label: Text('历史'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.shuffle_outlined),
      selectedIcon: Icon(Icons.shuffle_rounded),
      label: Text('探索'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.favorite_outline),
      selectedIcon: Icon(Icons.favorite_rounded),
      label: Text('收藏'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.download_outlined),
      selectedIcon: Icon(Icons.download_rounded),
      label: Text('下载'),
    ),
    NavigationDrawerDestination(
      icon: Icon(Icons.tune_outlined),
      selectedIcon: Icon(Icons.tune_rounded),
      label: Text('设置'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasActiveBottomSheet = bottomInset > 0;

    // Update state when bottom sheet opens/closes
    if (_hasActiveBottomSheet != hasActiveBottomSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _hasActiveBottomSheet = hasActiveBottomSheet);
        }
      });
    }

    return Scaffold(
      key: appShellScaffoldKey,
      body: CustomBackground(
        child: Stack(
          children: [
            SafeArea(
              bottom: false, // Don't constrain bottom so bottom sheet can use full height
              child: widget.navigationShell,
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: _hasActiveBottomSheet
                  ? const SizedBox.shrink()
                  : const FloatingPlayerCard(),
            ),
          ],
        ),
      ),
      drawer: NavigationDrawer(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == _currentIndex,
          );
          Navigator.of(context).pop();
        },
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 16, 10),
            child: Text(
              'Sutoka',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          const Divider(indent: 28, endIndent: 28),
          ..._destinations,
        ],
      ),
    );
  }
}