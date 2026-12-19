import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/delivery_info.dart';
import '../../widgets/nearby_drivers_button.dart';

class SimplifiedOrderManagement extends StatefulWidget {
  const SimplifiedOrderManagement({super.key});

  @override
  State<SimplifiedOrderManagement> createState() =>
      _SimplifiedOrderManagementState();
}

class _SimplifiedOrderManagementState extends State<SimplifiedOrderManagement> {
  bool _isSelectionMode = false;
  Set<String> _selectedOrders = {};

  String _tr(String text) => AppStrings.translate(context, text);

  String _orderReference(String id) => AppStrings.format(
    context,
    'Order #{id}',
    values: {'id': id.substring(0, 8)},
  );

  String _statusLabel(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
      case OrderStatus.pickedUp:
        return 'Picked Up';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
      default:
        return status.name;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _loadOrders({bool force = false}) {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      context.read<OrderProvider>().loadRestaurantOrders(
        authProvider.user!.id,
        force: force,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isSelectionMode
              ? AppStrings.format(
                context,
                '{count} selected',
                values: {'count': _selectedOrders.length.toString()},
              )
              : _tr('Customer Orders'),
        ),
        centerTitle: true,
        actions: [
          if (_isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed:
                  _selectedOrders.isNotEmpty ? _showBulkDeleteDialog : null,
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _exitSelectionMode,
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _enterSelectionMode,
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _loadOrders(force: true),
            ),
          ],
        ],
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (orderProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: SnakoColors.harissa,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _tr('Error loading orders'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orderProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    text: _tr('Retry'),
                    onPressed: () => _loadOrders(force: true),
                  ),
                ],
              ),
            );
          }

          // Show ALL orders - unassigned (rejected) orders first, then active assigned orders
          final allOrders = orderProvider.orders;
          print('📋 UI: Total orders in provider: ${allOrders.length}');

          // Live orders only: delivered and cancelled ones go to the
          // finished list below (no calls, codes or driver buttons).
          final unassignedOrders =
              allOrders
                  .where((o) => o.driverId == null && !isOrderFinished(o))
                  .toList();
          print('📋 UI: Unassigned orders: ${unassignedOrders.length}');

          final assignedActiveOrders =
              allOrders
                  .where(
                    (o) =>
                        // Orders on the way stay listed so the store can
                        // follow the driver to the customer.
                        o.driverId != null &&
                        o.status != OrderStatus.delivered &&
                        o.status != OrderStatus.cancelled,
                  )
                  .toList();

          // Combine: unassigned first (rejected orders), then assigned active orders
          final activeOrders = <Order>[
            ...unassignedOrders,
            ...assignedActiveOrders,
          ];
          // The order opened from a phone notification is always listed.
          final highlightedId = NotificationTapRouter.highlightedOrderId.value;
          if (highlightedId != null &&
              !activeOrders.any((o) => o.id == highlightedId)) {
            activeOrders.addAll(
              allOrders.where(
                (o) => o.id == highlightedId && !isOrderFinished(o),
              ),
            );
          }
          print('📋 UI: Active orders to display: ${activeOrders.length}');

          // Finished in the last 48 hours (delivered: rate the driver and
          // the customer; cancelled: what happened). Tap for the history.
          final since = DateTime.now().subtract(const Duration(hours: 48));
          final toRate =
              allOrders
                  .where(
                    (o) => isOrderFinished(o) && o.updatedAt.isAfter(since),
                  )
                  .toList()
                ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

          if (activeOrders.isEmpty && toRate.isEmpty) {
            return Center(
              child: EmptyStateWidget(
                title: _tr('No Active Orders'),
                message: _tr(
                  'Active orders (pending, confirmed, preparing, ready) will appear here',
                ),
                icon: Icons.shopping_bag_outlined,
              ),
            );
          }

          // Sort orders by latest first
          final sortedOrders = NotificationTapRouter.highlightedFirst(
            List<Order>.from(activeOrders)
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
            highlightedId,
            (order) => order.id,
          );

          return RefreshIndicator(
            onRefresh: () async {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                // Force refresh by calling loadRestaurantOrders again
                context.read<OrderProvider>().refreshOrders(
                  authProvider.user!.id,
                );
                await Future.delayed(const Duration(milliseconds: 1000));
              }
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount:
                  sortedOrders.length +
                  (toRate.isEmpty ? 0 : toRate.length + 1),
              itemBuilder: (context, index) {
                if (index >= sortedOrders.length) {
                  final i = index - sortedOrders.length;
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                      child: Text(
                        _tr('Finished orders'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    );
                  }
                  final o = toRate[i - 1];
                  final delivered = o.status == OrderStatus.delivered;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap:
                          () => Navigator.of(
                            context,
                          ).pushNamed('/order-detail', arguments: o.id),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(
                              delivered ? Icons.check_circle : Icons.cancel,
                              color:
                                  delivered
                                      ? SnakoColors.mintTea
                                      : SnakoColors.harissa,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '#' +
                                    o.id.substring(0, 8) +
                                    ' · ' +
                                    (o.customerName ?? ''),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (!delivered)
                              Text(
                                _tr('Cancelled'),
                                style: const TextStyle(fontSize: 12),
                              )
                            else
                              RateOrderButton(
                                order: o,
                                from: RatingRole.store,
                                targets: [
                                  if (o.driverId != null)
                                    RatingTarget(
                                      RatingRole.driver,
                                      _tr('The driver'),
                                    ),
                                  RatingTarget(
                                    RatingRole.customer,
                                    o.customerName ?? '',
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }
                final order = sortedOrders[index];
                return TapHighlight(
                  id: order.id,
                  highlighted: NotificationTapRouter.highlightedOrderId,
                  child: _buildOrderCard(order),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    final isSelected = _selectedOrders.contains(order.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isSelected ? SnakoColors.harissa.withOpacity(0.1) : null,
      child: InkWell(
        onTap:
            _isSelectionMode
                ? () => _toggleOrderSelection(order.id)
                : () => _showOrderDetails(order),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Selection indicator and delete button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_isSelectionMode)
                    Checkbox(
                      value: isSelected,
                      onChanged: (value) => _toggleOrderSelection(order.id),
                    )
                  else
                    const SizedBox(width: 24), // Spacer for alignment

                  if (!_isSelectionMode)
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'delete') {
                          // Asks why, then cancels.
                          cancelOrderWithReason(
                            context,
                            orderId: order.id,
                            cancel: () => _deleteOrder(order),
                          );
                        }
                        if (value == 'special') {
                          showSpecialPriceDialog(context, order);
                        }
                      },
                      itemBuilder:
                          (context) => [
                            if (const {
                              OrderStatus.pending,
                              OrderStatus.confirmed,
                              OrderStatus.preparing,
                              OrderStatus.ready,
                            }.contains(order.status))
                              PopupMenuItem(
                                value: 'special',
                                child: Row(
                                  children: [
                                    const Icon(Icons.card_giftcard),
                                    const SizedBox(width: 8),
                                    Text(
                                      _tr('Special price for this customer'),
                                    ),
                                  ],
                                ),
                              ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete,
                                    color: SnakoColors.harissa,
                                  ),
                                  SizedBox(width: 8),
                                  Text(_tr('Cancel order')),
                                ],
                              ),
                            ),
                          ],
                    ),
                ],
              ),
              // Order Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order #${order.id.substring(0, 8)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildStatusChip(order.status),
                ],
              ),
              const SizedBox(height: 12),
              orderPriceNotes(context, order),

              // Customer Info
              Row(
                children: [
                  const Icon(Icons.person, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    order.customerName ?? 'Unknown',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.phone, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(order.customerPhone ?? 'N/A'),
                ],
              ),
              const SizedBox(height: 8),

              // Order Summary
              Text(
                '${order.items.length} item(s) - ${Formatters.formatPrice(order.total)}',
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    order.paymentMethod == PaymentMethod.cash
                        ? Icons.payments_outlined
                        : Icons.credit_card,
                    size: 16,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    order.paymentMethod == PaymentMethod.cash
                        ? _tr('Cash on delivery')
                        : _tr('Paid by card'),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Delivery Address
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.deliveryAddress,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Assigned, waiting for the driver to accept
              if (order.driverId == null && order.pendingDriverId != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.semoule.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SnakoColors.semoule),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.hourglass_top,
                        color: SnakoColors.semoule,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppStrings.translate(
                            context,
                            'Waiting for the driver to accept',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              // Show warning if order is unassigned and needs a driver
              else if (order.driverId == null &&
                  order.driverBroadcastAt == null &&
                  (order.status == OrderStatus.confirmed ||
                      order.status == OrderStatus.preparing ||
                      order.status == OrderStatus.ready))
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SnakoColors.harissa, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning,
                        color: SnakoColors.harissa,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _tr('No driver assigned - needs reassignment'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Driver on the order: show the pickup code and follow them live.
              if (order.driverId != null &&
                  (order.status == OrderStatus.confirmed ||
                      order.status == OrderStatus.preparing ||
                      order.status == OrderStatus.ready ||
                      order.status == OrderStatus.pickedUp))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      if (order.status != OrderStatus.pickedUp) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.qr_code_2),
                            label: Text(_tr('Pickup code')),
                            onPressed: () async {
                              final confirmed = await HandoverCodeSheet.show(
                                context,
                                orderId: order.id,
                                stage: HandoverStage.pickup,
                              );
                              if (confirmed && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(_tr('Order picked up')),
                                    backgroundColor: SnakoColors.mintTea,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.location_searching),
                          label: Text(_tr('Track driver')),
                          onPressed:
                              () =>
                                  DriverTrackingScreen.open(context, order.id),
                        ),
                      ),
                    ],
                  ),
                ),

              // No favourite driver: offer it to every driver nearby.
              if (order.driverId == null &&
                  order.pendingDriverId == null &&
                  const [
                    OrderStatus.pending,
                    OrderStatus.confirmed,
                    OrderStatus.preparing,
                    OrderStatus.ready,
                  ].contains(order.status))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child:
                      isGroupFollower(order)
                          ? const GroupFollowerNote()
                          : order.driverBroadcastAt == null
                          ? NearbyDriversButton(orderId: order.id)
                          : Row(
                            children: [
                              const Icon(
                                Icons.campaign_outlined,
                                color: SnakoColors.semoule,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _tr(
                                    'Sent to nearby drivers: the first to accept takes it.',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    () => NearbyDriversButton.send(
                                      context,
                                      order.id,
                                    ),
                                child: Text(_tr('Send again')),
                              ),
                            ],
                          ),
                ),

              // Action Button
              if (order.status == OrderStatus.pending)
                CustomButton(
                  text: _tr('Assign to Driver'),
                  onPressed: () => _assignDriverToOrder(order),
                  backgroundColor: SnakoColors.mintTea,
                  isFullWidth: true,
                )
              else if (order.driverId == null &&
                  (order.status == OrderStatus.confirmed ||
                      order.status == OrderStatus.preparing ||
                      order.status == OrderStatus.ready))
                CustomButton(
                  text:
                      order.pendingDriverId != null
                          ? _tr('Assign a different driver')
                          : _tr('Assign Driver (Reassign)'),
                  onPressed: () => _assignDriverToOrder(order),
                  backgroundColor: SnakoColors.harissa,
                  isFullWidth: true,
                )
              // Kitchen progress, shown to the driver and the customer live.
              else if (order.status == OrderStatus.confirmed)
                CustomButton(
                  text: _tr('Start preparing'),
                  onPressed:
                      () => _setOrderStatus(order, OrderStatus.preparing),
                  backgroundColor: SnakoColors.mintTea,
                  isFullWidth: true,
                )
              else if (order.status == OrderStatus.preparing)
                CustomButton(
                  text: _tr('Ready for pickup'),
                  onPressed: () => _setOrderStatus(order, OrderStatus.ready),
                  backgroundColor: SnakoColors.mintTea,
                  isFullWidth: true,
                )
              else if (order.status == OrderStatus.ready)
                CustomButton(
                  text: _tr('Mark as Picked Up'),
                  onPressed: () => _markOrderPickedUp(order),
                  backgroundColor: SnakoColors.harissa,
                  isFullWidth: true,
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    AppStrings.format(
                      context,
                      'Status: {status}',
                      values: {'status': _tr(_statusLabel(order.status))},
                    ),
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(OrderStatus status) {
    Color color;
    String label;

    switch (status) {
      case OrderStatus.pending:
        color = SnakoColors.harissa;
        label = 'Pending';
        break;
      case OrderStatus.confirmed:
        color = SnakoColors.harissa;
        label = 'Confirmed';
        break;
      case OrderStatus.preparing:
        color = SnakoColors.harissa;
        label = 'Preparing';
        break;
      case OrderStatus.ready:
        color = SnakoColors.mintTea;
        label = 'Ready';
        break;
      case OrderStatus.pickedUp:
        color = Theme.of(context).colorScheme.onSurface;
        label = 'Picked Up';
        break;
      case OrderStatus.delivered:
        color = SnakoColors.mintTea;
        label = 'Delivered';
        break;
      case OrderStatus.cancelled:
        color = SnakoColors.harissa;
        label = 'Cancelled';
        break;
      default:
        color = Colors.grey;
        label = status.toString().split('.').last;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        _tr(label),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showOrderDetails(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_orderReference(order.id)),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow(
                    'Customer',
                    order.customerName ?? _tr('Unknown Customer'),
                  ),
                  _buildDetailRow('Phone', order.customerPhone ?? 'N/A'),
                  _buildDetailRow('Email', order.customerEmail ?? 'N/A'),
                  _buildDetailRow('Address', order.deliveryAddress),
                  _buildDetailRow('Status', _tr(_statusLabel(order.status))),
                  if (order.driverId != null)
                    _buildDetailRow('Driver Assigned', _tr('Yes')),
                  _buildDetailRow('Total', Formatters.formatPrice(order.total)),
                  const SizedBox(height: 16),
                  Text(
                    _tr('Order Items:'),
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ${item.name} x${item.quantity} - ${Formatters.formatPrice(item.price)}',
                          ),
                          // Drinks the customer ticked.
                          if (item.customizations.isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 14,
                              ),
                              child: Text(
                                '🥤 ${item.customizations.join(', ')}',
                                style: const TextStyle(
                                  color: SnakoColors.harissa,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          // What the customer asked for on this dish.
                          if ((item.specialInstructions ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 14,
                              ),
                              child: Text(
                                '📝 ${item.specialInstructions}',
                                style: const TextStyle(
                                  color: SnakoColors.harissa,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Close')),
              ),
              if (order.status == OrderStatus.pending)
                CustomButton(
                  text: _tr('Find & Assign Driver'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    _assignDriverToOrder(order);
                  },
                  backgroundColor: SnakoColors.mintTea,
                ),
            ],
          ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '${_tr(label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _assignDriverToOrder(Order order) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text(_tr('Finding nearest available driver...')),
              ],
            ),
          ),
    );

    try {
      // Get restaurant location
      GeoPoint? restaurantLocation;
      try {
        final restaurantDoc =
            await FirebaseFirestore.instance
                .collection('restaurants')
                .doc(order.restaurantId)
                .get();

        if (restaurantDoc.exists) {
          final restaurantData = restaurantDoc.data();
          restaurantLocation = restaurantData?['location'] as GeoPoint?;
          print(
            '[AssignDriver] Restaurant location: ${restaurantLocation?.latitude}, ${restaurantLocation?.longitude}',
          );
        } else {
          print(
            '[AssignDriver] WARNING: Restaurant document not found: ${order.restaurantId}',
          );
        }
      } catch (e) {
        print('[AssignDriver] Error fetching restaurant location: $e');
      }

      if (restaurantLocation == null) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(
                context,
                'Error: Restaurant location not found. Please check restaurant settings.',
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
        return;
      }

      print(
        '[AssignDriver] Fetching available drivers with location sharing enabled...',
      );

      // Find available drivers (only those with location sharing enabled)
      final orderProvider = context.read<OrderProvider>();
      final drivers = await orderProvider.getAvailableDrivers();

      print(
        '[AssignDriver] Found ${drivers.length} drivers with location sharing enabled',
      );

      Navigator.of(context).pop(); // Close loading dialog

      if (drivers.isEmpty) {
        _showNoDriversDialog();
        return;
      }

      // Calculate distances and sort drivers by distance (closest first)
      // ONLY use drivers with valid recent real-time locations
      final driversWithDistance = <MapEntry<Driver, double>>[];

      print(
        '[DistanceCalc] Restaurant location: ${restaurantLocation?.latitude}, ${restaurantLocation?.longitude}',
      );

      if (restaurantLocation == null) {
        print(
          '[DistanceCalc] WARNING: ERROR: Restaurant location is NULL! Cannot calculate distances.',
        );
        // Show all drivers without distance
        for (final driver in drivers) {
          driversWithDistance.add(MapEntry(driver, 999999.0));
        }
      } else {
        for (final driver in drivers) {
          // CRITICAL: Only calculate distance if driver has a currentLocation
          // This means they have a recent real-time location from driver_locations
          if (driver.currentLocation != null) {
            final driverLat = driver.currentLocation!.latitude;
            final driverLng = driver.currentLocation!.longitude;

            // (0, 0) means the driver has no real fix yet.
            if (driverLat == 0.0 && driverLng == 0.0) {
              driversWithDistance.add(MapEntry(driver, 999999.0));
              continue;
            }

            print(
              '[DistanceCalc] Driver ${driver.name} (${driver.id.substring(0, 8)}): $driverLat, $driverLng',
            );

            final distance =
                Geolocator.distanceBetween(
                  restaurantLocation.latitude,
                  restaurantLocation.longitude,
                  driverLat,
                  driverLng,
                ) /
                1000; // Convert to kilometers

            print('[DistanceCalc] Distance: ${distance.toStringAsFixed(2)} km');

            // CRITICAL: If distance is more than 30km, reject it for local delivery
            if (distance > 30) {
              print(
                '[DistanceCalc] ERROR: REJECTING: Distance ${distance.toStringAsFixed(2)} km is too large for local delivery!',
              );
              print(
                '[DistanceCalc]   Restaurant: ${restaurantLocation.latitude}, ${restaurantLocation.longitude}',
              );
              print('[DistanceCalc]   Driver: $driverLat, $driverLng');
              print(
                '[DistanceCalc]   Local delivery drivers should be within 30km.',
              );
              print(
                '[DistanceCalc]   This location is likely incorrect or driver is too far away.',
              );
              // Don't add this driver with distance - mark as unavailable
              driversWithDistance.add(MapEntry(driver, 999999.0));
              continue;
            }

            print(
              '[DistanceCalc]  Valid distance: ${distance.toStringAsFixed(2)} km',
            );
            driversWithDistance.add(MapEntry(driver, distance));
          } else {
            print(
              '[DistanceCalc] Driver ${driver.name}: No real-time location available (driver needs to enable location tracking)',
            );
            // If no location data, assign a very large distance so they appear last
            driversWithDistance.add(MapEntry(driver, 999999.0));
          }
        }
      }

      // Sort by distance (closest first)
      driversWithDistance.sort((a, b) => a.value.compareTo(b.value));

      // Extract sorted drivers
      final sortedDrivers = driversWithDistance.map((e) => e.key).toList();
      final distances = driversWithDistance.map((e) => e.value).toList();

      // Show driver selection dialog with sorted drivers and distances
      _showDriverSelectionDialog(
        order,
        sortedDrivers,
        distances,
        restaurantLocation,
      );
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error finding drivers: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _showNoDriversDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('No Available Drivers')),
            content: Text(
              _tr(
                'There are currently no active drivers available. Please try again later.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('OK')),
              ),
            ],
          ),
    );
  }

  void _showDriverSelectionDialog(
    Order order,
    List<Driver> drivers,
    List<double> distances,
    GeoPoint? restaurantLocation,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => DraggableScrollableSheet(
            initialChildSize: 0.8,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder:
                (context, scrollController) => Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Handle bar
                      Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      // Header
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_shipping,
                              color: SnakoColors.harissa,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Available Drivers',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      // Driver list with proper constraints
                      Flexible(
                        child:
                            drivers.isEmpty
                                ? const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.person_off,
                                        size: 64,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 16),
                                      Text(
                                        'No drivers available',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'All drivers are currently busy or offline',
                                        style: TextStyle(color: Colors.grey),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                )
                                : ListView.builder(
                                  controller: scrollController,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: drivers.length,
                                  itemBuilder: (context, index) {
                                    final driver = drivers[index];
                                    final distance =
                                        index < distances.length
                                            ? distances[index]
                                            : null;
                                    final isClosest =
                                        index == 0 &&
                                        distance != null &&
                                        distance < 999999.0;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                        color:
                                            isClosest
                                                ? SnakoColors.mintTea
                                                    .withOpacity(0.05)
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(12),
                                        border:
                                            isClosest
                                                ? Border.all(
                                                  color: SnakoColors.mintTea,
                                                  width: 2,
                                                )
                                                : null,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.grey.withOpacity(0.1),
                                            spreadRadius: 1,
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: ListTile(
                                        contentPadding: const EdgeInsets.all(
                                          16,
                                        ),
                                        leading: Stack(
                                          children: [
                                            CircleAvatar(
                                              radius: 24,
                                              backgroundColor: SnakoColors
                                                  .mintTea
                                                  .withOpacity(0.1),
                                              child:
                                                  driver.profileImageUrl != null
                                                      ? ClipOval(
                                                        child: Image.network(
                                                          driver
                                                              .profileImageUrl!,
                                                          width: 48,
                                                          height: 48,
                                                          fit: BoxFit.cover,
                                                        ),
                                                      )
                                                      : const Icon(
                                                        Icons.person,
                                                        color:
                                                            SnakoColors.mintTea,
                                                        size: 24,
                                                      ),
                                            ),
                                            if (isClosest)
                                              Positioned(
                                                right: 0,
                                                bottom: 0,
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    4,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                        color:
                                                            SnakoColors.mintTea,
                                                        shape: BoxShape.circle,
                                                      ),
                                                  child: const Icon(
                                                    Icons.star,
                                                    color: Colors.white,
                                                    size: 16,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        title: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                driver.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                            if (isClosest)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: SnakoColors.mintTea,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Text(
                                                  'CLOSEST',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const SizedBox(height: 4),
                                            Text(
                                              driver.phone,
                                              style: TextStyle(
                                                color: Colors.grey[600],
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              AppStrings.format(
                                                context,
                                                'Vehicle: {vehicle}',
                                                values: {
                                                  'vehicle':
                                                      '${driver.vehicleType}',
                                                },
                                              ),
                                              style: TextStyle(
                                                color: Colors.grey[600],
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                        trailing: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                isClosest
                                                    ? SnakoColors.mintTea
                                                    : SnakoColors.harissa,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            _tr(
                                              isClosest ? 'Assign' : 'Select',
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          _confirmDriverAssignment(
                                            order,
                                            driver,
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ],
                  ),
                ),
          ),
    );
  }

  void _confirmDriverAssignment(Order order, Driver driver) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Assign Driver')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.format(
                    context,
                    'Assign {name} to this order?',
                    values: {'name': driver.name},
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _tr('Driver will receive:'),
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(_tr('• Order details')),
                      Text(_tr('• Restaurant address')),
                      Text(_tr('• Customer address')),
                      Text(_tr('• Navigation instructions')),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              CustomButton(
                text: _tr('Assign Driver'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _executeDriverAssignment(order, driver);
                },
                backgroundColor: SnakoColors.mintTea,
              ),
            ],
          ),
    );
  }

  void _executeDriverAssignment(Order order, Driver driver) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final authProvider = context.read<AuthProvider>();

      print('=== DRIVER ASSIGNMENT DEBUG ===');
      print('Order ID: ${order.id}');
      print('Driver ID: ${driver.id}');
      print('Driver Name: ${driver.name}');
      print('Order Status Before: ${order.status.name}');
      print('Order DriverId Before: ${order.driverId}');

      // Assign driver to order (this also updates the status to confirmed)
      await orderProvider.assignDriverToOrder(order.id, driver.id);

      print('Driver assignment completed successfully');

      // Wait a moment and then verify the order was actually updated
      await Future.delayed(Duration(seconds: 1));
      // Find the updated order from the local list
      final updatedOrder = orderProvider.orders.firstWhere(
        (o) => o.id == order.id,
        orElse: () => order,
      );
      print('VERIFICATION: Order ${order.id} after assignment:');
      print('  - Driver ID: ${updatedOrder.driverId}');
      print('  - Status: ${updatedOrder.status.name}');
      print('  - Updated At: ${updatedOrder.updatedAt}');
      print('===============================');

      // Earnings are not recorded here: the driver has not even accepted yet,
      // and earnings collections are server-write-only (firestore.rules).
      if (orderProvider.error != null) {
        throw Exception(orderProvider.error);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Sent to {name}. Waiting for them to accept.',
              values: {'name': driver.name},
            ),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );

      // Refresh orders
      _loadOrders();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error assigning driver: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _markOrderPickedUp(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Mark Order Picked Up')),
            content: Text(
              AppStrings.format(
                context,
                'Confirm that Order #{id} has been picked up by the driver?',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              CustomButton(
                text: _tr('Mark Picked Up'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _executeMarkPickedUp(order);
                },
                backgroundColor: SnakoColors.harissa,
              ),
            ],
          ),
    );
  }

  void _executeMarkPickedUp(Order order) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      await orderProvider.updateOrderStatus(order.id, OrderStatus.pickedUp);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('Order marked as picked up')),
          backgroundColor: SnakoColors.mintTea,
        ),
      );

      // Refresh orders
      _loadOrders();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error updating order: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _enterSelectionMode() {
    setState(() {
      _isSelectionMode = true;
      _selectedOrders.clear();
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedOrders.clear();
    });
  }

  void _toggleOrderSelection(String orderId) {
    setState(() {
      if (_selectedOrders.contains(orderId)) {
        _selectedOrders.remove(orderId);
      } else {
        _selectedOrders.add(orderId);
      }
    });
  }

  void _showDeleteOrderDialog(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Cancel order')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _tr(
                    'Cancel this order? The customer and driver will see it as cancelled.',
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: SnakoColors.harissa.withValues(alpha: 0.2)!,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_orderReference(order.id)),
                      Text(
                        AppStrings.format(
                          context,
                          'Customer: {name}',
                          values: {
                            'name':
                                order.customerName ?? _tr('Unknown Customer'),
                          },
                        ),
                      ),
                      Text(
                        AppStrings.format(
                          context,
                          'Total: {amount}',
                          values: {
                            'amount': Formatters.formatPrice(order.total),
                          },
                        ),
                      ),
                      Text(
                        AppStrings.format(
                          context,
                          'Status: {status}',
                          values: {'status': _tr(_statusLabel(order.status))},
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This action cannot be undone.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Keep order')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _deleteOrder(order);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                ),
                child: Text(_tr('Cancel order')),
              ),
            ],
          ),
    );
  }

  void _showBulkDeleteDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Delete Selected Orders')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Are you sure you want to delete ${_selectedOrders.length} selected orders?',
                ),
                const SizedBox(height: 12),
                Text(
                  'This action cannot be undone.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _deleteSelectedOrders();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                ),
                child: Text(_tr('Delete All')),
              ),
            ],
          ),
    );
  }

  Future<void> _setOrderStatus(Order order, OrderStatus status) async {
    try {
      await context.read<OrderProvider>().updateOrderStatus(order.id, status);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not update the order: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  Future<void> _deleteOrder(Order order) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final success = await orderProvider.deleteOrder(order.id);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Order #{id} cancelled',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to delete order: {error}',
                values: {'error': orderProvider.error ?? ''},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error deleting order: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _deleteSelectedOrders() async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final success = await orderProvider.deleteMultipleOrders(
        _selectedOrders.toList(),
      );

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_selectedOrders.length} orders deleted successfully',
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
        _exitSelectionMode();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to delete orders: {error}',
                values: {'error': orderProvider.error ?? ''},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error deleting orders: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }
}
