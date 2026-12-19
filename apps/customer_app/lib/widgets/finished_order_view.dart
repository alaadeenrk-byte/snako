import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// A delivered or cancelled order seen by the customer: no map, no driver
/// buttons, no delivery code. Only what happened: the store, the receipt,
/// when each step happened and the ratings (rate or change them here).
class FinishedOrderView extends StatelessWidget {
  const FinishedOrderView({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    String tr(String s) => AppStrings.translate(context, s);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          order.restaurantName ?? '',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          AppStrings.format(
            context,
            'Order #{id}',
            values: {'id': order.id.substring(0, 8)},
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        OrderHistorySection(
          order: order,
          viewer: RatingRole.customer,
          targets: [
            RatingTarget(RatingRole.store, order.restaurantName ?? ''),
            if (order.driverId != null)
              RatingTarget(RatingRole.driver, tr('Your driver')),
          ],
        ),
        const SizedBox(height: 12),
        // The receipt.
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Receipt'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item.quantity}× '),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name),
                              if ((item.specialInstructions ?? '').isNotEmpty)
                                Text(
                                  item.specialInstructions!,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          Formatters.formatPrice(item.price * item.quantity),
                        ),
                      ],
                    ),
                  ),
                const Divider(),
                _row(context, tr('Subtotal'), order.subtotal),
                _row(context, tr('Delivery Fee'), order.deliveryFee),
                if (order.discount > 0)
                  _row(
                    context,
                    order.offerTitle ?? tr('Discount'),
                    -order.discount,
                  ),
                _row(context, tr('Total'), order.totalAmount, bold: true),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.deliveryAddress,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    double amount, {
    bool bold = false,
  }) {
    final style =
        bold
            ? const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)
            : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(Formatters.formatPrice(amount), style: style),
        ],
      ),
    );
  }
}
