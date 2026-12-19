import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../providers/order_provider.dart';

/// A photo from the network with a calm placeholder (also while loading or
/// when it fails).
class ShopImage extends StatelessWidget {
  final String? url;
  final IconData placeholder;
  final BoxFit fit;

  const ShopImage({
    super.key,
    required this.url,
    this.placeholder = Icons.restaurant,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(placeholder, color: scheme.onSurfaceVariant, size: 32),
      ),
    );
    if (url == null || url!.isEmpty) return empty;
    return Image.network(
      url!,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, __, ___) => empty,
    );
  }
}

/// Swipeable photos of a dish with page dots; tap opens them full screen.
class PhotoGallery extends StatefulWidget {
  final List<String> images;
  final double height;

  const PhotoGallery({super.key, required this.images, this.height = 280});

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    if (images.isEmpty) {
      return SizedBox(
        height: widget.height * 0.6,
        child: const ShopImage(url: null, placeholder: Icons.fastfood),
      );
    }
    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: images.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder:
                (context, index) => GestureDetector(
                  onTap: () => PhotoViewer.open(context, images, index),
                  // The photo is an HTML element on the web: let the tap
                  // reach this detector.
                  child: AbsorbPointer(child: ShopImage(url: images[index])),
                ),
          ),
          // "Tap to enlarge" hint.
          Positioned(
            right: 12,
            bottom: 12,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.zoom_out_map,
                      color: Colors.white,
                      size: 16,
                    ),
                    if (images.length > 1) ...[
                      const SizedBox(width: 6),
                      Text(
                        '${_page + 1}/${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < images.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _page ? Colors.white : Colors.white54,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-screen photos: swipe between them, pinch to zoom.
class PhotoViewer extends StatefulWidget {
  final List<String> images;
  final int initial;

  const PhotoViewer({super.key, required this.images, this.initial = 0});

  static Future<void> open(
    BuildContext context,
    List<String> images,
    int initial,
  ) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PhotoViewer(images: images, initial: initial),
    ),
  );

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _controller = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_page + 1} / ${widget.images.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.images.length,
        onPageChanged: (page) => setState(() => _page = page),
        itemBuilder:
            (context, index) => InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: ShopImage(
                  url: widget.images[index],
                  fit: BoxFit.contain,
                ),
              ),
            ),
      ),
    );
  }
}

/// Section title with an optional "See all".
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(context, title),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (subtitle != null)
                  Text(
                    AppStrings.translate(context, subtitle!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: Text(AppStrings.translate(context, 'See all')),
            ),
        ],
      ),
    );
  }
}

/// A store with a running offer: round photo, discount badge, name.
class OfferBubble extends StatelessWidget {
  final StoreOffer offer;
  final String? imageUrl;
  final VoidCallback onTap;

  const OfferBubble({
    super.key,
    required this.offer,
    required this.imageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 92,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [SnakoColors.harissa, SnakoColors.semoule],
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.surface,
                    ),
                    child: ClipOval(
                      child: IgnorePointer(
                        child: ShopImage(
                          url: imageUrl,
                          placeholder: Icons.storefront,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: SnakoColors.harissa,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.surface, width: 2),
                    ),
                    child: Text(
                      offer.badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              offer.restaurantName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            Text(
              offer.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

/// A dish card: photo, name, store, price and a quick "+" to add one.
class DishCard extends StatelessWidget {
  final MenuItem item;
  final String? storeName;
  final bool storeOpen;
  final double width;
  final String? badge;

  const DishCard({
    super.key,
    required this.item,
    this.storeName,
    this.storeOpen = true,
    this.width = 168,
    this.badge,
  });

  void _open(BuildContext context) => Navigator.of(context).pushNamed(
    '/food-detail',
    arguments: {'menuItemId': item.id, 'restaurantId': item.restaurantId},
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canOrder = item.isAvailable && storeOpen;
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          onTap: () => _open(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    IgnorePointer(
                      child: ShopImage(
                        url: item.images.isEmpty ? null : item.images.first,
                        placeholder: Icons.fastfood,
                      ),
                    ),
                    if (badge != null)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: SnakoColors.semoule,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    if (!canOrder)
                      Container(
                        color: Colors.black54,
                        alignment: Alignment.center,
                        child: Text(
                          AppStrings.translate(
                            context,
                            storeOpen ? 'Unavailable' : 'Closed',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (storeName != null)
                      Text(
                        storeName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            Formatters.formatPrice(item.price),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: IconButton.filled(
                            padding: EdgeInsets.zero,
                            tooltip: AppStrings.translate(
                              context,
                              'Add to cart',
                            ),
                            onPressed:
                                canOrder ? () => quickAdd(context, item) : null,
                            icon: const Icon(Icons.add, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds one of [item] to the cart and confirms it briefly.
void quickAdd(BuildContext context, MenuItem item) {
  // Drinks with choices: the customer picks them on the dish page.
  if (item.hasDrinkChoices) {
    Navigator.of(context).pushNamed(
      '/food-detail',
      arguments: {'menuItemId': item.id, 'restaurantId': item.restaurantId},
    );
    return;
  }
  context.read<OrderProvider>().addToCart(OrderItem.fromMenuItem(item));
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      content: Text(
        AppStrings.format(
          context,
          '{item} added to cart',
          values: {'item': item.name},
        ),
      ),
    ),
  );
}

/// Shown at the bottom of a page while the cart has something in it: one
/// tap to the cart, with the count and the food total.
class CartBar extends StatelessWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<OrderProvider>(
      builder: (context, orders, _) {
        if (orders.cartItemCount == 0) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Material(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(16),
              elevation: 6,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).pushNamed('/cart'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.onPrimary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${orders.cartItemCount}',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppStrings.translate(context, 'View cart'),
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        Formatters.formatPrice(orders.cartTotal),
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.arrow_forward, color: scheme.onPrimary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
