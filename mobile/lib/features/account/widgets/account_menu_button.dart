import 'package:flutter/material.dart';

import '../../auth/state/session_scope.dart';

Future<void> confirmSignOut(BuildContext context) async {
  final session = SessionScope.of(context);
  if (session == null || session.busy) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sign out?'),
      content: const Text(
        'Unsaved form changes will be lost. If a bill or settlement save was '
        'uncertain, check its history when you sign in again before recording it again.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Stay signed in'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (context.mounted && confirmed == true && !session.busy) {
    await session.signOut();
  }
}

class AccountMenuButton extends StatelessWidget {
  const AccountMenuButton({
    super.key,
    this.enabled = true,
    this.showAccount = true,
    this.onAccount,
  });

  final bool enabled;
  final bool showAccount;
  final VoidCallback? onAccount;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    if (session?.account == null) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Account menu',
      enabled: enabled && !session!.busy,
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (action) async {
        if (action == 'account') {
          if (onAccount != null) {
            onAccount!();
          } else {
            await Navigator.of(context).pushNamed<void>('/account');
          }
        } else if (action == 'sign-out') {
          await confirmSignOut(context);
        }
      },
      itemBuilder: (_) => [
        if (showAccount)
          const PopupMenuItem(
            value: 'account',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person_outline),
              title: Text('Account'),
            ),
          ),
        const PopupMenuItem(
          value: 'sign-out',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Sign out'),
          ),
        ),
      ],
    );
  }
}
