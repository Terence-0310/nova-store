import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Frame of the signed-in app: the current tab above a bottom navigation bar.
/// [NavigationBar] is the Material 3 version of BottomNavigationBar.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        // Tapping the current tab again goes back to its first screen.
        onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Trang chủ'),
          NavigationDestination(
              icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: 'Cần mua'),
          NavigationDestination(
              icon: Icon(Icons.support_agent_outlined), selectedIcon: Icon(Icons.support_agent), label: 'Hỗ trợ'),
        ],
      ),
    );
  }
}
