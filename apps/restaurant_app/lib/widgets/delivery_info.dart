import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

String _t(BuildContext context, String text) =>
    AppStrings.translate(context, text);

/// Part of a multi-store cart, but not the first store: the driver chosen
/// by the first store picks this order up too.
bool isGroupFollower(Order order) =>
    order.isGroupDelivery && !order.deliveryLead;

/// Accepting such an order only confirms it (no driver to choose). Returns
/// true when [orderId] was a group follower and was handled here.
Future<bool> acceptGroupFollower(BuildContext context, String orderId) async {
  final ref = FirebaseFirestore.instance.collection('orders').doc(orderId);
  final snap = await ref.get();
  final data = snap.data();
  if (data == null ||
      data['deliveryGroupId'] == null ||
      data['deliveryLead'] != false) {
    return false;
  }
  if (data['status'] == 'pending') await ref.update({'status': 'confirmed'});
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            context,
            'Order accepted. It is part of a multi-store delivery: the driver of the first store picks it up here.',
          ),
        ),
      ),
    );
  }
  return true;
}

/// Shown instead of the driver buttons on a group follower.
class GroupFollowerNote extends StatelessWidget {
  const GroupFollowerNote({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.alt_route, color: SnakoColors.semoule),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          _t(
            context,
            'Multi-store delivery: one driver, chosen by the first store, picks up here too.',
          ),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

/// Delivery fee, road distance and time, all set by Snako (read-only).
class DeliveryInfoCard extends StatelessWidget {
  const DeliveryInfoCard({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final eta = order.etaMinutesNow;
    final lines = <String>[
      if (order.distanceKm != null)
        '${order.distanceKm!.toStringAsFixed(1)} ${_t(context, 'km by road')}',
      if (order.prepMinutes != null)
        '${_t(context, 'Preparation')} ~${order.prepMinutes} min',
      if (eta != null &&
          order.status != OrderStatus.delivered &&
          order.status != OrderStatus.cancelled)
        '${_t(context, 'Delivery in')} ~$eta min',
    ];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.route, color: SnakoColors.mintTea),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t(context, 'Delivery set automatically by Snako'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  Formatters.formatPrice(order.deliveryFee),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(lines.join(' · ')),
            ],
            if (order.isGroupDelivery) ...[
              const SizedBox(height: 4),
              Text(
                order.deliveryLead
                    ? AppStrings.format(
                      context,
                      'Multi-store delivery ({count} stores): your order carries the delivery fee and you choose the driver.',
                      values: {'count': '${order.deliveryGroupStores.length}'},
                    )
                    : _t(
                      context,
                      'Multi-store delivery: the delivery fee is on the first store\'s order.',
                    ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
