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
      appBar: AppBar(
        title: const Text('Earnings'),
      ),
      body: Consumer3<AuthProvider, OrderProvider, DriverProvider>(
        builder: (context, authProvider, orderProvider, driverProvider, child) {
          if (orderProvider.isLoading) {
            return const LoadingWidget(message: 'Loading earnings...');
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
          final totalEarnings = driverProvider.getTotalEarnings(completedOrders);
          final thisMonthEarnings = driverProvider.getThisMonthEarnings(completedOrders);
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
                        title: 'This Month',
                        amount: thisMonthEarnings,
                        icon: Icons.calendar_month,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _EarningsCard(
                        title: 'Today\'s Earnings',
                        amount: todayEarnings,
                        icon: Icons.today,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _EarningsCard(
                        title: 'This Month Orders',
                        amount: driverProvider.getThisMonthCompletedOrders(completedOrders).toDouble(),
                        icon: Icons.check_circle,
                        color: Colors.orange,
                        isCount: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _EarningsCard(
                        title: 'Total Earnings',
                        amount: totalEarnings,
                        icon: Icons.attach_money,
                        color: Colors.purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Recent Earnings
                Text(
                  'Recent Earnings',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                if (completedOrders.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: EmptyStateWidget(
                        title: 'No earnings yet',
                        message: 'Completed orders will show your earnings here',
                        icon: Icons.attach_money,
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
                            backgroundColor: Colors.green,
                            child: const Icon(
                              Icons.attach_money,
                              color: Colors.white,
                            ),
                          ),
                          title: Text('Order #${order.id.substring(0, 8)}'),
                          subtitle: Text(
                            'Delivered on ${Formatters.formatDate(order.actualDeliveryTime ?? order.updatedAt)}',
                          ),
                          trailing: Text(
                            '${Formatters.formatHungarianForint(500.0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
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
    final todayOrders = completedOrders.where((order) {
      final deliveryTime = order.actualDeliveryTime ?? order.updatedAt;
      return deliveryTime.year == today.year &&
          deliveryTime.month == today.month &&
          deliveryTime.day == today.day;
    }).toList();
    
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return todayOrders.length * deliveryFee;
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
                    title,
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
                : Formatters.formatHungarianForint(amount),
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
