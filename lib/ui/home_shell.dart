import 'package:flutter/material.dart';
import 'screens/live_map_screen.dart';
import 'screens/league_screen.dart';
import '../services/cloud_service.dart';
import '../services/update_service.dart';
import 'screens/user_screen.dart';
import 'screens/account_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); CloudService.instance.addListener(_accountChanged); CloudService.instance.sync(); WidgetsBinding.instance.addPostFrameCallback((_) { _accountChanged(); UpdateService.notifyIfAvailable(context); }); }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); CloudService.instance.removeListener(_accountChanged); super.dispose(); }
  @override void didChangeAppLifecycleState(AppLifecycleState state) { if (state == AppLifecycleState.resumed) { CloudService.instance.consumeAuthLink(); CloudService.instance.sync(); } }
  bool _recoveryOpen = false;
  void _accountChanged() {
    if (!mounted || _recoveryOpen || !CloudService.instance.recoveryRequested) return;
    _recoveryOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AccountScreen(recoverySession: true)));
      _recoveryOpen = false;
    });
  }
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          LiveMapScreen(active: _currentIndex == 0),
          const LeagueScreen(),
          UserScreen(active: _currentIndex == 2),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        animationDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Start',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'League',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Me',
          ),
        ],
      ),
    );
  }
}
