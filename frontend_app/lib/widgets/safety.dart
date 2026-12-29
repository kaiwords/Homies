import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../state/safety.dart';
import '../theme.dart';
import '../util/content_filter.dart';
import 'ui_kit.dart';

/// True, after saying why, when any of [texts] can't be posted.
bool refuseIfObjectionable(BuildContext context, Iterable<String> texts) {
  if (!texts.any(isObjectionable)) return false;
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text("This can't be posted"),
      content: const Text(
        'It contains words that are abusive, sexual or threatening. Please change it and try again.',
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
    ),
  );
  return true;
}

/// Opens the form that reports someone, or something they wrote, to Leasely.
Future<void> showReportSheet(
  BuildContext context, {
  required String against,
  required String againstName,
  required String kind,
  String? targetId,
  String content = '',
}) {
  final state = HomiesScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _ReportSheet(
        state: state,
        messenger: messenger,
        against: against,
        againstName: againstName,
        kind: kind,
        targetId: targetId,
        content: content,
      ),
    ),
  );
}

class _ReportSheet extends StatefulWidget {
  final HomiesState state;
  final ScaffoldMessengerState messenger;
  final String against;
  final String againstName;
  final String kind;
  final String? targetId;
  final String content;
  const _ReportSheet({
    required this.state,
    required this.messenger,
    required this.against,
    required this.againstName,
    required this.kind,
    required this.targetId,
    required this.content,
  });

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _details = TextEditingController();
  String? _reason;
  bool _alsoBlock = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    var result = await widget.state.reportToLeasely(
      against: widget.against,
      againstName: widget.againstName,
      kind: widget.kind,
      targetId: widget.targetId,
      reason: _reason!,
      details: _details.text.trim(),
      content: widget.content,
    );
    var blocked = false;
    if (result.ok && _alsoBlock) {
      result = await widget.state.blockUser(widget.against, widget.againstName, report: false);
      blocked = result.ok;
    }
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.error;
      });
      return;
    }
    Navigator.pop(context);
    widget.messenger.showSnackBar(SnackBar(
      content: Text(
        blocked
            ? 'Report sent and ${_who(widget.againstName)} blocked. We review reports within 24 hours.'
            : 'Report sent. We review reports within 24 hours.',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                switch (widget.kind) {
                  'post' => 'Report this post',
                  'message' => 'Report this message',
                  _ => 'Report ${_who(widget.againstName)}',
                },
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const Text(
                "This goes to the Leasely team, not to your house. They won't be told who reported them.",
                style: TextStyle(color: HomiesColors.textDim, fontSize: 12),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Reason'),
              DropdownButtonFormField<String>(
                hint: const Text('Select a reason'),
                initialValue: _reason,
                items: [
                  for (final r in reportReasons)
                    DropdownMenuItem(value: r.$1, child: Text(r.$2, style: const TextStyle(fontSize: 13))),
                ],
                onChanged: _busy ? null : (v) => setState(() => _reason = v),
              ),
              const SizedBox(height: 12),
              const FieldLabel('Details (optional)'),
              TextField(
                controller: _details,
                enabled: !_busy,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(hintText: 'What should we know?'),
              ),
              if (!widget.state.isBlocked(widget.against))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _alsoBlock,
                  onChanged: _busy ? null : (v) => setState(() => _alsoBlock = v ?? false),
                  title: Text('Also block ${_who(widget.againstName)}', style: const TextStyle(fontSize: 14)),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: const TextStyle(color: HomiesColors.danger, fontSize: 13)),
                ),
              const SizedBox(height: 16),
              DialogActions(
                onCancel: _busy ? null : () => Navigator.pop(context),
                confirmLabel: _busy ? 'Sending…' : 'Send report',
                onConfirm: _reason == null || _busy ? null : _submit,
                destructive: true,
              ),
            ],
          ),
        ),
      );
}

/// Asks, then blocks. True when the person is now blocked.
Future<bool> confirmBlock(BuildContext context, String userId, String name) async {
  final state = HomiesScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final sameHouse = state.findUser(userId) != null;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Block ${_who(name)}?'),
      content: Text(
        "You won't see their posts or messages, and we'll be told so we can check their account. "
        "They aren't told."
        '${sameHouse ? ' Shared house records, such as bills and chores, still show their name.' : ''}'
        ' You can unblock them in Settings.',
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        DialogActions(
          onCancel: () => Navigator.pop(ctx, false),
          confirmLabel: 'Block',
          onConfirm: () => Navigator.pop(ctx, true),
          destructive: true,
        ),
      ],
    ),
  );
  if (ok != true) return false;
  final result = await state.blockUser(userId, name);
  messenger.showSnackBar(SnackBar(content: Text(result.ok ? '${_who(name, start: true)} is blocked.' : result.error!)));
  return result.ok;
}

/// "⋮" menu with Report and Block for one person, such as in a chat's header.
class PersonSafetyMenu extends StatelessWidget {
  final String userId;
  final String name;
  final VoidCallback? onBlocked;
  const PersonSafetyMenu({super.key, required this.userId, required this.name, this.onBlocked});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Report or block',
        icon: const Icon(Icons.more_vert, color: HomiesColors.textDim),
        itemBuilder: (_) => [
          safetyMenuItem('report', Icons.flag_outlined, 'Report ${_who(name)}'),
          safetyMenuItem('block', Icons.block, 'Block ${_who(name)}'),
        ],
        onSelected: (v) async {
          if (v == 'report') {
            await showReportSheet(context, against: userId, againstName: name, kind: 'person');
          } else if (await confirmBlock(context, userId, name)) {
            onBlocked?.call();
          }
        },
      );
}

PopupMenuItem<String> safetyMenuItem(String value, IconData icon, String label) => PopupMenuItem(
      value: value,
      child: ListTile(
        leading: Icon(icon, color: HomiesColors.danger),
        title: Text(label, style: const TextStyle(color: HomiesColors.danger)),
        dense: true,
        contentPadding: EdgeInsets.zero,
      ),
    );

/// Options for one message: report it or block its sender, plus [extra].
Future<void> showMessageOptions(
  BuildContext context, {
  required String messageId,
  required String from,
  required String fromName,
  required String content,
  required bool mine,
  List<Widget> Function(BuildContext sheet) extra = _none,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...extra(sheet),
          if (!mine) ...[
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: HomiesColors.danger),
              title: const Text('Report message'),
              onTap: () {
                Navigator.pop(sheet);
                showReportSheet(
                  context,
                  against: from,
                  againstName: fromName,
                  kind: 'message',
                  targetId: messageId,
                  content: content,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block, color: HomiesColors.danger),
              title: Text('Block $fromName'),
              onTap: () {
                Navigator.pop(sheet);
                confirmBlock(context, from, fromName);
              },
            ),
          ],
        ],
      ),
    ),
  );
}

List<Widget> _none(BuildContext _) => const [];

/// Someone whose name we don't have is stored as 'Leasely user', which reads
/// oddly mid-sentence.
String _who(String name, {bool start = false}) =>
    name != 'Leasely user' ? name : (start ? 'This person' : 'this person');
