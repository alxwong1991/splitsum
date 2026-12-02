import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/request_status.dart';
import '../../auth/state/session_scope.dart';
import '../state/summary_controller.dart';

class ShareSummaryScreen extends StatefulWidget {
  const ShareSummaryScreen({super.key, required this.groupId});
  final String groupId;

  @override
  State<ShareSummaryScreen> createState() => _ShareSummaryScreenState();
}

class _ShareSummaryScreenState extends State<ShareSummaryScreen>
    with WidgetsBindingObserver {
  SummaryController? _controller;
  bool _sharing = false;
  bool _copying = false;
  String? _actionError;

  bool get _busy => _sharing || _copying;
  bool get _nativeSharing =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= SummaryController(SessionScope.of(context)!, widget.groupId)
      ..load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        ModalRoute.of(context)?.isCurrent == true) {
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _actionError = null);
    await _controller!.load();
  }

  Future<void> _share(BuildContext buttonContext) async {
    final controller = _controller!;
    if (_busy || !controller.canShare) return;
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      setState(() {
        _actionError = 'Could not position the share sheet. Try again or use Copy summary.';
      });
      return;
    }
    final origin = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    final text = controller.summary!.text;
    setState(() {
      _sharing = true;
      _actionError = null;
    });
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          title: 'SplitSum group summary',
          subject: 'SplitSum group summary',
          sharePositionOrigin: origin,
          mailToFallbackEnabled: false,
          downloadFallbackEnabled: false,
        ),
      );
    } on PlatformException {
      if (mounted) {
        setState(() {
          _actionError =
              'Could not open the share sheet. Try again or use Copy summary.';
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _actionError =
              'Sharing is unavailable in this app build. Use Copy summary.';
        });
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copy() async {
    final controller = _controller!;
    if (_busy || !controller.canShare) return;
    final text = controller.summary!.text;
    setState(() {
      _copying = true;
      _actionError = null;
    });
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Summary copied to clipboard.')),
        );
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          _actionError =
              'Could not copy the summary. Check clipboard permissions '
              'or select the preview text manually.';
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _actionError =
              'Clipboard access is unavailable. Select the preview text '
              'to copy it manually.';
        });
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.summary;
        final enabled = controller.canShare && !_busy;
        return AppPage(
          title: 'Share summary',
          navigationLocked: _busy,
          actions: [
            IconButton(
              tooltip: 'Refresh summary',
              onPressed: _busy || controller.loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
          children: [
            const PageHeader(
              title: 'Review before sharing.',
              subtitle: 'A snapshot of your group, straight from SplitSum.',
              icon: Icons.ios_share_outlined,
              compact: true,
            ),
            const InfoNote(
              text:
                  'This summary contains group and participant names and financial amounts. '
                  'Share only with people you trust. Once copied or shared, '
                  'it cannot be revoked and may become outdated. '
                  'No payment is transferred or verified.',
            ),
            RequestStatus(
              loading: controller.loading,
              busy: _busy,
              error: controller.error,
              onRetry: _load,
            ),
            if (summary != null) ...[
              const SizedBox(height: 16),
              ContentCard(child: SelectableText(summary.text)),
              const SizedBox(height: 16),
              if (_nativeSharing)
                Builder(
                  builder: (buttonContext) => FilledButton.icon(
                    onPressed: enabled ? () => _share(buttonContext) : null,
                    icon: const Icon(Icons.ios_share_outlined),
                    label: Text(_sharing ? 'Sharing...' : 'Share summary'),
                  ),
                )
              else
                const InfoNote(
                  text:
                      'Use Copy summary on web or desktop. The device share '
                      'sheet is available in the iOS and Android apps.',
                ),
              OutlinedButton.icon(
                onPressed: enabled ? _copy : null,
                icon: const Icon(Icons.copy_outlined),
                label: Text(_copying ? 'Copying...' : 'Copy summary'),
              ),
            ],
            if (_actionError != null) ...[
              const SizedBox(height: 12),
              Text(
                _actionError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        );
      },
    );
  }
}
