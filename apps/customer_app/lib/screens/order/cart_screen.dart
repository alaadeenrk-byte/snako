import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:cached_network_image/cached_network_image.dart';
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
                    return _CartItemCard(
                      item: item,
                      orderProvider: orderProvider,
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
  ) async {
    final totalAmount = orderProvider.cartTotal + 
        AppConstants.defaultDeliveryFee + 
        (orderProvider.cartTotal * AppConstants.defaultTaxRate);

    // Load addresses if needed
    final addressesProvider = context.read<AddressesProvider>();
    if (addressesProvider.addresses.isEmpty) {
      await addressesProvider.loadAddresses(authProvider.user!.id);
    }
    final defaultAddress = addressesProvider.defaultAddress;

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
            Text(
              'Delivery Address: ${defaultAddress?.address ?? 'No address set'}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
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
              
              try {
                // Get customer's default address
                final addressesProvider = context.read<AddressesProvider>();
                
                // Ensure addresses are loaded
                if (addressesProvider.addresses.isEmpty) {
                  await addressesProvider.loadAddresses(authProvider.user!.id);
                }
                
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
                
                // Navigate to payment screen FIRST - order will be created AFTER payment succeeds
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => EnhancedPaymentScreen(
                      totalAmount: totalAmount,
                      orderId: '', // Will be created after payment
                      deliveryAddress: defaultAddress.address,
                      deliveryLocation: firestore.GeoPoint(defaultAddress.latitude, defaultAddress.longitude),
                      customerName: authProvider.user!.name,
                      customerPhone: authProvider.user!.phone,
                      customerEmail: authProvider.user!.email,
                      onPaymentSuccess: () async {
                        // Create order only after payment is successful
                        try {
                          final orderIds = await orderProvider.createOrdersForMultipleRestaurants(
                            customerId: authProvider.user!.id,
                            deliveryAddress: defaultAddress.address,
                            deliveryLocation: firestore.GeoPoint(defaultAddress.latitude, defaultAddress.longitude),
                            specialInstructions: 'Please deliver to front door',
                            customerName: authProvider.user!.name,
                            customerPhone: authProvider.user!.phone,
                            customerEmail: authProvider.user!.email,
                          );
                          
                          if (orderIds.isNotEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Payment successful! ${orderIds.length} order(s) confirmed.'),
                                backgroundColor: Colors.green,
                                duration: const Duration(seconds: 4),
                              ),
                            );
                            Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
                          } else {
                            throw Exception('Failed to create order');
                          }
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Payment succeeded but order creation failed: $e'),
                              backgroundColor: Colors.orange,
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        }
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
              } catch (e) {
                print('Error in checkout: $e');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: ${e.toString()}'),
                    backgroundColor: Colors.red,
                    duration: const Duration(seconds: 4),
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

/// Cart item card widget that displays items with images and descriptions
class _CartItemCard extends StatefulWidget {
  final OrderItem item;
  final OrderProvider orderProvider;

  const _CartItemCard({
    required this.item,
    required this.orderProvider,
  });

  @override
  State<_CartItemCard> createState() => _CartItemCardState();
}

class _CartItemCardState extends State<_CartItemCard> {
  MenuItem? _menuItem;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMenuItem();
  }

  Future<void> _loadMenuItem() async {
    try {
      final doc = await firestore.FirebaseFirestore.instance
          .collection('menuItems')
          .doc(widget.item.menuItemId)
          .get();
      
      if (doc.exists && mounted) {
        setState(() {
          _menuItem = MenuItem.fromFirestore(doc);
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading menu item: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = _menuItem?.imageUrl;
    final description = _menuItem?.description ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Item Image
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.grey[200],
              ),
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => const Icon(
                          Icons.fastfood,
                          color: Colors.grey,
                          size: 35,
                        ),
                        placeholder: (context, url) => const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  : const Icon(Icons.fastfood, color: Colors.grey, size: 35),
            ),
            
            const SizedBox(width: 12),
            
            // Item Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.item.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  // Price and Quantity Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          Formatters.formatHungarianForint(widget.item.totalPrice),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // Quantity Controls
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () {
                              widget.orderProvider.updateCartItemQuantity(
                                widget.item.menuItemId,
                                widget.item.quantity - 1,
                              );
                            },
                            child: const Icon(
                              Icons.remove_circle_outline,
                              size: 22,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${widget.item.quantity}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () {
                              widget.orderProvider.updateCartItemQuantity(
                                widget.item.menuItemId,
                                widget.item.quantity + 1,
                              );
                            },
                            child: const Icon(
                              Icons.add_circle_outline,
                              size: 22,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () {
                              widget.orderProvider.removeFromCart(widget.item.menuItemId);
                            },
                            child: const Icon(
                              Icons.delete_outline,
                              size: 22,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

