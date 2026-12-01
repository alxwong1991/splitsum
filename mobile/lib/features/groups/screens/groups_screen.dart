import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/request_status.dart';
import '../models/group.dart';
import '../state/groups_controller.dart';
import '../widgets/group_name_dialog.dart';
import 'group_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({
    super.key,
    required this.controller,
    required this.onActivity,
    required this.onReturn,
    required this.onAccount,
  });

  final GroupsController controller;
  final VoidCallback onActivity;
  final Future<void> Function() onReturn;
  final VoidCallback onAccount;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  GroupsController get controller => widget.controller;

  Future<void> _create() async {
    final name = await showGroupNameDialog(
      context,
      title: 'Create group',
      label: 'Group name',
    );
    if (!mounted || name == null) return;
    await controller.createGroup(name);
  }

  Future<void> _open(String groupId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => GroupScreen(groupId: groupId)),
    );
    if (!mounted) return;
    await controller.loadGroups();
    if (mounted) await widget.onReturn();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final disabled =
            controller.loading ||
            controller.busy ||
            controller.needsRefresh ||
            controller.groups == null;
        return PopScope(
          canPop: !controller.busy && !controller.loading,
          child: AppPage(
            title: 'Your groups',
            navigationLocked: controller.busy,
            onAccount: widget.onAccount,
            actions: [
              IconButton(
                tooltip: 'Refresh groups',
                onPressed: controller.busy || controller.loading
                    ? null
                    : controller.loadGroups,
                icon: const Icon(Icons.refresh),
              ),
            ],
            children: [
              const PageHeader(
                title: 'Split with your people.',
                subtitle: 'Open a group to see bills and record spending.',
                icon: Icons.people_outline,
                compact: true,
              ),
              FilledButton.icon(
                onPressed: disabled ? null : _create,
                icon: const Icon(Icons.add),
                label: const Text('Create group'),
              ),
              RequestStatus(
                loading: controller.loading,
                busy: controller.busy,
                error: controller.error,
                onRetry: controller.loadGroups,
              ),
              const SectionTitle('Saved groups'),
              if (controller.groups?.isEmpty == true) ...[
                const InfoNote(
                  text: 'No groups yet. Create one or check your invitations.',
                ),
                TextButton.icon(
                  onPressed: controller.busy ? null : widget.onActivity,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('View invitations in Activity'),
                ),
              ],
              for (final group in controller.groups ?? <Group>[]) ...[
                ContentCard(
                  onTap: disabled ? null : () => _open(group.id),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        child: const Icon(Icons.groups_outlined),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              group.isOwner
                                  ? 'Owner'
                                  : 'Member - can add bills',
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }
}
