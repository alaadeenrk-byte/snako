import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

import '../services/handover_service.dart';
import 'share_link_sheet.dart';

/// Shows the store's pickup code or the customer's delivery code as a QR
/// code and six digits, for the driver to scan, plus a button to confirm the
/// handover from this side.
class HandoverCodeSheet extends StatefulWidget {
  final String orderId;
  final HandoverStage stage;

  const HandoverCodeSheet({
    super.key,
    required this.orderId,
    required this.stage,
  });

  /// Returns true when the handover was confirmed from this sheet.
  static Future<bool> show(
    BuildContext context, {
    required String orderId,
    required HandoverStage stage,
  }) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => HandoverCodeSheet(orderId: orderId, stage: stage),
    );
    return confirmed ?? false;
  }

  @override
  State<HandoverCodeSheet> createState() => _HandoverCodeSheetState();
}

class _HandoverCodeSheetState extends State<HandoverCodeSheet> {
  final _service = HandoverService();
  late Future<HandoverCode> _code;
  bool _confirming = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _order;
  bool _closed = false;

  bool get _isPickup => widget.stage == HandoverStage.pickup;

  @override
  void initState() {
    super.initState();
    _code = _service.getCode(widget.orderId, widget.stage);
    // Closes by itself once the driver has scanned or typed the code.
    _order = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .listen((snapshot) {
          final status =
              (snapshot.data()?['status'] as String? ?? '').toLowerCase();
          final done =
              _isPickup
                  ? const [
                    'pickedup',
                    'picked_up',
                    'delivered',
                    'cancelled',
                  ].contains(status)
                  : const ['delivered', 'cancelled'].contains(status);
          if (done && mounted && !_closed) {
            _closed = true;
            Navigator.of(context).pop(status != 'cancelled');
          }
        }, onError: (_) {});
  }

  @override
  void dispose() {
    _order?.cancel();
    super.dispose();
  }

  Future<void> _confirm() async {
    final yes = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(
              AppStrings.translate(
                dialogContext,
                _isPickup ? 'Confirm pickup' : 'Confirm delivery',
              ),
            ),
            content: Text(
              AppStrings.translate(
                dialogContext,
                _isPickup
                    ? 'Confirm that the driver has taken this order?'
                    : 'Confirm that you received your order?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(AppStrings.translate(dialogContext, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(AppStrings.translate(dialogContext, 'Confirm')),
              ),
            ],
          ),
    );
    if (yes != true || !mounted) return;
    setState(() => _confirming = true);
    try {
      await _service.confirm(widget.orderId, widget.stage);
      if (mounted && !_closed) {
        _closed = true;
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(HandoverService.errorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: FutureBuilder<HandoverCode>(
          future: _code,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  HandoverService.errorMessage(snapshot.error!),
                  textAlign: TextAlign.center,
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final code = snapshot.data!;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.translate(
                    context,
                    _isPickup ? 'Pickup code' : 'Delivery code',
                  ),
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.translate(
                    context,
                    _isPickup
                        ? 'The driver scans this code when taking the order.'
                        : 'Show this to your driver only when you have your food.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Center(child: LinkQrCode(link: code.qrUrl, size: 200)),
                const SizedBox(height: 12),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${code.code.substring(0, 3)} ${code.code.substring(3)}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 6,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppStrings.translate(
                    context,
                    'Never share this code by phone or message.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _confirming ? null : _confirm,
                  icon:
                      _confirming
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.check_circle_outline),
                  label: Text(
                    AppStrings.translate(
                      context,
                      _isPickup
                          ? 'The driver has the order'
                          : 'I received my order',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
