import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';

class RestaurantStatusWidget extends StatelessWidget {
  final Restaurant restaurant;
  final bool showDetailedInfo;

  const RestaurantStatusWidget({
    super.key,
    required this.restaurant,
    this.showDetailedInfo = false,
  });

  @override
  Widget build(BuildContext context) {
    if (restaurant.isOpen) {
      return _buildOpenStatus(context);
    } else {
      return _buildClosedStatus(context);
    }
  }

  Widget _buildOpenStatus(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SnakoColors.mintTea.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SnakoColors.mintTea),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 16, color: SnakoColors.mintTea),
          const SizedBox(width: 4),
          Text(
            AppStrings.translate(context, 'Open'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClosedStatus(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SnakoColors.harissa.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SnakoColors.harissa),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cancel, size: 16, color: SnakoColors.harissa),
          const SizedBox(width: 4),
          Text(
            AppStrings.translate(context, 'Closed'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class RestaurantStatusBanner extends StatelessWidget {
  final Restaurant restaurant;

  const RestaurantStatusBanner({super.key, required this.restaurant});

  /// "Opens Saturday at 09:00" from the store's weekly hours, when known.
  String? _reopensText(BuildContext context) =>
      reopensText(context, restaurant);

  /// "Opens Saturday at 09:00" from a store's weekly hours, when known.
  static String? reopensText(BuildContext context, Restaurant restaurant) {
    final hours = restaurant.openingHours;
    if (restaurant.emergencyClosed ||
        !restaurant.scheduleEnabled ||
        hours == null) {
      return null;
    }
    final now = WeeklyHours.algeriaNow();
    final next = hours.nextOpening(now);
    if (next == null) return null;
    String two(int value) => value.toString().padLeft(2, '0');
    final day =
        next.day == now.day
            ? AppStrings.translate(context, 'today')
            : AppStrings.translate(
              context,
              WeeklyHours.dayNames[WeeklyHours.keyOf(next)]!,
            );
    return AppStrings.format(
      context,
      'Opens {day} at {time}',
      values: {'day': day, 'time': '${two(next.hour)}:${two(next.minute)}'},
    );
  }

  @override
  Widget build(BuildContext context) {
    if (restaurant.isOpen) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SnakoColors.harissa.withValues(alpha: 0.08),
        border: Border(
          top: BorderSide(color: SnakoColors.harissa.withValues(alpha: 0.2)),
          bottom: BorderSide(color: SnakoColors.harissa.withValues(alpha: 0.2)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.restaurant_menu, color: SnakoColors.harissa, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(
                    context,
                    'Restaurant is currently closed',
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  _reopensText(context) ??
                      AppStrings.translate(
                        context,
                        'This restaurant is not accepting orders at the moment',
                      ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RestaurantCardWithStatus extends StatelessWidget {
  final Restaurant restaurant;
  final VoidCallback? onTap;
  final Widget? trailing;

  const RestaurantCardWithStatus({
    super.key,
    required this.restaurant,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: restaurant.isOpen ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Opacity(
          opacity: restaurant.isOpen ? 1.0 : 0.6,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Restaurant header with status
                Row(
                  children: [
                    // Restaurant image
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey.shade200,
                      ),
                      child:
                          restaurant.imageUrl != null
                              ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  restaurant.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(
                                      Icons.restaurant,
                                      size: 30,
                                    );
                                  },
                                ),
                              )
                              : const Icon(Icons.restaurant, size: 30),
                    ),
                    const SizedBox(width: 12),

                    // Restaurant info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            restaurant.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            restaurant.description,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // Status indicator
                    RestaurantStatusWidget(restaurant: restaurant),
                  ],
                ),

                // Closed restaurant message
                if (!restaurant.isOpen) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SnakoColors.harissa.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: SnakoColors.harissa.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: SnakoColors.harissa,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            RestaurantStatusBanner.reopensText(
                                  context,
                                  restaurant,
                                ) ??
                                AppStrings.translate(
                                  context,
                                  'This restaurant is currently closed and not accepting orders',
                                ),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Restaurant details
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailItem(
                        Icons.access_time,
                        '~${restaurant.typicalPrepMin + 10} min',
                        SnakoColors.harissa,
                      ),
                    ),
                    Expanded(
                      child: _buildDetailItem(
                        Icons.star_rounded,
                        restaurant.reviewCount == 0
                            ? AppStrings.translate(context, 'New')
                            : '${restaurant.rating.toStringAsFixed(1)} (${restaurant.reviewCount})',
                        SnakoColors.semoule,
                      ),
                    ),
                    Expanded(
                      child: _buildDetailItem(
                        Icons.local_shipping,
                        '${AppStrings.translate(context, 'from')} ${Formatters.formatPrice(150)}',
                        SnakoColors.mintTea,
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }
}
