import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ShellScreen extends StatelessWidget {
  final Widget child;
  const ShellScreen({super.key, required this.child});

  int _idx(BuildContext ctx) {
    final loc = GoRouterState.of(ctx).matchedLocation;
    if (loc.startsWith('/events'))  return 1;
    if (loc.startsWith('/search'))  return 2;
    if (loc.startsWith('/profile')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _idx(context),
        onDestinationSelected: (i) {
          switch (i) {
            case 0: context.go('/'); break;
            case 1: context.go('/events'); break;
            case 2: context.go('/search'); break;
            case 3: context.go('/profile'); break;
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Explore'),
          NavigationDestination(icon: Icon(Icons.event_outlined),   selectedIcon: Icon(Icons.event),   label: 'Events'),
          NavigationDestination(icon: Icon(Icons.search_outlined),  selectedIcon: Icon(Icons.search),  label: 'Search'),
          NavigationDestination(icon: Icon(Icons.person_outline),   selectedIcon: Icon(Icons.person),  label: 'Profile'),
        ],
      ),
    );
  }
}
