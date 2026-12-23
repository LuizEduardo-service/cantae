import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/cantae_nav_bar.dart';

/// The three tabs and their bar (NAV-01..07). Each tab keeps its own stack
/// and scroll; tapping the active tab returns it to its root (UI_GUIDELINES
/// §2.2).
/// System back at the Ensaiar or Perfil root opens the Biblioteca (NAV-18);
/// at the Biblioteca root it leaves the app (NAV-19).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _go(int index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    final index = navigationShell.currentIndex;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      // A second-level screen covering the shell stops the tabs' tickers, so
      // the Ensaiar tab stops searching behind it (NAV-12).
      child: TickerMode(
        enabled: ModalRoute.isCurrentOf(context) ?? true,
        child: Scaffold(
          body: navigationShell,
          bottomNavigationBar: CantaeNavBar(currentIndex: index, onTap: _go),
        ),
      ),
    );
  }
}
