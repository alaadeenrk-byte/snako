import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/order_provider.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orderId = ModalRoute.of(context)?.settings.arguments as String?;
    if (orderId != null) {
      final orderProvider = context.read<OrderProvider>();
      _order = orderProvider.myOrders.firstWhere(
        (order) => order.id == orderId,
        orElse:
            () => orderProvider.availableOrders.firstWhere(
              (order) => order.id == orderId,
              orElse: () => throw Exception('Order not found'),
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_order == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppStrings.translate(context, 'Order Details')),
        ),
        body: Center(
          child: Text(AppStrings.translate(context, 'Order not found')),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppStrings.format(
            context,
            'Order #{id}',
            values: {'id': _order!.id.substring(0, 8)},
          ),
        ),
        actions: [_buildStatusActions()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _getStatusIcon(_order!.status),
                      color: _getStatusColor(_order!.status),
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.translate(
                              context,
                              Formatters.formatOrderStatus(_order!.status.name),
                            ),
                            style: Theme.of(
                              context,
                            ).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _getStatusColor(_order!.status),
                            ),
                          ),
                          Text(
                            AppStrings.format(
                              context,
                              'Order placed {time}',
                              values: {
                                'time': AppStrings.relativeTime(
                                  context,
                                  _order!.createdAt,
                                ),
                              },
                            ),
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Restaurant Information
            Text(
              AppStrings.translate(context, 'Restaurant Information'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildInfoRow(
                      'Restaurant',
                      _order!.restaurantName ?? 'N/A',
                    ),
                    _buildInfoRow('Phone', _order!.restaurantPhone ?? 'N/A'),
                    _buildInfoRow(
                      'Address',
                      _order!.restaurantAddress ?? 'N/A',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Customer Information
            Text(
              AppStrings.translate(context, 'Customer Information'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            // The customer's score from stores and drivers (no comments).
            RatingBadge(
              role: RatingRole.customer,
              targetId: _order!.customerId,
              showTags: true,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildInfoRow('Name', _order!.customerName ?? 'N/A'),
                    _buildInfoRow('Phone', _order!.customerPhone ?? 'N/A'),
                    _buildInfoRow('Address', _order!.deliveryAddress),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Order Items
            Text(
              AppStrings.translate(context, 'Order Items'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children:
                      _order!.items
                          .map((item) => _buildOrderItem(item))
                          .toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Finished: its history and the ratings given (rate the store
            // and the customer here).
            if (isOrderFinished(_order!))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OrderHistorySection(
                  order: _order!,
                  viewer: RatingRole.driver,
                  targets: [
                    RatingTarget(
                      RatingRole.store,
                      _order!.restaurantName ?? '',
                    ),
                    RatingTarget(
                      RatingRole.customer,
                      _order!.customerName ?? '',
                    ),
                  ],
                ),
              ),

            // Order Summary
            Text(
              AppStrings.translate(context, 'Order Summary'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSummaryRow('Subtotal', _order!.subtotal),
                    _buildSummaryRow('Delivery Fee', _order!.deliveryFee),
                    // Set by Snako from the road distance: what you earn.
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        [
                          '${AppStrings.translate(context, 'You earn')} ${Formatters.formatPrice(_order!.driverEarning ?? _order!.deliveryFee)}',
                          if (_order!.distanceKm != null)
                            '${_order!.distanceKm!.toStringAsFixed(1)} ${AppStrings.translate(context, 'km by road')}',
                          if (_order!.etaMinutesNow != null &&
                              _order!.status != OrderStatus.delivered)
                            '~${_order!.etaMinutesNow} min',
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (_order!.isGroupDelivery)
                      Text(
                        AppStrings.format(
                          context,
                          'Multi-store pickup: {count} stores, one trip to the customer.',
                          values: {
                            'count': '${_order!.deliveryGroupStores.length}',
                          },
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    _buildSummaryRow('Tax', _order!.tax),
                    const Divider(),
                    _buildSummaryRow(
                      'Total',
                      _order!.totalAmount,
                      isTotal: true,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          _order!.paymentMethod == PaymentMethod.cash
                              ? Icons.payments_outlined
                              : Icons.credit_card,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _order!.paymentMethod == PaymentMethod.cash
                                ? AppStrings.format(
                                  context,
                                  'Cash on delivery: collect {amount}',
                                  values: {
                                    'amount': Formatters.formatPrice(
                                      _order!.totalAmount,
                                    ),
                                  },
                                )
                                : AppStrings.translate(
                                  context,
                                  'Paid by card: nothing to collect',
                                ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Special Instructions
            if (_order!.specialInstructions?.isNotEmpty == true) ...[
              Text(
                AppStrings.translate(context, 'Special Instructions'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_order!.specialInstructions ?? ''),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '${AppStrings.translate(context, label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                if (item.specialInstructions?.isNotEmpty == true)
                  Text(
                    item.specialInstructions ?? '',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
              ],
            ),
          ),
          Text('${item.quantity}x'),
          const SizedBox(width: 16),
          Text(
            Formatters.formatPrice(item.price * item.quantity),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppStrings.translate(context, label),
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          Text(
            Formatters.formatPrice(amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: isTotal ? 16 : 14,
              color: isTotal ? Theme.of(context).colorScheme.onSurface : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusActions() {
    switch (_order!.status) {
      case OrderStatus.ready:
        return ElevatedButton(
          onPressed: () => _pickupOrder(),
          style: ElevatedButton.styleFrom(
            backgroundColor: SnakoColors.harissa,
            foregroundColor: Colors.white,
          ),
          child: Text(AppStrings.translate(context, 'Pickup Order')),
        );
      case OrderStatus.pickedup:
        return ElevatedButton(
          onPressed: () => _deliverOrder(),
          style: ElevatedButton.styleFrom(
            backgroundColor: SnakoColors.mintTea,
            foregroundColor: Colors.white,
          ),
          child: Text(AppStrings.translate(context, 'Mark Delivered')),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _pickupOrder() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.pickupOrder(_order!.id);
    setState(() {
      _order = orderProvider.myOrders.firstWhere(
        (order) => order.id == _order!.id,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order picked up successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _deliverOrder() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.deliverOrder(_order!.id);
    setState(() {
      _order = orderProvider.myOrders.firstWhere(
        (order) => order.id == _order!.id,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order delivered successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return SnakoColors.harissa;
      case OrderStatus.confirmed:
        return SnakoColors.harissa;
      case OrderStatus.preparing:
        return SnakoColors.harissa;
      case OrderStatus.ready:
        return SnakoColors.mintTea;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return SnakoColors.mintTea;
      case OrderStatus.delivered:
        return SnakoColors.mintTea;
      case OrderStatus.cancelled:
        return SnakoColors.harissa;
    }
  }

  IconData _getStatusIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.pending;
      case OrderStatus.confirmed:
        return Icons.check_circle_outline;
      case OrderStatus.preparing:
        return Icons.restaurant;
      case OrderStatus.ready:
        return Icons.check_circle;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }
}
