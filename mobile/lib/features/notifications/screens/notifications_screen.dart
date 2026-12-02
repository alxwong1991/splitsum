import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../groups/widgets/group_name_dialog.dart';
import '../../../shared/widgets/request_status.dart';
import '../../groups/screens/group_screen.dart';
import '../../invitations/models/invitation.dart';
import '../models/app_notification.dart';
import '../state/notifications_controller.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.controller,
    required this.onAccount,
  });
  final NotificationsController controller;
  final VoidCallback onAccount;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _invitations = false;
  bool _unreadOnly = false;
  NotificationsController get controller => widget.controller;

  Future<void> _delete(AppNotification notification) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete notification?'),
        content: const Text(
          'This permanently removes the notification from your inbox. '
          'It does not delete a bill or accept, decline, or cancel an invitation. '
          'Pending invitations remain available under Invites.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final removed = await controller.remove(notification.id);
    if (!mounted || !removed) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Notification deleted.')));
  }

  Future<void> _respond(String id, String groupName, bool accept) async {
    String? name;
    if (accept) {
      name = await showGroupNameDialog(
        context,
        title: 'Join $groupName',
        label: 'Your name in this group',
        actionLabel: 'Accept invitation',
      );
      if (!mounted || name == null) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Decline invitation?'),
          content: Text(
            'You will not join $groupName. The owner will be notified.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep invitation'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Decline'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    final saved = accept
        ? await controller.accept(id, name!)
        : await controller.decline(id);
    if (!mounted || !saved) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          accept
              ? 'Joined $groupName. You can now add bills. Owner notified.'
              : 'Invitation declined. Owner notified.',
        ),
      ),
    );
  }

  List<Widget> _responseActions(String id, String groupName) => [
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: controller.canChange
          ? () => _respond(id, groupName, true)
          : null,
      icon: const Icon(Icons.check),
      label: const Text('Accept invitation'),
    ),
    TextButton(
      onPressed: controller.canChange
          ? () => _respond(id, groupName, false)
          : null,
      child: const Text('Decline'),
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final visible = controller.items
          ?.where((item) => !_unreadOnly || item.readAt == null)
          .toList();
      return PopScope(
        canPop: !controller.busy,
        child: AppPage(
          title: 'Activity',
          navigationLocked: controller.busy,
          onAccount: widget.onAccount,
          actions: [
            IconButton(
              tooltip: 'Refresh inbox',
              onPressed: controller.busy || controller.loading
                  ? null
                  : controller.load,
              icon: const Icon(Icons.refresh),
            ),
          ],
          children: [
            const PageHeader(
              title: 'Stay in the loop.',
              subtitle:
                  'Bills, invitations and responses in one place. '
                  'Refresh to check for updates.',
              icon: Icons.notifications_outlined,
              compact: true,
            ),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(
                    'Inbox${controller.unreadCount == null ? '' : ' (${controller.unreadCount})'}',
                  ),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Invites (${controller.pending.length})'),
                ),
              ],
              selected: {_invitations},
              onSelectionChanged: (value) =>
                  setState(() => _invitations = value.single),
            ),
            const SizedBox(height: 16),
            RequestStatus(
              loading: controller.loading,
              busy: controller.busy,
              error: controller.error,
              onRetry: controller.load,
            ),
            const SizedBox(height: 12),
            if (_invitations) ...[
              if (controller.items != null && controller.pending.isEmpty)
                const InfoNote(
                  text: 'No pending invitations. You are all caught up.',
                ),
              for (final invitation in controller.pending) ...[
                ContentCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        invitation.groupName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Join to view participants, bills and balances. '
                        'You can add bills; the owner manages edits and deletions.',
                      ),
                      ..._responseActions(invitation.id, invitation.groupName),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ] else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Unread only'),
                  selected: _unreadOnly,
                  onSelected: (value) => setState(() => _unreadOnly = value),
                ),
              ),
              const SizedBox(height: 12),
              if (visible?.isEmpty == true)
                InfoNote(
                  icon: Icons.inbox_outlined,
                  text: _unreadOnly
                      ? 'No unread notifications in the loaded pages.'
                      : 'No notifications yet. Pending invitations are also available under Invites.',
                ),
              for (final notification in visible ?? <AppNotification>[]) ...[
                _notificationCard(notification),
                const SizedBox(height: 12),
              ],
              if (controller.nextCursor != null)
                OutlinedButton(
                  onPressed: controller.canChange ? controller.loadMore : null,
                  child: const Text('Load older notifications'),
                ),
            ],
          ],
        ),
      );
    },
  );

  Widget _notificationCard(AppNotification notification) {
    final incoming = notification.type == NotificationType.received;
    final isBill = notification.type == NotificationType.billCreated;
    final canRespond =
        incoming &&
        notification.invitationStatus == InvitationStatus.pending &&
        controller.pending.any((item) => item.id == notification.invitationId);
    final colors = Theme.of(context).colorScheme;
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(notification.createdAt.toLocal());
    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isBill
                    ? Icons.receipt_long_outlined
                    : incoming
                    ? Icons.mail_outline
                    : Icons.reply_outlined,
                color: colors.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  notification.type.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: notification.readAt == null
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              if (notification.readAt == null)
                Icon(
                  Icons.circle,
                  size: 10,
                  color: colors.primary,
                  semanticLabel: 'Unread',
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            notification.groupName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            isBill
                ? '${notification.actorName} recorded a bill in this group.'
                : incoming
                ? 'You were invited to join this group. Members can add bills.'
                : '${notification.inviteeEmail} ${notification.type == NotificationType.accepted ? 'accepted' : 'declined'} your invitation.',
          ),
          const SizedBox(height: 8),
          Text(date, style: TextStyle(color: colors.onSurfaceVariant)),
          if (canRespond)
            ..._responseActions(
              notification.invitationId!,
              notification.groupName,
            )
          else if (incoming)
            Text('Current status: ${notification.invitationStatus!.label}'),
          if (isBill)
            TextButton.icon(
              onPressed: controller.busy
                  ? null
                  : () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              GroupScreen(groupId: notification.groupId),
                        ),
                      );
                      if (mounted) await controller.load();
                    },
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('View group bills'),
            ),
          if (notification.readAt == null)
            TextButton.icon(
              onPressed: controller.canChange
                  ? () => controller.markRead(notification.id)
                  : null,
              icon: const Icon(Icons.done),
              label: const Text('Mark as read'),
            )
          else
            TextButton.icon(
              onPressed: controller.canChange
                  ? () => _delete(notification)
                  : null,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete notification'),
            ),
        ],
      ),
    );
  }
}
