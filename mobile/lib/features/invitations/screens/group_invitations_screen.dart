import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/section_title.dart';
import '../../auth/state/session_scope.dart';
import '../../../shared/widgets/request_status.dart';
import '../models/invitation.dart';
import '../state/group_invitations_controller.dart';

class GroupInvitationsScreen extends StatefulWidget {
  const GroupInvitationsScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  final String groupId;
  final String groupName;

  @override
  State<GroupInvitationsScreen> createState() => _GroupInvitationsScreenState();
}

class _GroupInvitationsScreenState extends State<GroupInvitationsScreen>
    with WidgetsBindingObserver {
  GroupInvitationsController? _controller;
  final _email = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= GroupInvitationsController(
      SessionScope.of(context)!,
      widget.groupId,
    )..load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _controller?.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final controller = _controller!;
    final saved = await controller.send(_email.text.trim().toLowerCase());
    if (!mounted || !saved) return;
    _email.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Invitation available in their inbox.')),
    );
  }

  Future<void> _cancel(Invitation invitation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel invitation?'),
        content: Text(
          '${invitation.recipientEmail} will no longer be able to accept it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep invitation'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel invitation'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _controller!.cancel(invitation.id);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => PopScope(
        canPop: !controller.busy,
        child: AppPage(
          title: 'Group invitations',
          navigationLocked: controller.busy,
          actions: [
            IconButton(
              tooltip: 'Refresh invitations',
              onPressed: controller.busy || controller.loading
                  ? null
                  : controller.load,
              icon: const Icon(Icons.refresh),
            ),
          ],
          children: [
            PageHeader(
              title: 'Make room for one more.',
              subtitle:
                  'Invite a registered SplitSum user to ${widget.groupName}.',
              icon: Icons.person_add_outlined,
            ),
            Form(
              key: _form,
              child: TextFormField(
                controller: _email,
                enabled: controller.canChange,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.send,
                autocorrect: false,
                maxLength: 254,
                decoration: const InputDecoration(
                  labelText: 'Account email',
                  prefixIcon: Icon(Icons.alternate_email),
                ),
                validator: (value) {
                  final email = value?.trim().toLowerCase() ?? '';
                  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                    return 'Enter a valid email address.';
                  }
                  final ownEmail = controller.session.account?.email
                      .toLowerCase();
                  if (email == ownEmail) return 'You already own this group.';
                  return null;
                },
                onFieldSubmitted: (_) {
                  if (controller.canChange) _send();
                },
              ),
            ),
            const SizedBox(height: 12),
            const InfoNote(
              text:
                  'They choose a group name when accepting and join with '
                  'access to add and view bills. The owner manages edits and deletions. Invitations appear in the app only; '
                  'no email or phone push is sent. Emails are not verified yet.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: controller.canChange ? _send : null,
              icon: const Icon(Icons.send_outlined),
              label: const Text('Send invitation'),
            ),
            const SizedBox(height: 12),
            RequestStatus(
              loading: controller.loading,
              busy: controller.busy,
              error: controller.error,
              onRetry: controller.load,
            ),
            const SectionTitle('Sent invitations'),
            if (controller.invitations?.isEmpty == true)
              const InfoNote(
                text: 'No invitations yet. Invite someone by email.',
              ),
            for (final invitation
                in controller.invitations ?? <Invitation>[]) ...[
              ContentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      invitation.recipientEmail!,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(label: Text(invitation.status.label)),
                    ),
                    if (invitation.status == InvitationStatus.pending)
                      TextButton(
                        onPressed: controller.canChange
                            ? () => _cancel(invitation)
                            : null,
                        child: const Text('Cancel invitation'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
