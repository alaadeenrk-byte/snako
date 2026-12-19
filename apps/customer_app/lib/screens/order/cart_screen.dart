import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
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
import '../../services/guest_checkout.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Shopping Cart')),
        centerTitle: true,
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.cartItems.isEmpty) {
            return EmptyStateWidget(
              title: AppStrings.translate(context, 'Your cart is empty'),
              message: AppStrings.translate(
                context,
                'Add some delicious food to get started',
              ),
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
                  // Theme surface keeps the totals readable in dark mode.
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  border: const Border(
                    top: BorderSide(color: Colors.grey, width: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppStrings.translate(context, 'Subtotal:')),
                        Text(Formatters.formatPrice(orderProvider.cartTotal)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppStrings.translate(context, 'Delivery Fee:')),
                        Text(
                          AppStrings.translate(
                            context,
                            'By distance, from 150 DA',
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.translate(context, 'Total (food):'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          Formatters.formatPrice(
                            orderProvider.cartTotal +
                                (orderProvider.cartTotal *
                                    AppConstants.defaultTaxRate),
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
                      text: AppStrings.translate(
                        context,
                        'Proceed to Checkout',
                      ),
                      onPressed: () {
                        // Ordering needs an account: guests sign in first.
                        if (authProvider.user == null) {
                          GuestCheckout.requireSignIn(context);
                          return;
                        }
                        _showCheckoutDialog(
                          context,
                          orderProvider,
                          authProvider,
                        );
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

  /// Review step: where to deliver (a saved address or another place, for
  /// the customer or someone else) and each store's running offer.
  void _showCheckoutDialog(
    BuildContext context,
    OrderProvider orderProvider,
    AuthProvider authProvider,
  ) async {
    final user = authProvider.user!;
    final addressesProvider = context.read<AddressesProvider>();
    if (addressesProvider.addresses.isEmpty) {
      await addressesProvider.loadAddresses(user.id);
    }

    // Food price per store, and the best running offer of each store.
    final subtotals = <String, double>{};
    for (final item in orderProvider.cartItems) {
      subtotals[item.restaurantId] =
          (subtotals[item.restaurantId] ?? 0) + item.totalPrice;
    }
    Map<String, List<StoreOffer>> running = {};
    try {
      running = await OfferService.runningForStores(subtotals.keys);
    } catch (_) {}
    final offers = <String, StoreOffer>{};
    for (final entry in subtotals.entries) {
      final best = OfferService.best(running[entry.key] ?? [], entry.value);
      if (best != null) offers[entry.key] = best;
    }
    double discountOf(String id) =>
        offers[id]?.discountFor(subtotals[id] ?? 0) ?? 0;
    final totalDiscount = subtotals.keys.fold(
      0.0,
      (s, id) => s + discountOf(id),
    );
    final foodAfter = orderProvider.cartTotal - totalDiscount;
    final tax = foodAfter * AppConstants.defaultTaxRate;

    if (!context.mounted) return;
    // Where to deliver: a saved address, or another place picked on the map.
    String? selectedId = addressesProvider.defaultAddress?.id;
    PickedAddress? otherPlace;
    bool forSomeoneElse = false;
    final recipientName = TextEditingController();
    final recipientPhone = TextEditingController();

    // The chosen place: a saved address or another place on the map.
    ({String address, double lat, double lng})? chosenPlace() {
      final other = otherPlace;
      if (other != null) {
        return (
          address: other.address,
          lat: other.latitude,
          lng: other.longitude,
        );
      }
      final matches = addressesProvider.addresses.where(
        (a) => a.id == selectedId,
      );
      final a =
          matches.isNotEmpty ? matches.first : addressesProvider.defaultAddress;
      return a == null
          ? null
          : (address: a.address, lat: a.latitude, lng: a.longitude);
    }

    // Delivery fee and time from the Snako server (Google road distance).
    DeliveryQuote? quote;
    String? quoteError;
    var quoting = false;
    var quotedFor = '';
    Future<void> requote(void Function(void Function()) setState) async {
      final place = chosenPlace();
      final key = place == null ? '' : '${place.lat},${place.lng}';
      if (key == quotedFor) return;
      quotedFor = key;
      setState(() {
        quote = null;
        quoteError = null;
        quoting = place != null;
      });
      if (place == null) return;
      try {
        final q = await DeliveryQuoteService().quote(
          storeIds: subtotals.keys,
          latitude: place.lat,
          longitude: place.lng,
        );
        if (quotedFor == key) setState(() => quote = q);
      } catch (e) {
        if (quotedFor == key) {
          setState(() => quoteError = '${(e as dynamic).message ?? e}');
        }
      } finally {
        if (quotedFor == key) setState(() => quoting = false);
      }
    }

    final choice = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder: (dialogContext, setState) {
              String tr(String t) => AppStrings.translate(dialogContext, t);
              final addresses = addressesProvider.addresses;
              if (quotedFor.isEmpty && !quoting && chosenPlace() != null) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => requote(setState),
                );
              }
              final current = quote;
              final fee = current?.fee;
              return AlertDialog(
                title: Text(tr('Review Order')),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildOrderSummaryRow(
                        dialogContext,
                        'Items',
                        '${orderProvider.cartItemCount}',
                      ),
                      _buildOrderSummaryRow(
                        dialogContext,
                        'Subtotal',
                        Formatters.formatPrice(orderProvider.cartTotal),
                      ),
                      for (final entry in offers.entries)
                        _buildOrderSummaryRow(
                          dialogContext,
                          '🔥 ${entry.value.title} (${entry.value.badge})',
                          '-${Formatters.formatPrice(discountOf(entry.key))}',
                        ),
                      _buildOrderSummaryRow(
                        dialogContext,
                        'Delivery Fee',
                        fee == null
                            ? (quoting ? '…' : '—')
                            : Formatters.formatPrice(fee),
                      ),
                      if (current != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            AppStrings.format(
                              dialogContext,
                              'About {minutes} min · {km} km by road',
                              values: {
                                'minutes': '${current.etaMin}',
                                'km': current.distanceKm.toStringAsFixed(1),
                              },
                            ),
                            style: Theme.of(dialogContext).textTheme.bodySmall,
                          ),
                        ),
                      if (current != null && current.stores > 1)
                        Text(
                          tr('One driver picks up from all the stores.'),
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      if (quoteError != null)
                        Text(
                          tr(quoteError!),
                          style: const TextStyle(color: SnakoColors.harissa),
                        ),
                      const Divider(),
                      _buildOrderSummaryRow(
                        dialogContext,
                        'Total',
                        fee == null
                            ? '—'
                            : Formatters.formatPrice(foodAfter + fee + tax),
                        isTotal: true,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        tr('Deliver to'),
                        style: Theme.of(dialogContext).textTheme.titleSmall,
                      ),
                      for (final a in addresses)
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: a.id,
                          groupValue: otherPlace == null ? selectedId : null,
                          onChanged: (v) {
                            setState(() {
                              selectedId = v;
                              otherPlace = null;
                            });
                            requote(setState);
                          },
                          title: Text(a.title),
                          subtitle: Text(
                            a.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (otherPlace != null)
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: 'other',
                          groupValue: 'other',
                          onChanged: (_) {},
                          title: Text(tr('Another location')),
                          subtitle: Text(
                            otherPlace!.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await AddressPickerScreen.open(
                            dialogContext,
                          );
                          if (picked != null) {
                            setState(() => otherPlace = picked);
                            requote(setState);
                          }
                        },
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: Text(tr('Deliver to another location')),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: forSomeoneElse,
                        onChanged:
                            (v) => setState(() => forSomeoneElse = v ?? false),
                        title: Text(tr('Someone else receives the order')),
                      ),
                      if (forSomeoneElse) ...[
                        TextField(
                          controller: recipientName,
                          decoration: InputDecoration(
                            labelText: tr('Their name'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: recipientPhone,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: tr('Their phone'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: Text(tr('Cancel')),
                  ),
                  CustomButton(
                    text: tr('Proceed to Payment'),
                    onPressed:
                        current == null
                            ? null
                            : () => Navigator.of(dialogContext).pop(true),
                  ),
                ],
              );
            },
          ),
    );
    if (choice != true || !context.mounted) return;

    final place = chosenPlace();
    final accepted = quote;
    if (place == null || accepted == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(
              context,
              'Please add a delivery address first',
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      return;
    }
    final name = forSomeoneElse ? recipientName.text.trim() : '';
    final phone = forSomeoneElse ? recipientPhone.text.trim() : '';
    final location = firestore.GeoPoint(place.lat, place.lng);
    final address = place.address;
    final totalAmount = foodAfter + accepted.fee + tax;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (context) => EnhancedPaymentScreen(
              totalAmount: totalAmount,
              orderId: '', // Created after payment.
              deliveryAddress: address,
              deliveryLocation: location,
              customerName: user.name,
              customerPhone: user.phone,
              customerEmail: user.email,
              onPaymentSuccess: (paymentMethod) async {
                try {
                  final orderIds = await orderProvider
                      .createOrdersForMultipleRestaurants(
                        customerId: user.id,
                        deliveryAddress: address,
                        deliveryLocation: location,
                        customerName: user.name,
                        customerPhone: user.phone,
                        customerEmail: user.email,
                        paymentMethod: paymentMethod,
                        offers: offers,
                        recipientName: name.isEmpty ? null : name,
                        recipientPhone: phone.isEmpty ? null : phone,
                        quote: accepted,
                      );
                  if (orderIds.isEmpty) {
                    throw Exception('Failed to create order');
                  }
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacementNamed(
                    '/order-success',
                    arguments: {
                      'orderIds': orderIds,
                      'totalAmount': totalAmount,
                    },
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.format(
                          context,
                          'Payment succeeded but order creation failed: {error}',
                          values: {'error': e.toString()},
                        ),
                      ),
                      backgroundColor: SnakoColors.harissa,
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              },
              onPaymentFailure: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppStrings.translate(
                        context,
                        'Payment failed. Please try again.',
                      ),
                    ),
                    backgroundColor: SnakoColors.harissa,
                    duration: const Duration(seconds: 4),
                  ),
                );
              },
            ),
      ),
    );
  }

  Widget _buildOrderSummaryRow(
    BuildContext context,
    String label,
    String value, {
    bool isTotal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppStrings.translate(context, label),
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
              color: isTotal ? Theme.of(context).colorScheme.onSurface : null,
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

  const _CartItemCard({required this.item, required this.orderProvider});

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
      final doc =
          await firestore.FirebaseFirestore.instance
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
              child:
                  imageUrl != null && imageUrl.isNotEmpty
                      ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          errorWidget:
                              (context, url, error) => const Icon(
                                Icons.fastfood,
                                color: Colors.grey,
                                size: 35,
                              ),
                          placeholder:
                              (context, url) => const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                        ),
                      )
                      : const Icon(
                        Icons.fastfood,
                        color: Colors.grey,
                        size: 35,
                      ),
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
                  // Drinks ticked on the dish page.
                  if (widget.item.customizations.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '🥤 ${widget.item.customizations.join(', ')}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  if ((widget.item.specialInstructions ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '📝 ${widget.item.specialInstructions}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
                          Formatters.formatPrice(widget.item.totalPrice),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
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
                              color: SnakoColors.harissa,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: SnakoColors.harissa.withValues(
                                alpha: 0.08,
                              ),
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
                              color: SnakoColors.harissa,
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () {
                              widget.orderProvider.removeFromCart(
                                widget.item.menuItemId,
                              );
                            },
                            child: const Icon(
                              Icons.delete_outline,
                              size: 22,
                              color: SnakoColors.harissa,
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
