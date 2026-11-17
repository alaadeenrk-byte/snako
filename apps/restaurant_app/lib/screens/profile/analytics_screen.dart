import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAnalytics();
    });
  }

  void _loadAnalytics() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('Restaurant Analytics')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnalytics,
          ),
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
                    _tr('Error loading analytics'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orderProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadAnalytics,
                    child: Text(_tr('Retry')),
                  ),
                ],
              ),
            );
          }

          final orders = orderProvider.orders;
          final analytics = _calculateAnalytics(orders);

          return RefreshIndicator(
            onRefresh: () async {
              _loadAnalytics();
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildOverviewCards(analytics),
                  const SizedBox(height: 20),
                  _buildRevenueChart(analytics),
                  const SizedBox(height: 20),
                  _buildTopItems(analytics),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Map<String, dynamic> _calculateAnalytics(List orders) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thisWeek = today.subtract(Duration(days: today.weekday - 1));
    final thisMonth = DateTime(now.year, now.month, 1);

    // Filter orders by time periods
    final todayOrders =
        orders.where((order) {
          final orderDate = order.createdAt;
          return orderDate.isAfter(today) || orderDate.isAtSameMomentAs(today);
        }).toList();

    final weekOrders =
        orders.where((order) {
          final orderDate = order.createdAt;
          return orderDate.isAfter(thisWeek) ||
              orderDate.isAtSameMomentAs(thisWeek);
        }).toList();

    final monthOrders =
        orders.where((order) {
          final orderDate = order.createdAt;
          return orderDate.isAfter(thisMonth) ||
              orderDate.isAtSameMomentAs(thisMonth);
        }).toList();

    // Calculate totals
    final todayTotal = todayOrders.fold(0.0, (sum, order) => sum + order.total);
    final weekTotal = weekOrders.fold(0.0, (sum, order) => sum + order.total);
    final monthTotal = monthOrders.fold(0.0, (sum, order) => sum + order.total);

    // Calculate order counts by status
    final statusCounts = <String, int>{};
    for (final order in orders) {
      final status = order.status.toString().split('.').last;
      statusCounts[status] = (statusCounts[status] ?? 0) + 1;
    }

    // Calculate top items
    final itemCounts = <String, int>{};
    for (final order in orders) {
      for (final item in order.items) {
        final currentCount = itemCounts[item.name] ?? 0;
        itemCounts[item.name] = currentCount + (item.quantity as int);
      }
    }

    final topItems =
        itemCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value))
          ..take(5);

    return {
      'todayOrders': todayOrders.length,
      'weekOrders': weekOrders.length,
      'monthOrders': monthOrders.length,
      'todayTotal': todayTotal,
      'weekTotal': weekTotal,
      'monthTotal': monthTotal,
      'statusCounts': statusCounts,
      'topItems': topItems,
      'totalOrders': orders.length,
      'totalRevenue': orders.fold(0.0, (sum, order) => sum + order.total),
    };
  }

  Widget _buildOverviewCards(Map<String, dynamic> analytics) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _tr('Overview'),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        GridView.extent(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          maxCrossAxisExtent: 300,
          childAspectRatio: 1.8, // Increased aspect ratio to give more height
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildOverviewCard(
              _tr('Today'),
              analytics['todayOrders'].toString(),
              '${Formatters.formatPrice(analytics['todayTotal'])}',
              Icons.today,
              SnakoColors.harissa,
            ),
            _buildOverviewCard(
              _tr('This Week'),
              analytics['weekOrders'].toString(),
              '${Formatters.formatPrice(analytics['weekTotal'])}',
              Icons.date_range,
              SnakoColors.mintTea,
            ),
            _buildOverviewCard(
              _tr('This Month'),
              analytics['monthOrders'].toString(),
              '${Formatters.formatPrice(analytics['monthTotal'])}',
              Icons.calendar_month,
              SnakoColors.harissa,
            ),
            _buildOverviewCard(
              _tr('Total'),
              analytics['totalOrders'].toString(),
              '${Formatters.formatPrice(analytics['totalRevenue'])}',
              Icons.analytics,
              SnakoColors.harissa,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewCard(
    String title,
    String orders,
    String revenue,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          Text(
            _tr(title),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            orders,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            _tr('orders'),
            style: TextStyle(fontSize: 9, color: Colors.grey[600]),
          ),
          Flexible(
            child: Text(
              revenue,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderStatusChart(Map<String, dynamic> analytics) {
    final statusCounts = analytics['statusCounts'] as Map<String, int>;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _tr('Order Status Distribution'),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children:
                statusCounts.entries.map((entry) {
                  final status = entry.key;
                  final count = entry.value;
                  final total = analytics['totalOrders'] as int;
                  final percentage = total > 0 ? (count / total * 100) : 0.0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _getStatusColor(status),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _tr(Formatters.formatOrderStatus(status)),
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        Text(
                          count.toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildRevenueChart(Map<String, dynamic> analytics) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _tr('Revenue Breakdown'),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRevenueRow(
                  _tr('Today'),
                  analytics['todayTotal'],
                  SnakoColors.harissa,
                ),
                _buildRevenueRow(
                  _tr('This Week'),
                  analytics['weekTotal'],
                  SnakoColors.mintTea,
                ),
                _buildRevenueRow(
                  _tr('This Month'),
                  analytics['monthTotal'],
                  SnakoColors.harissa,
                ),
                const Divider(),
                _buildRevenueRow(
                  _tr('Total Revenue'),
                  analytics['totalRevenue'],
                  SnakoColors.harissa,
                  isTotal: true,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRevenueRow(
    String period,
    double amount,
    Color color, {
    bool isTotal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _tr(period),
              style: TextStyle(
                fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
                fontSize: isTotal ? 16 : 14,
              ),
            ),
          ),
          Text(
            Formatters.formatPrice(amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isTotal ? Theme.of(context).colorScheme.onSurface : null,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopItems(Map<String, dynamic> analytics) {
    final topItems = analytics['topItems'] as List<MapEntry<String, int>>;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _tr('Top Selling Items'),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child:
              topItems.isEmpty
                  ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _tr('No items sold yet'),
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                  : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:
                          topItems.asMap().entries.map((entry) {
                            final index = entry.key;
                            final item = entry.value;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: _getRankColor(index),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${index + 1}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item.key,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    AppStrings.format(
                                      context,
                                      '{count} sold',
                                      values: {'count': item.value.toString()},
                                    ),
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                    ),
                  ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return SnakoColors.harissa;
      case 'confirmed':
        return SnakoColors.harissa;
      case 'preparing':
        return SnakoColors.harissa;
      case 'ready':
        return SnakoColors.mintTea;
      case 'pickedup':
        return Theme.of(context).colorScheme.onSurface;
      case 'delivered':
        return SnakoColors.mintTea;
      case 'cancelled':
        return SnakoColors.harissa;
      default:
        return Colors.grey;
    }
  }

  Color _getRankColor(int index) {
    switch (index) {
      case 0:
        return SnakoColors.semoule;
      case 1:
        return Colors.grey[400]!;
      case 2:
        return Theme.of(context).colorScheme.onSurface!;
      default:
        return SnakoColors.harissa;
    }
  }
}
