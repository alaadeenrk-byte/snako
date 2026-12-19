import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/driver_provider.dart';

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadMyOrders(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tr('Earnings'))),
      body: Consumer3<AuthProvider, OrderProvider, DriverProvider>(
        builder: (context, authProvider, orderProvider, driverProvider, child) {
          if (orderProvider.isLoading) {
            return LoadingWidget(message: _tr('Loading earnings...'));
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: orderProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  orderProvider.loadMyOrders(authProvider.user!.id);
                }
              },
            );
          }

          final completedOrders = orderProvider.completedOrders;
          final driverProvider = context.read<DriverProvider>();
          final totalEarnings = driverProvider.getTotalEarnings(
            completedOrders,
          );
          final thisMonthEarnings = driverProvider.getThisMonthEarnings(
            completedOrders,
          );
          final todayEarnings = _calculateTodayEarnings(completedOrders);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary Cards
                Row(
                  children: [
                    Expanded(
                      child: _EarningsCard(
                        title: _tr('This Month'),
                        amount: thisMonthEarnings,
                        icon: Icons.calendar_month,
                        color: SnakoColors.mintTea,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _EarningsCard(
                        title: _tr('Today\'s Earnings'),
                        amount: todayEarnings,
                        icon: Icons.today,
                        color: SnakoColors.harissa,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _EarningsCard(
                        title: _tr('This Month Orders'),
                        amount:
                            driverProvider
                                .getThisMonthCompletedOrders(completedOrders)
                                .toDouble(),
                        icon: Icons.check_circle,
                        color: SnakoColors.harissa,
                        isCount: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _EarningsCard(
                        title: _tr('Total Earnings'),
                        amount: totalEarnings,
                        icon: SnakoIcons.dinar,
                        color: SnakoColors.harissa,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Recent Earnings
                Text(
                  _tr('Recent Earnings'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                if (completedOrders.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: EmptyStateWidget(
                        title: _tr('No earnings yet'),
                        message: _tr(
                          'Completed orders will show your earnings here',
                        ),
                        icon: SnakoIcons.dinar,
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: completedOrders.take(10).length,
                    itemBuilder: (context, index) {
                      final order = completedOrders[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: SnakoColors.mintTea,
                            child: const Icon(
                              SnakoIcons.dinar,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            AppStrings.format(
                              context,
                              'Order #{id}',
                              values: {'id': order.id.substring(0, 8)},
                            ),
                          ),
                          subtitle: Text(
                            AppStrings.format(
                              context,
                              'Delivered on {date}',
                              values: {
                                'date': Formatters.formatDate(
                                  order.actualDeliveryTime ?? order.updatedAt,
                                ),
                              },
                            ),
                          ),
                          trailing: Text(
                            Formatters.formatPrice(order.driverEarning ?? order.deliveryFee),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  double _calculateTodayEarnings(List<Order> completedOrders) {
    final today = DateTime.now();
    final todayOrders =
        completedOrders.where((order) {
          final deliveryTime = order.actualDeliveryTime ?? order.updatedAt;
          return deliveryTime.year == today.year &&
              deliveryTime.month == today.month &&
              deliveryTime.day == today.day;
        }).toList();

    // The driver earns the whole delivery fee set by Snako (road distance).
    return todayOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  final String title;
  final double amount;
  final IconData icon;
  final Color color;
  final bool isCount;

  const _EarningsCard({
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
    this.isCount = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppStrings.translate(context, title),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isCount
                  ? amount.toInt().toString()
                  : Formatters.formatPrice(amount),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
