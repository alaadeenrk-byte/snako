import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

class SharedLandingScreen extends StatefulWidget {
  final ShareContentDestination destination;

  const SharedLandingScreen({super.key, required this.destination});

  @override
  State<SharedLandingScreen> createState() => _SharedLandingScreenState();
}

class _SharedLandingScreenState extends State<SharedLandingScreen> {
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _item;
  List<Map<String, dynamic>> _menuItems = [];
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final destination = widget.destination;
      switch (destination.type) {
        case ShareContentType.driver:
          final driverId = destination.driverId!;
          final document =
              await firestore
                  .collection('publicDriverProfiles')
                  .doc(driverId)
                  .get();
          if (!document.exists) {
            throw StateError('Public profile unavailable');
          }
          _profile = document.data();
        case ShareContentType.restaurant:
          final restaurantId = destination.restaurantId;
          final restaurantDocument =
              await firestore
                  .collection('publicRestaurantProfiles')
                  .doc(restaurantId)
                  .get();
          if (!restaurantDocument.exists) {
            throw StateError('Public restaurant page unavailable');
          }
          _profile = restaurantDocument.data();
          final menuSnapshot =
              await firestore
                  .collection('publicMenuItems')
                  .where('restaurantId', isEqualTo: restaurantId)
                  .get();
          _menuItems =
              menuSnapshot.docs.map((document) => document.data()).toList()
                ..sort(
                  (first, second) =>
                      _string(first['name']).compareTo(_string(second['name'])),
                );
        case ShareContentType.dish:
          final itemDocument =
              await firestore
                  .collection('publicMenuItems')
                  .doc(destination.menuItemId)
                  .get();
          if (!itemDocument.exists ||
              itemDocument.data()?['restaurantId'] !=
                  destination.restaurantId) {
            throw StateError('Public dish page unavailable');
          }
          _item = itemDocument.data();
          final restaurantDocument =
              await firestore
                  .collection('publicRestaurantProfiles')
                  .doc(destination.restaurantId)
                  .get();
          if (!restaurantDocument.exists) {
            throw StateError('Public dish page unavailable');
          }
          _profile = restaurantDocument.data();
      }
    } catch (error) {
      _error = error.toString().replaceFirst('Bad state: ', '');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.destination.type) {
      ShareContentType.driver => AppStrings.translate(
        context,
        'Driver profile',
      ),
      ShareContentType.restaurant => AppStrings.translate(
        context,
        'Restaurant',
      ),
      ShareContentType.dish => AppStrings.translate(context, 'Food Details'),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    AppStrings.translate(context, _error!),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
              : _buildContent(),
      bottomNavigationBar:
          _error == null && !_isLoading
              ? SafeArea(
                minimum: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pushNamed('/register'),
                  child: Text(AppStrings.translate(context, 'Explore Snako')),
                ),
              )
              : null,
    );
  }

  Widget _buildContent() {
    return switch (widget.destination.type) {
      ShareContentType.driver => _buildDriverProfile(),
      ShareContentType.restaurant => _buildRestaurantProfile(),
      ShareContentType.dish => _buildDish(),
    };
  }

  Widget _buildDriverProfile() {
    final profile = _profile!;
    final name = _string(profile['name']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _heroImage(_string(profile['profileImageUrl']), Icons.person_outline),
        const SizedBox(height: 20),
        Text(name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.verified, color: Theme.of(context).colorScheme.tertiary),
            const SizedBox(width: 8),
            Text(AppStrings.translate(context, 'Verified driver')),
          ],
        ),
        if (_string(profile['vehicleType']).isNotEmpty)
          _infoRow(
            Icons.delivery_dining,
            AppStrings.translate(context, 'Vehicle'),
            _string(profile['vehicleType']),
          ),
        _infoRow(
          Icons.star_outline,
          AppStrings.translate(context, 'Rating'),
          _number(profile['rating']).toStringAsFixed(1),
        ),
        _infoRow(
          Icons.local_shipping_outlined,
          AppStrings.translate(context, 'Deliveries'),
          _number(profile['totalDeliveries']).toInt().toString(),
        ),
        const SizedBox(height: 16),
        _linkActions(
          ShareLinks.driver(_string(profile['id'])),
          AppStrings.format(
            context,
            'View {name} on Snako',
            values: {'name': name},
          ),
          AppStrings.translate(context, 'Share profile'),
        ),
      ],
    );
  }

  Widget _buildRestaurantProfile() {
    final profile = _profile!;
    final restaurantId = _string(profile['id']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _heroImage(_string(profile['imageUrl']), Icons.restaurant_outlined),
        const SizedBox(height: 20),
        Text(
          _string(profile['name']),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (_string(profile['description']).isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_string(profile['description'])),
        ],
        if (_string(profile['address']).isNotEmpty)
          _infoRow(
            Icons.location_on_outlined,
            AppStrings.translate(context, 'Address'),
            _string(profile['address']),
          ),
        _infoRow(
          Icons.star_outline,
          AppStrings.translate(context, 'Rating'),
          _number(profile['rating']).toStringAsFixed(1),
        ),
        const SizedBox(height: 12),
        _linkActions(
          ShareLinks.restaurant(restaurantId),
          AppStrings.format(
            context,
            'Discover {name} on Snako',
            values: {'name': _string(profile['name'])},
          ),
          AppStrings.translate(context, 'Share restaurant'),
        ),
        const SizedBox(height: 24),
        Text(
          AppStrings.translate(context, 'Menu'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_menuItems.isEmpty)
          Text(AppStrings.translate(context, 'No menu items'))
        else
          ..._menuItems.map(_buildMenuItemTile),
      ],
    );
  }

  Widget _buildMenuItemTile(Map<String, dynamic> item) {
    final name = _string(item['name']);
    final restaurantId = _string(item['restaurantId']);
    final menuItemId = _string(item['id']);
    final link = ShareLinks.dish(
      restaurantId: restaurantId,
      menuItemId: menuItemId,
    );
    return Card(
      child: ListTile(
        leading: _thumbnail(_string(item['imageUrl'])),
        title: Text(name),
        subtitle: Text(
          '${Formatters.formatCurrency(_number(item['price']))} · '
          '${AppStrings.translate(context, item['isAvailable'] == true ? 'Available' : 'Unavailable')}',
        ),
        onTap: () => Navigator.of(context).pushNamed(link.toString()),
        trailing: IconButton(
          tooltip: AppStrings.translate(context, 'Copy link'),
          icon: const Icon(Icons.copy_outlined),
          onPressed: () => _copyLink(link),
        ),
      ),
    );
  }

  Widget _buildDish() {
    final item = _item!;
    final name = _string(item['name']);
    final link = ShareLinks.dish(
      restaurantId: widget.destination.restaurantId,
      menuItemId: widget.destination.menuItemId!,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _heroImage(_string(item['imageUrl']), Icons.fastfood),
        const SizedBox(height: 20),
        Text(name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(_string(item['description'])),
        const SizedBox(height: 12),
        Text(
          Formatters.formatCurrency(_number(item['price'])),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(_string(_profile!['name'])),
        if (item['isAvailable'] != true)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(AppStrings.translate(context, 'Unavailable')),
          ),
        const SizedBox(height: 16),
        _linkActions(
          link,
          AppStrings.format(
            context,
            'Try {dish} from {restaurant} on Snako',
            values: {'dish': name, 'restaurant': _string(_profile!['name'])},
          ),
          AppStrings.translate(context, 'Share dish'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pushNamed(
              ShareLinks.restaurant(widget.destination.restaurantId).toString(),
            );
          },
          child: Text(AppStrings.translate(context, 'View restaurant')),
        ),
      ],
    );
  }

  Widget _linkActions(Uri link, String message, String shareLabel) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _shareLink(link, message, shareLabel),
            icon: const Icon(Icons.share_outlined),
            label: Text(shareLabel),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: AppStrings.translate(context, 'Copy link'),
          onPressed: () => _copyLink(link),
          icon: const Icon(Icons.copy_outlined),
        ),
      ],
    );
  }

  Widget _heroImage(String url, IconData fallback) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 220,
        width: double.infinity,
        child:
            url.isEmpty
                ? ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Icon(fallback, size: 72),
                )
                : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, _, _) => ColoredBox(
                        color:
                            Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                        child: Icon(fallback, size: 72),
                      ),
                ),
      ),
    );
  }

  Widget _thumbnail(String url) {
    return NetworkAvatar(url: url, fallback: const Icon(Icons.fastfood));
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Text('$label: '),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _shareLink(Uri link, String message, String subject) async {
    try {
      await ShareLinkService.share(
        context: context,
        link: link,
        message: message,
        subject: subject,
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _copyLink(Uri link) async {
    try {
      final copied = await ShareLinkService.copy(link, context: context);
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.translate(context, 'Link copied'))),
      );
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.format(
            context,
            'Could not share link: {error}',
            values: {'error': error.toString()},
          ),
        ),
      ),
    );
  }

  String _string(Object? value) => value is String ? value : '';

  double _number(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
