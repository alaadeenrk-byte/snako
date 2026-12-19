import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// For a store without a favourite driver: sends the order to every
/// available driver near the store, and the first one to accept takes it.
class NearbyDriversButton extends StatefulWidget {
  final String orderId;

  /// A big filled button (cashier board, assign screen) instead of an
  /// outlined one.
  final bool filled;

  /// Called after the order was sent, with how many drivers were told.
  final ValueChanged<int>? onSent;

  const NearbyDriversButton({
    super.key,
    required this.orderId,
    this.filled = false,
    this.onSent,
  });

  /// Asks, sends, and tells the store how it went. Returns the number of
  /// drivers told, or null when the store cancelled or it failed.
  static Future<int?> send(BuildContext context, String orderId) async {
    String tr(String text) => AppStrings.translate(context, text);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            icon: const Icon(Icons.campaign_outlined),
            title: Text(tr('Send to all nearby drivers?')),
            content: Text(
              tr(
                'Every available driver near your store gets this order. The first one to accept takes it.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr('Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(tr('Send')),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) return null;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = await HandoverService().sendToNearbyDrivers(orderId);
      if (!context.mounted) return count;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: count > 0 ? SnakoColors.mintTea : null,
          content: Text(
            count > 0
                ? AppStrings.format(
                  context,
                  'Sent to {count} nearby drivers. The first to accept takes it.',
                  values: {'count': '$count'},
                )
                : tr(
                  'No driver is near your store right now. The order stays open, so any driver can still take it.',
                ),
          ),
        ),
      );
      return count;
    } catch (error) {
      if (context.mounted) {
        final message =
            (error as dynamic).message is String
                ? (error as dynamic).message as String
                : error.toString();
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: SnakoColors.harissa,
            content: Text(
              AppStrings.format(
                context,
                'Could not send the order: {error}',
                values: {'error': AppStrings.translate(context, message)},
              ),
            ),
          ),
        );
      }
      return null;
    }
  }

  @override
  State<NearbyDriversButton> createState() => _NearbyDriversButtonState();
}

class _NearbyDriversButtonState extends State<NearbyDriversButton> {
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    final count = await NearbyDriversButton.send(context, widget.orderId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (count != null) widget.onSent?.call(count);
  }

  @override
  Widget build(BuildContext context) {
    final icon =
        _busy
            ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
            : const Icon(Icons.campaign_outlined, size: 20);
    final label = Text(
      AppStrings.translate(context, 'Send to all nearby drivers'),
      maxLines: 2,
      textAlign: TextAlign.center,
    );
    final onPressed = _busy ? null : _send;
    return widget.filled
        ? FilledButton.icon(
          onPressed: onPressed,
          icon: icon,
          label: label,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            backgroundColor: SnakoColors.harissa,
            foregroundColor: Colors.white,
          ),
        )
        : OutlinedButton.icon(
          onPressed: onPressed,
          icon: icon,
          label: label,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
          ),
        );
  }
}
