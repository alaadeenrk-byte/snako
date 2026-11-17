import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// Ready-made reasons, by situation (the person can also write their own).
class ReasonOptions {
  ReasonOptions._();

  static const customerCancel = [
    'I changed my mind',
    'I ordered by mistake',
    'It is taking too long',
    'Wrong address or details',
    'The price is too high',
  ];
  static const storeCancel = [
    'Out of stock / an ingredient is missing',
    'Too busy / overloaded',
    'We are closing soon',
    'The address is too far',
    'The order looks suspicious',
  ];
  static const storeNoAnswer = [
    'I did not hear the alarm',
    'I was busy with other customers',
    'The phone or app was closed',
    'The store was closed',
    'Internet problem',
  ];
}

/// Asks why (quick choices + free text). Returns the reason, or null when
/// the person skipped it.
class ReasonDialog extends StatefulWidget {
  final String title;
  final String message;
  final List<String> options;
  final String submitLabel;
  final bool allowSkip;

  const ReasonDialog({
    super.key,
    required this.title,
    required this.message,
    required this.options,
    this.submitLabel = 'Send',
    this.allowSkip = true,
  });

  /// Shows the dialog and returns the reason without saving it.
  static Future<String?> ask(
    BuildContext context, {
    required String title,
    required String message,
    required List<String> options,
    String submitLabel = 'Send',
    bool allowSkip = true,
  }) => showDialog<String>(
    context: context,
    barrierDismissible: allowSkip,
    builder:
        (_) => ReasonDialog(
          title: title,
          message: message,
          options: options,
          submitLabel: submitLabel,
          allowSkip: allowSkip,
        ),
  );

  /// Saves a reason for [orderId] ([kind]: customer_cancel, store_cancel or
  /// store_no_answer) for the Snako team; failures are only logged.
  static Future<void> save(String orderId, String kind, String reason) async {
    try {
      await OrderExtrasService.submitReason(
        orderId: orderId,
        kind: kind,
        reason: reason,
      );
    } catch (error) {
      debugPrint('Could not save the reason: $error');
    }
  }

  @override
  State<ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<ReasonDialog> {
  final _text = TextEditingController();
  String? _choice;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _reason {
    final extra = _text.text.trim();
    if (_choice == null) return extra;
    final chosen = _tr(_choice!);
    return extra.isEmpty ? chosen : '$chosen — $extra';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_tr(widget.title)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_tr(widget.message)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in widget.options)
                  ChoiceChip(
                    label: Text(_tr(option)),
                    selected: _choice == option,
                    onSelected:
                        (selected) =>
                            setState(() => _choice = selected ? option : null),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _tr('Tell us more (optional)'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.allowSkip)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_tr('Skip')),
          ),
        FilledButton(
          onPressed:
              _reason.length < 2
                  ? null
                  : () => Navigator.of(context).pop(_reason),
          child: Text(_tr(widget.submitLabel)),
        ),
      ],
    );
  }
}
