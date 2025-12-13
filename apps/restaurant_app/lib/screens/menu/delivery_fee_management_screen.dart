import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/menu_provider.dart';
import '../../providers/auth_provider.dart';

class DeliveryFeeManagementScreen extends StatefulWidget {
  const DeliveryFeeManagementScreen({super.key});

  @override
  State<DeliveryFeeManagementScreen> createState() => _DeliveryFeeManagementScreenState();
}

class _DeliveryFeeManagementScreenState extends State<DeliveryFeeManagementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  
  String _selectedCategory = 'All';
  String _sortBy = 'name';
  bool _sortAscending = true;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<MenuProvider>().loadMenuItems(authProvider.user!.id);
      }
    });
  }
  
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Fee Management'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                context.read<MenuProvider>().loadMenuItems(authProvider.user!.id);
              }
            },
          ),
        ],
      ),
      body: Consumer<MenuProvider>(
        builder: (context, menuProvider, child) {
          if (menuProvider.isLoading) {
            return const LoadingWidget(message: 'Loading menu items...');
          }

          if (menuProvider.error != null) {
            return CustomErrorWidget(
              message: menuProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  menuProvider.loadMenuItems(authProvider.user!.id);
                }
              },
            );
          }

          final menuItems = _filterAndSortMenuItems(menuProvider.menuItems);

          return Column(
            children: [
              // Search and filter section
              _buildSearchAndFilterSection(),
              
              // Menu items list
              Expanded(
                child: menuItems.isEmpty
                    ? const EmptyStateWidget(
                        title: 'No menu items found',
                        message: 'Add menu items to manage delivery fees',
                        icon: Icons.restaurant_menu,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: menuItems.length,
                        itemBuilder: (context, index) {
                          final menuItem = menuItems[index];
                          return _buildMenuItemCard(menuItem);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
  
  Widget _buildSearchAndFilterSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Column(
        children: [
          // Search bar
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search menu items...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onChanged: (value) {
              setState(() {});
            },
          ),
          const SizedBox(height: 12),
          
          // Filter and sort row
          Row(
            children: [
              // Category filter
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: ['All', 'Appetizers', 'Main Course', 'Desserts', 'Beverages']
                      .map((category) => DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedCategory = value!;
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              
              // Sort dropdown
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _sortBy,
                  decoration: const InputDecoration(
                    labelText: 'Sort by',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    DropdownMenuItem(value: 'name', child: const Text('Name')),
                    DropdownMenuItem(value: 'price', child: const Text('Price')),
                    DropdownMenuItem(value: 'deliveryFee', child: const Text('Delivery Fee')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _sortBy = value!;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              
              // Sort direction
              IconButton(
                icon: Icon(_sortAscending ? Icons.arrow_upward : Icons.arrow_downward),
                onPressed: () {
                  setState(() {
                    _sortAscending = !_sortAscending;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildMenuItemCard(MenuItem menuItem) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Menu item header
            Row(
              children: [
                // Menu item image
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.grey.shade200,
                  ),
                  child: menuItem.imageUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            menuItem.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(Icons.restaurant, size: 30);
                            },
                          ),
                        )
                      : const Icon(Icons.restaurant, size: 30),
                ),
                const SizedBox(width: 12),
                
                // Menu item details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        menuItem.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        menuItem.description,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Price: ${Formatters.formatHungarianForint(menuItem.price)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Delivery fee section
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.local_shipping, color: Colors.blue.shade700, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Delivery Fee',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Current: ${Formatters.formatHungarianForint(menuItem.deliveryFee)}',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _showDeliveryFeeDialog(menuItem),
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('Edit'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            // Categories and status
            const SizedBox(height: 12),
            Row(
              children: [
                // Categories
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    children: menuItem.categories.take(3).map((category) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade700,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                
                // Availability status
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: menuItem.isAvailable ? Colors.green.shade100 : Colors.red.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    menuItem.isAvailable ? 'Available' : 'Unavailable',
                    style: TextStyle(
                      fontSize: 12,
                      color: menuItem.isAvailable ? Colors.green.shade700 : Colors.red.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  void _showDeliveryFeeDialog(MenuItem menuItem) {
    final controller = TextEditingController(text: menuItem.deliveryFee.toString());
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Set Delivery Fee for ${menuItem.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Current delivery fee: ${Formatters.formatHungarianForint(menuItem.deliveryFee)}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'New Delivery Fee (HUF)',
                border: OutlineInputBorder(),
                prefixText: 'Ft ',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            Text(
              'Enter 0 for free delivery, or set a custom fee',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newFee = double.tryParse(controller.text);
              if (newFee != null && newFee >= 0) {
                _updateDeliveryFee(menuItem, newFee);
                Navigator.of(context).pop();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid delivery fee'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }
  
  void _updateDeliveryFee(MenuItem menuItem, double newFee) {
    final menuProvider = context.read<MenuProvider>();
    
    final updatedMenuItem = menuItem.copyWith(
      deliveryFee: newFee,
      updatedAt: DateTime.now(),
    );
    
    menuProvider.updateMenuItem(updatedMenuItem).then((_) {
      if (menuProvider.error == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delivery fee updated to ${Formatters.formatHungarianForint(newFee)}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update delivery fee: ${menuProvider.error}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }
  
  List<MenuItem> _filterAndSortMenuItems(List<MenuItem> menuItems) {
    var filtered = menuItems.where((item) {
      // Search filter
      final searchQuery = _searchController.text.toLowerCase();
      if (searchQuery.isNotEmpty) {
        if (!item.name.toLowerCase().contains(searchQuery) &&
            !item.description.toLowerCase().contains(searchQuery)) {
          return false;
        }
      }
      
      // Category filter
      if (_selectedCategory != 'All') {
        if (!item.categories.contains(_selectedCategory)) {
          return false;
        }
      }
      
      return true;
    }).toList();
    
    // Sort
    filtered.sort((a, b) {
      int comparison = 0;
      switch (_sortBy) {
        case 'name':
          comparison = a.name.compareTo(b.name);
          break;
        case 'price':
          comparison = a.price.compareTo(b.price);
          break;
        case 'deliveryFee':
          comparison = a.deliveryFee.compareTo(b.deliveryFee);
          break;
      }
      return _sortAscending ? comparison : -comparison;
    });
    
    return filtered;
  }
}








