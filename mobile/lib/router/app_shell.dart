import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/session.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = session.profile;
    final landlord = profile?.isLandlord == true;
    final location = GoRouterState.of(context).uri.path;
    final tabs = landlord
        ? const [
            (path: '/landlord', label: 'Dashboard', icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard),
            (path: '/chats', label: 'Chats', icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble),
            (path: '/visits', label: 'Visits', icon: Icons.event_outlined, activeIcon: Icons.event),
            (path: '/profile', label: 'Profile', icon: Icons.person_outline, activeIcon: Icons.person),
          ]
        : const [
            (path: '/explore', label: 'Explore', icon: Icons.search_outlined, activeIcon: Icons.search),
            (path: '/favorites', label: 'Saved', icon: Icons.favorite_border, activeIcon: Icons.favorite),
            (path: '/chats', label: 'Chats', icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble),
            (path: '/visits', label: 'Visits', icon: Icons.event_outlined, activeIcon: Icons.event),
            (path: '/profile', label: 'Profile', icon: Icons.person_outline, activeIcon: Icons.person),
          ];
    var index = tabs.indexWhere((tab) => location == tab.path || location.startsWith('${tab.path}/'));
    if (index < 0) index = 0;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => context.go(tabs[value].path),
        destinations: tabs
            .map((tab) => NavigationDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.activeIcon),
                  label: tab.label,
                ))
            .toList(),
      ),
    );
  }
}
