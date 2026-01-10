import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';
import 'add_menu_item_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.of(context).pushNamed('/add-menu-item');
            },
          ),
        ],
      ),
      body: Consumer2<AuthProvider, MenuProvider>(
        builder: (context, authProvider, menuProvider, child) {
          if (menuProvider.isLoading) {
            return const LoadingWidget(message: 'Loading menu items...');
          }

          if (menuProvider.error != null) {
            return CustomErrorWidget(
              message: menuProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  menuProvider.loadMenuItems(authProvider.user!.id);
                }
              },
            );
          }

          if (menuProvider.menuItems.isEmpty) {
            return const EmptyStateWidget(
              title: 'No menu items',
              message: 'Add your first menu item to get started',
              icon: Icons.restaurant_menu,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: menuProvider.menuItems.length,
            itemBuilder: (context, index) {
              final menuItem = menuProvider.menuItems[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: menuItem.imageUrl != null
                        ? NetworkImage(menuItem.imageUrl!)
                        : null,
                    child: menuItem.imageUrl == null
                        ? const Icon(Icons.fastfood)
                        : null,
                  ),
                  title: Text(menuItem.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(menuItem.description),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            Formatters.formatHungarianForint(menuItem.price),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: menuItem.isAvailable ? Colors.green : Colors.red,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              menuItem.isAvailable ? 'Available' : 'Unavailable',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: const Row(
                          children: [
                            Icon(Icons.edit),
                            SizedBox(width: 8),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Row(
                          children: [
                            Icon(menuItem.isAvailable ? Icons.visibility_off : Icons.visibility),
                            const SizedBox(width: 8),
                            Text(menuItem.isAvailable ? 'Hide' : 'Show'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: const Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Delete', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          Navigator.of(context).pushNamed(
                            '/add-menu-item',
                            arguments: menuItem,
                          );
                          break;
                        case 'toggle':
                          menuProvider.toggleMenuItemAvailability(menuItem.id);
                          break;
                        case 'delete':
                          _showDeleteDialog(context, menuProvider, menuItem);
                          break;
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, MenuProvider menuProvider, menuItem) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: Text('Are you sure you want to delete "${menuItem.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              menuProvider.deleteMenuItem(menuItem.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${menuItem.name} deleted'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}




























































