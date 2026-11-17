import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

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
        title: Text(_tr('Menu Management')),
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
            return LoadingWidget(message: _tr('Loading menu items...'));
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
            return EmptyStateWidget(
              title: _tr('No menu items'),
              message: _tr('Add your first menu item to get started'),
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
                  leading:
                      menuItem.imageUrl != null && menuItem.imageUrl!.isNotEmpty
                          ? SizedBox(
                            width: 48,
                            height: 48,
                            child: ClipOval(
                              child: Image.network(
                                menuItem.imageUrl!,
                                fit: BoxFit.cover,
                                webHtmlElementStrategy:
                                    WebHtmlElementStrategy.prefer,
                                errorBuilder:
                                    (context, error, stackTrace) =>
                                        const CircleAvatar(
                                          child: Icon(Icons.fastfood),
                                        ),
                              ),
                            ),
                          )
                          : const CircleAvatar(child: Icon(Icons.fastfood)),
                  title: Text(menuItem.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(menuItem.description),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            Formatters.formatPrice(menuItem.price),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  menuItem.isAvailable
                                      ? SnakoColors.mintTea
                                      : SnakoColors.harissa,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _tr(
                                menuItem.isAvailable
                                    ? 'Available'
                                    : 'Unavailable',
                              ),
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
                  trailing: PopupMenuButton<String>(
                    itemBuilder:
                        (context) => [
                          PopupMenuItem(
                            value: 'share',
                            child: Row(
                              children: [
                                const Icon(Icons.share_outlined),
                                const SizedBox(width: 8),
                                Text(_tr('Share dish')),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'copy',
                            child: Row(
                              children: [
                                const Icon(Icons.copy_outlined),
                                const SizedBox(width: 8),
                                Text(_tr('Copy link')),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit),
                                SizedBox(width: 8),
                                Text(_tr('Edit')),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            child: Row(
                              children: [
                                Icon(
                                  menuItem.isAvailable
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _tr(menuItem.isAvailable ? 'Hide' : 'Show'),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: SnakoColors.harissa),
                                SizedBox(width: 8),
                                Text(
                                  _tr('Delete'),
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                    onSelected: (value) {
                      switch (value) {
                        case 'share':
                          _shareDish(menuItem);
                          break;
                        case 'copy':
                          _copyDishLink(menuItem);
                          break;
                        case 'edit':
                          Navigator.of(
                            context,
                          ).pushNamed('/add-menu-item', arguments: menuItem);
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

  Future<void> _shareDish(MenuItem menuItem) async {
    final message = AppStrings.format(
      context,
      'Try {dish} on Snako',
      values: {'dish': menuItem.name},
    );
    final subject = _tr('Share dish');
    try {
      await PublicShareProfileService().refreshMyProfile();
      if (!mounted) return;
      await ShareLinkService.share(
        context: context,
        link: ShareLinks.dish(
          restaurantId: menuItem.restaurantId,
          menuItemId: menuItem.id,
        ),
        message: message,
        subject: subject,
      );
    } catch (error) {
      _showLinkError(error);
    }
  }

  Future<void> _copyDishLink(MenuItem menuItem) async {
    try {
      await PublicShareProfileService().refreshMyProfile();
      final copied = await ShareLinkService.copy(
        ShareLinks.dish(
          restaurantId: menuItem.restaurantId,
          menuItemId: menuItem.id,
        ),
        context: context,
      );
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_tr('Link copied'))));
    } catch (error) {
      _showLinkError(error);
    }
  }

  void _showLinkError(Object error) {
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

  void _showDeleteDialog(
    BuildContext context,
    MenuProvider menuProvider,
    menuItem,
  ) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Delete Menu Item')),
            content: Text(
              AppStrings.format(
                context,
                'Are you sure you want to delete "{name}"?',
                values: {'name': menuItem.name},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  menuProvider.deleteMenuItem(menuItem.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.format(
                          context,
                          '{name} deleted',
                          values: {'name': menuItem.name},
                        ),
                      ),
                      backgroundColor: SnakoColors.harissa,
                    ),
                  );
                },
                child: Text(
                  _tr('Delete'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
    );
  }
}
