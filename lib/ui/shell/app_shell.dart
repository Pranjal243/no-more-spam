import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../screens/connect_screen.dart';
import '../screens/finish_screen.dart';
import '../screens/review_screen.dart';

/// Primary scaffold hosting Connect, Review, and Finish destinations.
class AppShell extends StatefulWidget {
  /// Creates the [AppShell].
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  static const List<Widget> _screens = <Widget>[
    ConnectScreen(),
    ReviewScreen(),
    FinishScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: _screens,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.link_outlined),
            selectedIcon: const Icon(Icons.link),
            label: l10n.navConnectLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.inbox_outlined),
            selectedIcon: const Icon(Icons.inbox),
            label: l10n.navReviewLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.check_circle_outline),
            selectedIcon: const Icon(Icons.check_circle),
            label: l10n.navFinishLabel,
          ),
        ],
      ),
    );
  }
}
