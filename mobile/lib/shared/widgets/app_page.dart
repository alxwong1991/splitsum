import 'package:flutter/material.dart';

import '../../features/account/widgets/account_menu_button.dart';
import 'theme_mode_button.dart';

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.navigationLocked = false,
    this.showAccountShortcut = true,
    this.onAccount,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final bool navigationLocked;
  final bool showAccountShortcut;
  final VoidCallback? onAccount;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !navigationLocked,
    child: Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          const ThemeModeButton(),
          ...?actions,
          AccountMenuButton(
            enabled: !navigationLocked,
            showAccount: showAccountShortcut,
            onAccount: onAccount,
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...children, const SizedBox(height: 28)],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
