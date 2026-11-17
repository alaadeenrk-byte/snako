import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Asks the store why it cancels, cancels, then saves the reason.
/// Returns false when the store went back.
Future<bool> cancelOrderWithReason(
  BuildContext context, {
  required String orderId,
  required Future<void> Function() cancel,
}) async {
  final reason = await ReasonDialog.ask(
    context,
    title: 'Why are you cancelling this order?',
    message:
        'The customer is told the order was cancelled. Your reason helps the Snako team.',
    options: ReasonOptions.storeCancel,
    submitLabel: 'Cancel order',
  );
  if (reason == null) return false;
  await cancel();
  await ReasonDialog.save(orderId, 'store_cancel', reason);
  return true;
}

/// The store gives this customer a special price: it types the final food
/// price and delivery fee (only lower than the original).
Future<void> showSpecialPriceDialog(BuildContext context, Order order) async {
  String tr(String text) => AppStrings.translate(context, text);
  final food = TextEditingController(text: order.subtotal.round().toString());
  final delivery = TextEditingController(
    text: order.deliveryFee.round().toString(),
  );
  final note = TextEditingController();
  String? error;
  var saving = false;
  final done = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setState) {
          final f = double.tryParse(food.text.trim()) ?? -1;
          final d = double.tryParse(delivery.text.trim()) ?? -1;
          final taxRate = order.subtotal > 0 ? order.tax / order.subtotal : 0;
          final newTotal = f >= 0 && d >= 0 ? f + d + f * taxRate : null;
          return AlertDialog(
            title: Text(tr('Special price for this customer')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppStrings.format(
                      dialogContext,
                      'Type the final prices for order #{id}. They can only be lower than now.',
                      values: {'id': order.id.substring(0, 8)},
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: food,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: tr('Food price (DZD)'),
                      helperText: AppStrings.format(
                        dialogContext,
                        'Now: {amount}',
                        values: {'amount': Formatters.formatPrice(order.subtotal)},
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: delivery,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: tr('Delivery fee (DZD)'),
                      helperText: AppStrings.format(
                        dialogContext,
                        'Now: {amount}',
                        values: {
                          'amount': Formatters.formatPrice(order.deliveryFee),
                        },
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: note,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: tr('Message to the customer (optional)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (newTotal != null)
                    Text(
                      AppStrings.format(
                        dialogContext,
                        'New total: {new} (was {old})',
                        values: {
                          'new': Formatters.formatPrice(newTotal),
                          'old': Formatters.formatPrice(
                            order.originalTotal ?? order.total,
                          ),
                        },
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        error!,
                        style: const TextStyle(color: SnakoColors.harissa),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(tr('Back')),
              ),
              FilledButton(
                onPressed:
                    saving || newTotal == null
                        ? null
                        : () async {
                          setState(() {
                            saving = true;
                            error = null;
                          });
                          try {
                            await OrderExtrasService.setSpecialPrice(
                              orderId: order.id,
                              subtotal: f,
                              deliveryFee: d,
                              note: note.text,
                            );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(true);
                            }
                          } catch (e) {
                            setState(() {
                              saving = false;
                              error = tr(
                                e.toString().replaceFirst('Exception: ', ''),
                              );
                            });
                          }
                        },
                child: Text(tr(saving ? 'Saving…' : 'Give this price')),
              ),
            ],
          );
        },
      );
    },
  );
  if (done == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('Special price saved. The customer was notified.')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }
}

/// Special price, store offer and "deliver to someone else" details.
Widget orderPriceNotes(BuildContext context, Order order) {
  String tr(String text) => AppStrings.translate(context, text);
  final lines = <Widget>[];
  if (order.originalTotal != null) {
    lines.add(
      Text(
        AppStrings.format(
          context,
          '🎁 Special price: {new} (was {old})',
          values: {
            'new': Formatters.formatPrice(order.total),
            'old': Formatters.formatPrice(order.originalTotal!),
          },
        ),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
  if (order.discount > 0) {
    lines.add(
      Text(
        AppStrings.format(
          context,
          '🔥 Offer {title}: -{amount}',
          values: {
            'title': order.offerTitle ?? '',
            'amount': Formatters.formatPrice(order.discount),
          },
        ),
      ),
    );
  }
  if ((order.recipientName ?? '').isNotEmpty ||
      (order.recipientPhone ?? '').isNotEmpty) {
    lines.add(
      Text(
        '${tr('Deliver to')}: ${order.recipientName ?? ''} ${order.recipientPhone ?? ''}'
            .trim(),
      ),
    );
  }
  if (lines.isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines),
  );
}

/// After an order was cancelled because the store did not answer in time,
/// asks the store why (once per order).
class MissedOrderReasonPrompt extends StatefulWidget {
  final String restaurantId;
  const MissedOrderReasonPrompt({super.key, required this.restaurantId});

  @override
  State<MissedOrderReasonPrompt> createState() =>
      _MissedOrderReasonPromptState();
}

class _MissedOrderReasonPromptState extends State<MissedOrderReasonPrompt> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final _asked = <String>{};
  bool _showing = false;
  List<String> _waiting = [];

  @override
  void initState() {
    super.initState();
    _subscription = FirebaseFirestore.instance
        .collection('orders')
        .where('restaurantId', isEqualTo: widget.restaurantId)
        .where('cancelReason', isEqualTo: 'restaurant_no_response')
        .snapshots()
        .listen((snapshot) {
          final weekAgo = DateTime.now().subtract(const Duration(days: 7));
          _waiting =
              snapshot.docs
                  .where((doc) {
                    final data = doc.data();
                    final reasons = data['reasons'];
                    final answered =
                        reasons is Map && reasons['store_no_answer'] != null;
                    final created = data['createdAt'];
                    final recent =
                        created is Timestamp &&
                        created.toDate().isAfter(weekAgo);
                    return !answered && recent && !_asked.contains(doc.id);
                  })
                  .map((doc) => doc.id)
                  .toList();
          _askNext();
        }, onError: (_) {});
  }

  Future<void> _askNext() async {
    if (_showing || _waiting.isEmpty || !mounted) return;
    final orderId = _waiting.removeAt(0);
    _asked.add(orderId);
    _showing = true;
    final reason = await ReasonDialog.ask(
      context,
      title: 'You missed an order',
      message: AppStrings.format(
        context,
        'Order #{id} was cancelled because nobody answered within 5 minutes. Why could you not answer it?',
        values: {'id': orderId.substring(0, 8)},
      ),
      options: ReasonOptions.storeNoAnswer,
      allowSkip: false,
    );
    if (reason != null) {
      await ReasonDialog.save(orderId, 'store_no_answer', reason);
    }
    _showing = false;
    _askNext();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
