import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

class DeliveryFeeDisplayWidget extends StatelessWidget {
  final List<OrderItem> orderItems;
  final VoidCallback? onTap;

  const DeliveryFeeDisplayWidget({
    super.key,
    required this.orderItems,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (orderItems.isEmpty) {
      return const SizedBox.shrink();
    }

    final deliveryFeeSummary =
        DynamicDeliveryCalculationService.getDeliveryFeeSummary(orderItems);
    final totalDeliveryFee = deliveryFeeSummary['totalDeliveryFee'] as double;
    final isFreeDelivery = deliveryFeeSummary['isFreeDelivery'] as bool;
    final breakdown = deliveryFeeSummary['breakdown'] as Map<String, double>;
    final explanation = deliveryFeeSummary['explanation'] as String;
    final restaurantCount = deliveryFeeSummary['restaurantCount'] as int;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Icon(
                    Icons.local_shipping,
                    color:
                        isFreeDelivery
                            ? SnakoColors.mintTea
                            : SnakoColors.harissa,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Delivery Fee',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color:
                          isFreeDelivery
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Delivery fee amount
              Row(
                children: [
                  Text(
                    isFreeDelivery
                        ? 'FREE'
                        : Formatters.formatPrice(totalDeliveryFee),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color:
                          isFreeDelivery
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  if (restaurantCount > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: SnakoColors.harissa.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$restaurantCount restaurants',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),

              // Explanation
              if (explanation.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    explanation,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),

              // Breakdown for multiple restaurants
              if (breakdown.length > 1) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.translate(context, 'Breakdown:'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...breakdown.entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Row(
                            children: [
                              Text(
                                'Restaurant ${entry.key.substring(0, 8)}: ',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                Formatters.formatPrice(entry.value),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ],

              // Free delivery indicator
              if (isFreeDelivery)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: SnakoColors.mintTea.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 14,
                          color: SnakoColors.mintTea,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppStrings.translate(
                            context,
                            'Free delivery applied',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeliveryFeeBreakdownDialog extends StatelessWidget {
  final List<OrderItem> orderItems;

  const DeliveryFeeBreakdownDialog({super.key, required this.orderItems});

  @override
  Widget build(BuildContext context) {
    final deliveryFeeSummary =
        DynamicDeliveryCalculationService.getDeliveryFeeSummary(orderItems);
    final breakdown = deliveryFeeSummary['breakdown'] as Map<String, double>;
    final totalDeliveryFee = deliveryFeeSummary['totalDeliveryFee'] as double;
    final isFreeDelivery = deliveryFeeSummary['isFreeDelivery'] as bool;

    return AlertDialog(
      title: Text(AppStrings.translate(context, 'Delivery Fee Breakdown')),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isFreeDelivery) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SnakoColors.mintTea.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SnakoColors.mintTea.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: SnakoColors.mintTea),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.translate(
                          context,
                          'All items have free delivery!',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Item-by-item breakdown
              Text(
                AppStrings.translate(context, 'Delivery fees by item:'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),

              ...orderItems.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (item.quantity > 1)
                              Text(
                                AppStrings.format(
                                  context,
                                  'Qty: {quantity}',
                                  values: {'quantity': '${item.quantity}'},
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            item.deliveryFee == 0
                                ? 'FREE'
                                : Formatters.formatPrice(item.deliveryFee),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color:
                                  item.deliveryFee == 0
                                      ? Theme.of(context).colorScheme.onSurface
                                      : Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          if (item.quantity > 1 && item.deliveryFee > 0)
                            Text(
                              AppStrings.format(
                                context,
                                'Total: {amount}',
                                values: {
                                  'amount': Formatters.formatPrice(
                                    item.totalDeliveryFee,
                                  ),
                                },
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),

              const SizedBox(height: 16),

              // Total
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SnakoColors.harissa.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SnakoColors.harissa.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      AppStrings.translate(context, 'Total Delivery Fee:'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      Formatters.formatPrice(totalDeliveryFee),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.translate(context, 'Close')),
        ),
      ],
    );
  }
}
