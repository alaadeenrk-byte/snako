import 'package:flutter/material.dart';
import '../../widgets/drink_choices_editor.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';

class AddMenuItemScreen extends StatefulWidget {
  const AddMenuItemScreen({super.key});

  @override
  State<AddMenuItemScreen> createState() => _AddMenuItemScreenState();
}

class _AddMenuItemScreenState extends State<AddMenuItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  String _selectedCategory = 'Main Course';

  // Available food categories
  final List<String> _categories = [
    'Appetizers',
    'Main Course',
    'Pizza',
    'Burger',
    'Asian',
    'Italian',
    'Mexican',
    'Dessert',
    'Beverages',
    'Healthy',
    'Fast Food',
    'Seafood',
    'Vegetarian',
    'Vegan',
    'Other',
  ];

  bool _isAvailable = true;

  /// Drinks the store has, ticked for a dish in the Beverages category.
  final Set<String> _drinks = {};
  bool _isEditMode = false;
  bool _routeArgumentsInitialized = false;
  MenuItem? _editingMenuItem;
  // Up to 3 photos: ones already saved (url) and newly picked ones (file).
  static const _maxPhotos = 3;
  final List<_DishPhoto> _photos = [];
  bool _photosLoaded = false;
  bool _saving = false;

  /// Starts from the photos the dish already has (when editing).
  void _loadPhotos() {
    if (_photosLoaded) return;
    _photosLoaded = true;
    for (final url in _editingMenuItem?.images ?? const <String>[]) {
      _photos.add(_DishPhoto(url: url));
    }
  }

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeArgumentsInitialized) return;
    _routeArgumentsInitialized = true;

    final menuItem = ModalRoute.of(context)?.settings.arguments as MenuItem?;
    if (menuItem == null) return;

    _isEditMode = true;
    _editingMenuItem = menuItem;
    _nameController.text = menuItem.name;
    _descriptionController.text = menuItem.description;
    _priceController.text = menuItem.price.toString();
    _selectedCategory =
        menuItem.categories.isNotEmpty
            ? menuItem.categories.first
            : 'Main Course';
    _isAvailable = menuItem.isAvailable;
    _drinks.addAll(menuItem.drinkOptions);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final free = _maxPhotos - _photos.length;
    if (free <= 0) return;
    // Downscaled so photos stay well under the 5 MB storage limit.
    final picked = await ImagePicker().pickMultiImage(
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked.isEmpty) return;
    final added = <_DishPhoto>[];
    for (final file in picked.take(free)) {
      added.add(_DishPhoto(file: file, bytes: await file.readAsBytes()));
    }
    if (!mounted) return;
    setState(() => _photos.addAll(added));
    if (picked.length > free) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('A dish can have up to 3 photos.'))),
      );
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final menuProvider = Provider.of<MenuProvider>(context, listen: false);

    try {
      setState(() => _saving = true);
      // Upload the new photos; keep the ones already saved, in order.
      final imageUrls = <String>[];
      for (final photo in _photos) {
        imageUrls.add(
          photo.url ??
              await StorageService().uploadMenuItemImage(
                imageFile: photo.file!,
                restaurantId: authProvider.user!.id,
                itemName: _nameController.text.trim(),
              ),
        );
      }
      final String? imageUrl = imageUrls.isEmpty ? null : imageUrls.first;

      final menuItem = MenuItem(
        id: _isEditMode ? _editingMenuItem!.id : '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        price: double.parse(_priceController.text),
        categories: [_selectedCategory],
        imageUrl: imageUrl,
        imageUrls: imageUrls,
        isAvailable: _isAvailable,
        drinkOptions:
            _selectedCategory == 'Beverages'
                ? drinkChoiceOrder(_drinks)
                : const [],
        restaurantId: authProvider.user!.id,
        createdAt: _isEditMode ? _editingMenuItem!.createdAt : DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (_isEditMode) {
        final updated = await menuProvider.updateMenuItem(menuItem);
        if (!updated) {
          throw Exception(menuProvider.error ?? 'Failed to update menu item');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('Menu item updated successfully')),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      } else {
        final added = await menuProvider.addMenuItem(menuItem);
        if (!added) {
          throw Exception(menuProvider.error ?? 'Failed to add menu item');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('Menu item added successfully')),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error: {error}',
                values: {'error': e.toString()},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _loadPhotos();
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr(_isEditMode ? 'Edit Menu Item' : 'Add Menu Item')),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Section
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        _tr('Item Image'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _tr('Up to 3 photos. The first one is the main photo.'),
                        style: const TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (var i = 0; i < _photos.length; i++)
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 96,
                                    height: 96,
                                    child:
                                        _photos[i].bytes != null
                                            ? Image.memory(
                                              _photos[i].bytes!,
                                              fit: BoxFit.cover,
                                            )
                                            : Image.network(
                                              _photos[i].url!,
                                              fit: BoxFit.cover,
                                              webHtmlElementStrategy:
                                                  WebHtmlElementStrategy.prefer,
                                            ),
                                  ),
                                ),
                                if (i == 0)
                                  Positioned(
                                    left: 4,
                                    bottom: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        _tr('Main'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  right: -8,
                                  top: -8,
                                  child: IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: SnakoColors.harissa,
                                      minimumSize: const Size(28, 28),
                                      padding: EdgeInsets.zero,
                                    ),
                                    tooltip: _tr('Remove photo'),
                                    iconSize: 16,
                                    onPressed:
                                        _saving
                                            ? null
                                            : () => setState(
                                              () => _photos.removeAt(i),
                                            ),
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (_photos.length < _maxPhotos)
                            InkWell(
                              onTap: _saving ? null : _pickImage,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.add_photo_alternate,
                                      size: 30,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_photos.length}/$_maxPhotos',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Basic Information
              Text(
                _tr('Basic Information'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // Name Field
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: _tr('Item Name'),
                  prefixIcon: Icon(Icons.fastfood),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _tr('Please enter item name');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Description Field
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: _tr('Description'),
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _tr('Please enter description');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Price Field
              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _tr('Price (DZD)'),
                  prefixIcon: Icon(SnakoIcons.dinar),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _tr('Please enter price');
                  }
                  if (double.tryParse(value) == null) {
                    return _tr('Please enter a valid price');
                  }
                  if (double.parse(value) <= 0) {
                    return _tr('Price must be greater than 0');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Category Selection
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr('Category'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.category),
                          border: OutlineInputBorder(),
                        ),
                        items:
                            _categories.map((category) {
                              return DropdownMenuItem<String>(
                                value: category,
                                child: Text(_tr(category)),
                              );
                            }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedCategory = value!;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return _tr('Please select a category');
                          }
                          return null;
                        },
                      ),
                      // Drinks: tick the ones the store has; the customer
                      // ticks the ones they want.
                      if (_selectedCategory == 'Beverages') ...[
                        const SizedBox(height: 16),
                        DrinkChoicesEditor(
                          selected: _drinks,
                          onChanged: () => setState(() {}),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Availability Switch
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.visibility),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _tr('Availability'),
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              _tr(
                                _isAvailable
                                    ? 'Available for order'
                                    : 'Hidden from customers',
                              ),
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isAvailable,
                        onChanged: (value) {
                          setState(() {
                            _isAvailable = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Save Button
              Consumer<MenuProvider>(
                builder: (context, menuProvider, child) {
                  return CustomButton(
                    text: _tr(
                      _isEditMode ? 'Update Menu Item' : 'Add Menu Item',
                    ),
                    onPressed: menuProvider.isLoading ? null : _handleSave,
                    isLoading: menuProvider.isLoading,
                    isFullWidth: true,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One photo of a dish in the form: already saved ([url]) or just picked.
class _DishPhoto {
  final String? url;
  final XFile? file;
  final Uint8List? bytes;
  const _DishPhoto({this.url, this.file, this.bytes});
}
