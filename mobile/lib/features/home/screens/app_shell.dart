import 'package:flutter/material.dart';

import '../../account/screens/account_screen.dart';
import '../../auth/state/session_scope.dart';
import '../../groups/screens/groups_screen.dart';
import '../../groups/state/groups_controller.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../notifications/state/notifications_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  GroupsController? _groups;
  NotificationsController? _notifications;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context)!;
    _groups ??= GroupsController(session)..loadGroups();
    _notifications ??= NotificationsController(session)..load();
  }

  void _select(int tab) {
    if (_groups!.busy ||
        _notifications!.busy ||
        SessionScope.of(context)!.busy) {
      return;
    }
    setState(() => _tab = tab);
    if (tab == 0) _groups!.loadGroups();
    if (tab == 1) _notifications!.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      if (_tab == 0) _groups?.loadGroups();
      _notifications?.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _groups?.dispose();
    _notifications?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups!;
    final notifications = _notifications!;
    final session = SessionScope.of(context)!;
    return ListenableBuilder(
      listenable: Listenable.merge([groups, notifications]),
      builder: (context, _) {
        final busy = groups.busy || notifications.busy || session.busy;
        return PopScope(
          canPop: !busy && _tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !busy && _tab != 0) _select(0);
          },
          child: Scaffold(
            body: IndexedStack(
              index: _tab,
              children: [
                GroupsScreen(
                  controller: groups,
                  onActivity: () => _select(1),
                  onReturn: notifications.load,
                  onAccount: () => _select(2),
                ),
                NotificationsScreen(
                  controller: notifications,
                  onAccount: () => _select(2),
                ),
                const AccountScreen(),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: busy ? null : _select,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Groups',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: (notifications.unreadCount ?? 0) > 0,
                    label: Text('${notifications.unreadCount ?? 0}'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  selectedIcon: const Icon(Icons.notifications),
                  label: 'Activity',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Account',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
