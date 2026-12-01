import 'package:flutter/material.dart';

import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/section_title.dart';
import '../../invitations/screens/group_invitations_screen.dart';
import '../models/group.dart';
import '../state/groups_controller.dart';
import 'group_name_dialog.dart';

class GroupPeoplePanel extends StatefulWidget {
  const GroupPeoplePanel({
    super.key,
    required this.controller,
    required this.detail,
    required this.enabled,
    required this.onChanged,
  });

  final GroupsController controller;
  final GroupDetail detail;
  final bool enabled;
  final Future<void> Function() onChanged;

  @override
  State<GroupPeoplePanel> createState() => _GroupPeoplePanelState();
}

class _GroupPeoplePanelState extends State<GroupPeoplePanel> {
  GroupsController get controller => widget.controller;
  Group get group => widget.detail.group;

  Future<void> _change(Future<void> operation) async {
    await operation;
    if (mounted && controller.error == null) await widget.onChanged();
  }

  Future<void> _renameGroup() async {
    final name = await showGroupNameDialog(
      context,
      title: 'Rename group',
      label: 'Group name',
      initialValue: group.name,
    );
    if (!mounted || name == null || name == group.name) return;
    await _change(controller.renameGroup(group.id, name));
  }

  Future<void> _addSelf() async {
    final name = await showGroupNameDialog(
      context,
      title: 'Add your name',
      label: 'Your name in this group',
    );
    if (!mounted || name == null) return;
    await _change(controller.addParticipant(group.id, name));
  }

  Future<void> _invite() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            GroupInvitationsScreen(groupId: group.id, groupName: group.name),
      ),
    );
    if (mounted) await widget.onChanged();
  }

  Future<void> _renameParticipant(Participant person) async {
    final name = await showGroupNameDialog(
      context,
      title: 'Rename participant',
      label: 'Participant name',
      initialValue: person.name,
    );
    if (!mounted || name == null || name == person.name) return;
    await _change(controller.renameParticipant(group.id, person.id, name));
  }

  Future<void> _archive(Participant person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive participant?'),
        content: Text(
          '${person.name} will no longer be selectable for new bills. '
          '${person.linkedAccount ? 'Their access to this group will be revoked. ' : ''}'
          'Their history remains. If this person represents you, that selection '
          'will be cleared. This cannot be undone yet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _change(controller.archiveParticipant(group.id, person.id));
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.detail.participants.where((p) => !p.archived);
    final archived = widget.detail.participants.where((p) => p.archived);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (group.isOwner) ...[
          FilledButton.icon(
            onPressed: widget.enabled ? _invite : null,
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Invite people / sent invitations'),
          ),
          OutlinedButton.icon(
            onPressed: widget.enabled ? _renameGroup : null,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Rename group'),
          ),
        ] else
          const InfoNote(
            text:
                'You can add and view bills. Only the owner manages the group, '
                'bill edits/deletions and settlements.',
          ),
        const SectionTitle('Participants'),
        Text(
          group.isOwner
              ? 'Invite registered users to join. Existing named participants '
                    'and their history are kept. Tap an unlinked name to select yourself.'
              : 'Members choose their group-specific name when accepting.',
        ),
        const SizedBox(height: 12),
        if (active.isEmpty)
          const InfoNote(text: 'No active participants yet.')
        else
          ContentCard(
            child: Column(
              children: [for (final person in active) _participantRow(person)],
            ),
          ),
        if (group.isOwner && group.selfParticipantId == null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.enabled ? _addSelf : null,
            icon: const Icon(Icons.person_outline),
            label: const Text('Add your name'),
          ),
          const Text('After adding your name, tap it to select yourself.'),
        ],
        if (archived.isNotEmpty) ...[
          const SectionTitle('Archived participants'),
          ContentCard(
            child: Column(
              children: [
                for (final person in archived)
                  ListTile(
                    leading: const Icon(Icons.archive_outlined),
                    title: Text(person.name),
                    subtitle: const Text('Archived'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _participantRow(Participant person) {
    final isSelf = person.id == group.selfParticipantId;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: const Icon(Icons.person_outline),
      ),
      title: Text(person.name),
      subtitle: Text(
        isSelf
            ? 'You${person.linkedAccount ? ' - joined account' : ''}'
            : person.linkedAccount
            ? 'Joined account'
            : 'Named participant',
      ),
      onTap: !widget.enabled || !group.isOwner || person.linkedAccount
          ? null
          : () => _change(
              controller.setSelf(group.id, isSelf ? null : person.id),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSelf)
            Icon(
              Icons.check_circle,
              color: Theme.of(context).colorScheme.primary,
            ),
          if (group.isOwner)
            PopupMenuButton<String>(
              tooltip: 'Options for ${person.name}',
              enabled: widget.enabled,
              onSelected: (value) {
                if (value == 'rename') {
                  _renameParticipant(person);
                } else if (value == 'archive') {
                  _archive(person);
                }
              },
              itemBuilder: (_) => [
                if (!person.linkedAccount)
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                const PopupMenuItem(value: 'archive', child: Text('Archive')),
              ],
            ),
        ],
      ),
    );
  }
}
