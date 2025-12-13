import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/menu_provider.dart';
import '../../providers/auth_provider.dart';

class MenuItemFormScreen extends StatefulWidget {
  final MenuItem? menuItem;
  
  const MenuItemFormScreen({
    super.key,
    this.menuItem,
  });

  @override
  State<MenuItemFormScreen> createState() => _MenuItemFormScreenState();
}

class _MenuItemFormScreenState extends State<MenuItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _deliveryFeeController = TextEditingController();
  final _preparationTimeController = TextEditingController();
  final _allergensController = TextEditingController();
  
  List<String> _selectedCategories = [];
  bool _isAvailable = true;
  bool _isLoading = false;
  String? _error;
  
  final List<String> _availableCategories = [
    'Appetizers',
    'Main Course',
    'Desserts',
    'Beverages',
    'Salads',
    'Soups',
    'Pizza',
    'Pasta',
    'Burgers',
    'Sandwiches',
  ];
  
  @override
  void initState() {
    super.initState();
    if (widget.menuItem != null) {
      _populateForm();
    }
  }
  
  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _deliveryFeeController.dispose();
    _preparationTimeController.dispose();
    _allergensController.dispose();
    super.dispose();
  }
  
  void _populateForm() {
    final menuItem = widget.menuItem!;
    _nameController.text = menuItem.name;
    _descriptionController.text = menuItem.description;
    _priceController.text = menuItem.price.toString();
    _deliveryFeeController.text = menuItem.deliveryFee.toString();
    _preparationTimeController.text = menuItem.preparationTime.toString();
    _allergensController.text = menuItem.allergens.join(', ');
    _selectedCategories = List.from(menuItem.categories);
    _isAvailable = menuItem.isAvailable;
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.menuItem == null ? 'Add Menu Item' : 'Edit Menu Item'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          if (widget.menuItem != null)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _showDeleteDialog,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Basic Information Card
              _buildBasicInfoCard(),
              const SizedBox(height: 16),
              
              // Pricing and Delivery Fee Card
              _buildPricingCard(),
              const SizedBox(height: 16),
              
              // Categories Card
              _buildCategoriesCard(),
              const SizedBox(height: 16),
              
              // Additional Information Card
              _buildAdditionalInfoCard(),
              const SizedBox(height: 24),
              
              // Error message
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error, color: Colors.red.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              
              const SizedBox(height: 16),
              
              // Save button
              ElevatedButton(
                onPressed: _isLoading ? null : _saveMenuItem,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        widget.menuItem == null ? 'Add Menu Item' : 'Update Menu Item',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildBasicInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Basic Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            // Name
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Item Name *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.restaurant),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter item name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            
            // Description
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.description),
              ),
              maxLines: 3,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter description';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            
            // Availability
            Row(
              children: [
                const Text('Available: '),
                Switch(
                  value: _isAvailable,
                  onChanged: (value) {
                    setState(() {
                      _isAvailable = value;
                    });
                  },
                  activeColor: Colors.green,
                ),
                const SizedBox(width: 8),
                Text(
                  _isAvailable ? 'Yes' : 'No',
                  style: TextStyle(
                    color: _isAvailable ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildPricingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pricing & Delivery',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                // Price
                Expanded(
                  child: TextFormField(
                    controller: _priceController,
                    decoration: const InputDecoration(
                      labelText: 'Price (HUF) *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter price';
                      }
                      final price = double.tryParse(value);
                      if (price == null || price <= 0) {
                        return 'Please enter valid price';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 16),
                
                // Delivery Fee
                Expanded(
                  child: TextFormField(
                    controller: _deliveryFeeController,
                    decoration: const InputDecoration(
                      labelText: 'Delivery Fee (HUF)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.local_shipping),
                      helperText: '0 for free delivery',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value != null && value.isNotEmpty) {
                        final fee = double.tryParse(value);
                        if (fee == null || fee < 0) {
                          return 'Please enter valid delivery fee';
                        }
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Preparation Time
            TextFormField(
              controller: _preparationTimeController,
              decoration: const InputDecoration(
                labelText: 'Preparation Time (minutes)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.timer),
                helperText: 'Estimated time to prepare',
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value != null && value.isNotEmpty) {
                  final time = int.tryParse(value);
                  if (time == null || time <= 0) {
                    return 'Please enter valid preparation time';
                  }
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildCategoriesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Categories',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _availableCategories.map((category) {
                final isSelected = _selectedCategories.contains(category);
                return FilterChip(
                  label: Text(category),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedCategories.add(category);
                      } else {
                        _selectedCategories.remove(category);
                      }
                    });
                  },
                  selectedColor: Colors.orange.shade100,
                  checkmarkColor: Colors.orange.shade700,
                );
              }).toList(),
            ),
            
            if (_selectedCategories.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Please select at least one category',
                  style: TextStyle(
                    color: Colors.red.shade600,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildAdditionalInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Additional Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            // Allergens
            TextFormField(
              controller: _allergensController,
              decoration: const InputDecoration(
                labelText: 'Allergens (comma separated)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.warning),
                helperText: 'e.g., nuts, dairy, gluten',
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  void _showDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: Text('Are you sure you want to delete "${_nameController.text}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteMenuItem();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
  
  Future<void> _saveMenuItem() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    
    if (_selectedCategories.isEmpty) {
      setState(() {
        _error = 'Please select at least one category';
      });
      return;
    }
    
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final menuProvider = context.read<MenuProvider>();
      final price = double.parse(_priceController.text);
      final deliveryFee = double.tryParse(_deliveryFeeController.text) ?? 0.0;
      final preparationTime = int.tryParse(_preparationTimeController.text) ?? 15;
      final allergens = _allergensController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user == null) {
        setState(() {
          _error = 'User not authenticated';
        });
        return;
      }

      final menuItem = MenuItem(
        id: widget.menuItem?.id ?? '',
        restaurantId: authProvider.user!.id,
        name: _nameController.text,
        description: _descriptionController.text,
        price: price,
        deliveryFee: deliveryFee,
        categories: _selectedCategories,
        isAvailable: _isAvailable,
        allergens: allergens,
        preparationTime: preparationTime,
        createdAt: widget.menuItem?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      bool success;
      if (widget.menuItem == null) {
        success = await menuProvider.addMenuItem(menuItem);
      } else {
        await menuProvider.updateMenuItem(menuItem);
        success = menuProvider.error == null;
      }
      
      if (success) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.menuItem == null 
                  ? 'Menu item added successfully' 
                  : 'Menu item updated successfully',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() {
          _error = 'Failed to save menu item';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  Future<void> _deleteMenuItem() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final menuProvider = context.read<MenuProvider>();
      await menuProvider.deleteMenuItem(widget.menuItem!.id);
      
      if (menuProvider.error == null) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Menu item deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() {
          _error = 'Failed to delete menu item';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
}




