import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/addresses_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../payment/enhanced_payment_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping Cart'),
        centerTitle: true,
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.cartItems.isEmpty) {
            return const EmptyStateWidget(
              title: 'Your cart is empty',
              message: 'Add some delicious food to get started',
              icon: Icons.shopping_cart,
            );
          }

          return Column(
            children: [
              // Cart Items
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orderProvider.cartItems.length,
                  itemBuilder: (context, index) {
                    final item = orderProvider.cartItems[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.fastfood),
                        ),
                        title: Text(item.name),
                        subtitle: Text('Price: ${Formatters.formatHungarianForint(item.price)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove),
                              onPressed: () {
                                orderProvider.updateCartItemQuantity(
                                  item.menuItemId,
                                  item.quantity - 1,
                                );
                              },
                            ),
                            Text('${item.quantity}'),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () {
                                orderProvider.updateCartItemQuantity(
                                  item.menuItemId,
                                  item.quantity + 1,
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () {
                                orderProvider.removeFromCart(item.menuItemId);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Order Summary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: const Border(
                    top: BorderSide(color: Colors.grey, width: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Subtotal:'),
                        Text(Formatters.formatHungarianForint(orderProvider.cartTotal)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Delivery Fee:'),
                        Text(Formatters.formatHungarianForint(AppConstants.defaultDeliveryFee)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Tax:'),
                        Text(Formatters.formatHungarianForint(
                          orderProvider.cartTotal * AppConstants.defaultTaxRate,
                        )),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total:',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          Formatters.formatHungarianForint(
                            orderProvider.cartTotal +
                                AppConstants.defaultDeliveryFee +
                                (orderProvider.cartTotal * AppConstants.defaultTaxRate),
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CustomButton(
                      text: 'Proceed to Checkout',
                      onPressed: () {
                        _showCheckoutDialog(context, orderProvider, authProvider);
                      },
                      isFullWidth: true,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showCheckoutDialog(
    BuildContext context,
    OrderProvider orderProvider,
    AuthProvider authProvider,
  ) {
    final totalAmount = orderProvider.cartTotal + 
        AppConstants.defaultDeliveryFee + 
        (orderProvider.cartTotal * AppConstants.defaultTaxRate);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Review Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Please review your order details:'),
            const SizedBox(height: 12),
            _buildOrderSummaryRow('Items', '${orderProvider.cartItemCount}'),
            _buildOrderSummaryRow('Subtotal', Formatters.formatHungarianForint(orderProvider.cartTotal)),
            _buildOrderSummaryRow('Delivery Fee', Formatters.formatHungarianForint(AppConstants.defaultDeliveryFee)),
            _buildOrderSummaryRow('Tax', Formatters.formatHungarianForint(orderProvider.cartTotal * AppConstants.defaultTaxRate)),
            const Divider(),
            _buildOrderSummaryRow(
              'Total', 
              Formatters.formatHungarianForint(totalAmount),
              isTotal: true,
            ),
            const SizedBox(height: 12),
            const Text(
              'Delivery Address: Test Address',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CustomButton(
            text: 'Proceed to Payment',
            onPressed: () async {
              Navigator.of(context).pop();
              
              // Show loading indicator
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🔄 Creating your order...'),
                  backgroundColor: Colors.blue,
                  duration: Duration(seconds: 2),
                ),
              );
              
              try {
                // Create order first
                print('Creating order with ${orderProvider.cartItems.length} items');
                print('Customer ID: ${authProvider.user!.id}');
                print('Restaurant ID: ${orderProvider.cartItems.first.restaurantId}');
                
                // Get customer's default address
                final addressesProvider = context.read<AddressesProvider>();
                final defaultAddress = addressesProvider.defaultAddress;
                
                if (defaultAddress == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please add a delivery address first'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                
                // Create orders for multiple restaurants
                final orderIds = await orderProvider.createOrdersForMultipleRestaurants(
                  customerId: authProvider.user!.id,
                  deliveryAddress: defaultAddress.address,
                  deliveryLocation: firestore.GeoPoint(defaultAddress.latitude, defaultAddress.longitude),
                  specialInstructions: 'Please deliver to front door',
                  customerName: authProvider.user!.name,
                  customerPhone: authProvider.user!.phone,
                  customerEmail: authProvider.user!.email,
                );
                
                print('Order creation result: $orderIds');
                
                if (orderIds.isNotEmpty) {
                  // Navigate to enhanced payment screen with Stripe
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => EnhancedPaymentScreen(
                        totalAmount: totalAmount,
                        orderId: orderIds.first,
                        onPaymentSuccess: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Payment successful! ${orderIds.length} order(s) confirmed.'),
                              backgroundColor: Colors.green,
                              duration: const Duration(seconds: 4),
                            ),
                          );
                          Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
                        },
                        onPaymentFailure: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Payment failed. Please try again.'),
                              backgroundColor: Colors.red,
                              duration: Duration(seconds: 4),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                } else {
                  print('Order creation failed: ${orderProvider.error}');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to create order: ${orderProvider.error ?? "Unknown error"}'),
                      backgroundColor: Colors.red,
                      duration: const Duration(seconds: 5),
                    ),
                  );
                }
              } catch (e) {
                print('Exception during order creation: $e');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: $e'),
                    backgroundColor: Colors.red,
                    duration: const Duration(seconds: 5),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummaryRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
              color: isTotal ? Colors.green : null,
            ),
          ),
        ],
      ),
    );
  }
}

