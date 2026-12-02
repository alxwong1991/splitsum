import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/request_status.dart';
import '../../auth/state/session_scope.dart';
import '../../bills/models/bill.dart';
import '../../bills/screens/add_bill_screen.dart';
import '../../bills/screens/bill_details_screen.dart';
import '../../bills/state/bills_controller.dart';
import '../../bills/widgets/bill_history.dart';
import '../../settlements/models/settlement.dart';
import '../../settlements/screens/record_settlement_screen.dart';
import '../../settlements/state/settlements_controller.dart';
import '../../settlements/widgets/balances_panel.dart';
import '../../summaries/screens/share_summary_screen.dart';
import '../state/groups_controller.dart';
import '../widgets/group_people_panel.dart';

enum _GroupTab { bills, balances, people }

class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key, required this.groupId});
  final String groupId;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> with WidgetsBindingObserver {
  BillsController? _bills;
  GroupsController? _groups;
  SettlementsController? _settlements;
  _GroupTab _tab = _GroupTab.bills;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context)!;
    _groups ??= GroupsController(session);
    _settlements ??= SettlementsController(session, widget.groupId);
    _bills ??= BillsController(session, widget.groupId)..load();
  }

  Future<void> _refresh() async {
    if (_groups!.busy ||
        _groups!.loading ||
        _bills!.busy ||
        _bills!.loading ||
        _settlements!.loading) {
      return;
    }
    if (_groups!.needsRefresh || _groups!.error != null) {
      await _groups!.loadDetail(widget.groupId);
      if (!mounted) return;
    }
    await _bills!.load();
    if (mounted && _tab == _GroupTab.balances) await _settlements!.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bills?.dispose();
    _groups?.dispose();
    _settlements?.dispose();
    super.dispose();
  }

  Future<void> _open(String billId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BillDetailsScreen(controller: _bills!, billId: billId),
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _add() async {
    final result = await Navigator.of(context).push<Bill>(
      MaterialPageRoute<Bill>(
        builder: (_) => AddBillScreen(controller: _bills!),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      await _open(result.id);
    } else {
      await _refresh();
    }
  }

  Future<void> _record(DirectBalance debt) async {
    final saved = await Navigator.of(context).push<Settlement>(
      MaterialPageRoute<Settlement>(
        builder: (_) =>
            RecordSettlementScreen(controller: _settlements!, debt: debt),
      ),
    );
    if (!mounted) return;
    await _refresh();
    if (mounted && saved != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Settlement recorded.')));
    }
  }

  void _select(_GroupTab tab) {
    setState(() => _tab = tab);
    if (tab == _GroupTab.balances) _settlements!.load();
  }

  Future<void> _shareSummary() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ShareSummaryScreen(groupId: widget.groupId),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final bills = _bills!;
    final groups = _groups!;
    return ListenableBuilder(
      listenable: Listenable.merge([bills, groups, _settlements!]),
      builder: (context, _) {
        final detail = bills.groupDetail;
        final peopleCount = detail?.participants
            .where((person) => !person.archived)
            .length;
        final busy = bills.busy || groups.busy;
        final loading =
            bills.loading || groups.loading || _settlements!.loading;
        final enabled =
            !busy &&
            !loading &&
            !groups.needsRefresh &&
            groups.error == null &&
            bills.error == null;
        return PopScope(
          canPop: !busy,
          child: AppPage(
            title: detail?.group.name ?? 'Group',
            navigationLocked: busy,
            actions: [
              IconButton(
                tooltip: 'Refresh group',
                onPressed: busy || loading ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
            children: [
              RequestStatus(
                loading: bills.loading || groups.loading,
                busy: busy,
                error: groups.error ?? bills.error,
                onRetry: _refresh,
              ),
              if (detail != null) ...[
                PageHeader(
                  title: detail.group.name,
                  subtitle:
                      '$peopleCount ${peopleCount == 1 ? 'person' : 'people'}'
                      ' | HKD | ${detail.group.isOwner ? 'Owner' : 'Member'}',
                  icon: Icons.groups_outlined,
                  compact: true,
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<_GroupTab>(
                    segments: const [
                      ButtonSegment(
                        value: _GroupTab.bills,
                        label: Text('Bills'),
                      ),
                      ButtonSegment(
                        value: _GroupTab.balances,
                        label: Text('Balances'),
                      ),
                      ButtonSegment(
                        value: _GroupTab.people,
                        label: Text('People'),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: busy
                        ? null
                        : (value) => _select(value.single),
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: enabled ? _shareSummary : null,
                  icon: const Icon(Icons.ios_share_outlined),
                  label: const Text('Preview & share summary'),
                ),
                const SizedBox(height: 12),
                if (_tab == _GroupTab.bills)
                  BillHistory(
                    controller: bills,
                    enabled: enabled,
                    onAdd: _add,
                    onOpen: _open,
                    onPeople: () => _select(_GroupTab.people),
                  )
                else if (_tab == _GroupTab.balances)
                  BalancesPanel(
                    controller: _settlements!,
                    enabled: enabled,
                    onRecord: _record,
                  )
                else
                  GroupPeoplePanel(
                    controller: groups,
                    detail: detail,
                    enabled: enabled,
                    onChanged: _refresh,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
