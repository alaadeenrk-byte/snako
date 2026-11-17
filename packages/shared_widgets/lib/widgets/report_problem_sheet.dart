import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// "Report a problem / send feedback" form. What is sent reaches the admin
/// panel's Reports & feedback page, where the team can answer.
class ReportProblemSheet extends StatefulWidget {
  /// customer, driver or partner.
  final String app;
  final String initialType;

  const ReportProblemSheet({
    super.key,
    required this.app,
    this.initialType = 'bug',
  });

  static Future<void> open(
    BuildContext context, {
    required String app,
    String type = 'bug',
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ReportProblemSheet(app: app, initialType: type),
  );

  @override
  State<ReportProblemSheet> createState() => _ReportProblemSheetState();
}

class _ReportProblemSheetState extends State<ReportProblemSheet> {
  late String _type = widget.initialType;
  final _message = TextEditingController();
  final _contact = TextEditingController();
  bool _sending = false;
  String? _error;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void dispose() {
    _message.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.length < 5) {
      setState(() => _error = _tr('Please describe it in a few words.'));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      String? version;
      try {
        final info = await PackageInfo.fromPlatform();
        version = info.version;
      } catch (_) {}
      await FeedbackService.submit(
        type: _type,
        app: widget.app,
        message: message,
        contact: _contact.text,
        appVersion: version,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final thanks = _tr('Thank you! The Snako team received it.');
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(thanks)));
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = {
      'bug': _tr('Problem / bug'),
      'feedback': _tr('Feedback'),
      'complaint': _tr('Complaint'),
      'idea': _tr('Idea'),
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tr('Tell the Snako team'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in types.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _type == entry.key,
                    onSelected:
                        _sending
                            ? null
                            : (_) => setState(() => _type = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              minLines: 4,
              maxLines: 8,
              maxLength: 3000,
              decoration: InputDecoration(
                labelText: _tr('What happened?'),
                hintText: _tr(
                  'Describe the problem or your idea. For a bug: what you did and what you saw.',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: _contact,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: _tr('Phone or email (optional)'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send),
              label: Text(_tr(_sending ? 'Sending…' : 'Send')),
            ),
          ],
        ),
      ),
    );
  }
}
