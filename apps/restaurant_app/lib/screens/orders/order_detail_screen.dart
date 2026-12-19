import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_services/shared_services.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/order_provider.dart';
import 'assign_driver_screen.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/delivery_info.dart';
import '../../widgets/nearby_drivers_button.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  /// The order as it is now: the provider keeps it live, so the status, the
  /// driver and the buttons change as soon as the order does.
  Order? _order;

  @override
  Widget build(BuildContext context) {
    final orderId = ModalRoute.of(context)?.settings.arguments as String?;
    final orders = context.watch<OrderProvider>().orders;
    final match = orders.where((order) => order.id == orderId);
    _order = match.isEmpty ? null : match.first;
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

            // Customer Information - Enhanced
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SnakoColors.harissa.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SnakoColors.harissa.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.person, color: SnakoColors.harissa, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        AppStrings.translate(context, 'Customer Information'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: SnakoColors.harissa,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // The customer's score from stores and drivers (no comments).
                  RatingBadge(
                    role: RatingRole.customer,
                    targetId: _order!.customerId,
                    showTags: true,
                  ),
                  const SizedBox(height: 8),
                  _buildCustomerInfoRow(
                    'Name',
                    _order!.customerName ?? 'Not provided',
                    Icons.person_outline,
                  ),
                  _buildCustomerInfoRow(
                    'Phone',
                    _order!.customerPhone ?? 'Not provided',
                    Icons.phone,
                  ),
                  _buildCustomerInfoRow(
                    'Email',
                    _order!.customerEmail ?? 'Not provided',
                    Icons.email,
                  ),
                  const SizedBox(height: 12),
                  _buildCustomerInfoRow(
                    'Delivery Address',
                    _order!.deliveryAddress,
                    Icons.location_on,
                    isAddress: true,
                  ),
                  if (_order!.specialInstructions?.isNotEmpty == true) ...[
                    const SizedBox(height: 12),
                    _buildCustomerInfoRow(
                      'Special Instructions',
                      _order!.specialInstructions!,
                      Icons.note,
                      isAddress: true,
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Quick Actions (only while the order is live).
                  if (_order!.customerPhone != null &&
                      !isOrderFinished(_order!))
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed:
                                () => _callCustomer(_order!.customerPhone!),
                            icon: const Icon(Icons.phone, size: 18),
                            label: Text(
                              AppStrings.translate(context, 'Call Customer'),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SnakoColors.mintTea,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _driverButton()),
                      ],
                    ),
                  if (_order!.driverId == null &&
                      _order!.pendingDriverId == null &&
                      _isOpen(_order!.status)) ...[
                    const SizedBox(height: 10),
                    isGroupFollower(_order!)
                        ? const GroupFollowerNote()
                        : _order!.driverBroadcastAt == null
                        ? NearbyDriversButton(orderId: _order!.id)
                        : Text(
                          AppStrings.translate(
                            context,
                            'Sent to nearby drivers: the first to accept takes it.',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                  ],
                ],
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

            // Order Summary
            Text(
              AppStrings.translate(context, 'Order Summary'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            DeliveryInfoCard(order: _order!),
            // Finished: its history, the ratings given and what the
            // customer said (rate the driver and the customer here).
            if (isOrderFinished(_order!))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: OrderHistorySection(
                  order: _order!,
                  viewer: RatingRole.store,
                  targets: [
                    if (_order!.driverId != null)
                      RatingTarget(
                        RatingRole.driver,
                        AppStrings.translate(context, 'The driver'),
                      ),
                    RatingTarget(
                      RatingRole.customer,
                      _order!.customerName ?? '',
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSummaryRow('Subtotal', _order!.subtotal),
                    _buildSummaryRow('Delivery Fee', _order!.deliveryFee),
                    _buildSummaryRow('Tax', _order!.tax),
                    const Divider(),
                    _buildSummaryRow(
                      'Total',
                      _order!.totalAmount,
                      isTotal: true,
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

  Widget _buildCustomerInfoRow(
    String label,
    String value,
    IconData icon, {
    bool isAddress = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: SnakoColors.harissa),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(context, label),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isAddress ? 14 : 16,
                    fontWeight: isAddress ? FontWeight.w500 : FontWeight.w600,
                    color:
                        isAddress
                            ? Theme.of(context).colorScheme.primary
                            : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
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
                // Drinks the customer ticked.
                if (item.customizations.isNotEmpty)
                  Text(
                    '🥤 ${item.customizations.join(', ')}',
                    style: const TextStyle(
                      color: SnakoColors.harissa,
                      fontWeight: FontWeight.w600,
                    ),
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
      case OrderStatus.pending:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.check, color: SnakoColors.mintTea),
              onPressed: () => _acceptOrder(),
              tooltip: AppStrings.translate(context, 'Accept Order'),
            ),
            IconButton(
              icon: const Icon(Icons.cancel, color: SnakoColors.harissa),
              onPressed:
                  () => cancelOrderWithReason(
                    context,
                    orderId: _order!.id,
                    cancel:
                        () => context.read<OrderProvider>().cancelOrder(
                          _order!.id,
                        ),
                  ),
              tooltip: AppStrings.translate(context, 'Cancel Order'),
            ),
          ],
        );
      case OrderStatus.confirmed:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_order!.driverId == null)
              IconButton(
                icon: const Icon(Icons.person_add, color: SnakoColors.harissa),
                onPressed: () => _assignDriver(),
                tooltip: AppStrings.translate(context, 'Assign Driver'),
              ),
            IconButton(
              icon: const Icon(Icons.restaurant, color: SnakoColors.harissa),
              onPressed: () => _startPreparing(),
              tooltip: AppStrings.translate(context, 'Start Preparing'),
            ),
          ],
        );
      case OrderStatus.preparing:
        return IconButton(
          icon: const Icon(Icons.check_circle, color: SnakoColors.mintTea),
          onPressed: () => _markReady(),
          tooltip: AppStrings.translate(context, 'Mark Ready'),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _acceptOrder() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.acceptOrder(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere(
        (order) => order.id == _order!.id,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.translate(context, 'Order accepted')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _startPreparing() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.startPreparing(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere(
        (order) => order.id == _order!.id,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order preparation started'),
        ),
        backgroundColor: SnakoColors.harissa,
      ),
    );
  }

  void _markReady() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.markReady(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere(
        (order) => order.id == _order!.id,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.translate(context, 'Order marked as ready')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _cancelOrder() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Cancel Order')),
            content: Text(
              AppStrings.translate(
                context,
                'Are you sure you want to cancel this order?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'No')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  final orderProvider = context.read<OrderProvider>();
                  orderProvider.cancelOrder(_order!.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.translate(context, 'Order cancelled'),
                      ),
                      backgroundColor: SnakoColors.harissa,
                    ),
                  );
                },
                child: Text(
                  AppStrings.translate(context, 'Yes'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
    );
  }

  void _assignDriver() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AssignDriverScreen(orderId: _order!.id),
      ),
    );
  }

  static bool _isOpen(OrderStatus status) =>
      status == OrderStatus.pending ||
      status == OrderStatus.confirmed ||
      status == OrderStatus.preparing ||
      status == OrderStatus.ready;

  /// No driver yet: assign one (or wait for the one asked). A driver on the
  /// order: the pickup code to scan when they arrive, then their position.
  Widget _driverButton() {
    final order = _order!;
    final style = OutlinedButton.styleFrom(
      foregroundColor: SnakoColors.harissa,
      side: const BorderSide(color: SnakoColors.harissa),
      padding: const EdgeInsets.symmetric(vertical: 12),
    );
    if (order.driverId != null) {
      if (!_isOpen(order.status)) {
        return OutlinedButton.icon(
          onPressed: () => DriverTrackingScreen.open(context, order.id),
          icon: const Icon(Icons.delivery_dining, size: 18),
          label: Text(AppStrings.translate(context, 'Driver on the way')),
          style: style,
        );
      }
      return OutlinedButton.icon(
        onPressed:
            () => HandoverCodeSheet.show(
              context,
              orderId: order.id,
              stage: HandoverStage.pickup,
            ),
        icon: const Icon(Icons.qr_code_2, size: 18),
        label: Text(AppStrings.translate(context, 'Pickup code')),
        style: style,
      );
    }
    return OutlinedButton.icon(
      onPressed:
          _isOpen(order.status) && order.pendingDriverId == null
              ? _assignDriver
              : null,
      icon: const Icon(Icons.person_add, size: 18),
      label: Text(
        AppStrings.translate(
          context,
          order.pendingDriverId != null
              ? 'Waiting for the driver to accept'
              : 'Assign Driver',
        ),
        textAlign: TextAlign.center,
      ),
      style: style,
    );
  }

  Future<void> _callCustomer(String phoneNumber) async {
    // Keep digits and a leading + only.
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^d+]'), '');
    try {
      // Opened directly: asking Android first (canLaunchUrl) says no on
      // phones that hide the dialer from apps.
      final opened = await launchUrl(
        Uri(scheme: 'tel', path: cleanNumber),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {}
    // No dialer (tablet, browser): copy the number so it can be dialled.
    await Clipboard.setData(ClipboardData(text: cleanNumber));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.format(
            context,
            'Phone number copied: {phone}',
            values: {'phone': cleanNumber},
          ),
        ),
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
        return SnakoColors.mintTea;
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
        return Icons.local_shipping;
      case OrderStatus.pickedUp:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }
}
