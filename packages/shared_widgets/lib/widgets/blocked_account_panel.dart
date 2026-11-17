import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/snako_theme.dart';

const _supportEmail = 'deen@enginex.ink';
const _supportWhatsApp = '213674319157';
const _maxBlocks = 3;

/// Shown to a blocked partner or driver: how many blocks they have (the third
/// one bans the account for good), a button to correct their information and
/// add photos, and ways to contact Snako if they think the block is wrong.
class BlockedAccountPanel extends StatelessWidget {
  final User user;

  /// Called after the corrected information was accepted.
  final VoidCallback onResubmitted;

  const BlockedAccountPanel({
    super.key,
    required this.user,
    required this.onResubmitted,
  });

  String _tr(BuildContext context, String text) =>
      AppStrings.translate(context, text);

  Future<void> _email() async {
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      queryParameters: {
        'subject': 'Snako account blocked (${user.id.substring(0, 8)})',
      },
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _whatsApp() async {
    final text = Uri.encodeComponent(
      'Snako account blocked: ${user.name} (${user.id.substring(0, 8)})',
    );
    await launchUrl(
      Uri.parse('https://wa.me/$_supportWhatsApp?text=$text'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = user.blockCount.clamp(1, _maxBlocks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: SnakoColors.harissa.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              AppStrings.format(
                context,
                'Block {count} of {max}. A third block deletes your account for good and your email and phone can never be used on Snako again.',
                values: {'count': '$count', 'max': '$_maxBlocks'},
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          icon: const Icon(Icons.edit_note),
          label: Text(_tr(context, 'Correct my information')),
          onPressed: () async {
            final done = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => CorrectAccountInfoScreen(user: user),
              ),
            );
            if (done == true) onResubmitted();
          },
        ),
        const SizedBox(height: 16),
        Text(
          _tr(context, 'Think we made a mistake? Contact us:'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.email_outlined),
                label: const Text(_supportEmail),
                onPressed: _email,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                ),
                icon: const Icon(Icons.chat),
                label: const Text('WhatsApp'),
                onPressed: _whatsApp,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Form where a blocked partner or driver enters their real information and
/// adds photos of their store or vehicle. Sending it reactivates the account;
/// the Snako team then checks it again.
class CorrectAccountInfoScreen extends StatefulWidget {
  final User user;

  const CorrectAccountInfoScreen({super.key, required this.user});

  @override
  State<CorrectAccountInfoScreen> createState() =>
      _CorrectAccountInfoScreenState();
}

class _CorrectAccountInfoScreenState extends State<CorrectAccountInfoScreen> {
  static const _maxPhotos = 6;
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone);
  late final _vehicle = TextEditingController(
    text: widget.user.vehicleType ?? '',
  );
  late final _license = TextEditingController(
    text: widget.user.licenseNumber ?? '',
  );
  final List<XFile> _photos = [];
  bool _sending = false;

  bool get _isDriver => widget.user.userType == UserType.driver;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _vehicle.dispose();
    _license.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    final picked = await ImagePicker().pickMultiImage(
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _photos.addAll(picked.take(_maxPhotos - _photos.length));
    });
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final storage = StorageService();
      final urls = <String>[];
      for (final photo in _photos) {
        urls.add(
          await storage.uploadImage(
            imageFile: photo,
            folder: 'review_photos/${widget.user.id}',
          ),
        );
      }
      await AuthService().resubmitAccountInfo(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        vehicleType: _isDriver ? _vehicle.text.trim() : null,
        licenseNumber: _isDriver ? _license.text.trim() : null,
        photos: urls,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              'Thank you. Your account works again while our team checks it.',
            ),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: SnakoColors.harissa,
          content: Text(_tr(error.toString().replaceFirst('Exception: ', ''))),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String? _required(String? value) =>
      (value ?? '').trim().length < 2 ? _tr('This field is required') : null;

  @override
  Widget build(BuildContext context) {
    final photoHint =
        _isDriver
            ? 'Add clear photos of your vehicle (with its plate) and of your license.'
            : 'Add clear photos of your store: the front with its sign, and the inside.';
    return Scaffold(
      appBar: AppBar(title: Text(_tr('Correct my information'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _tr(
                  'Enter your real information. False information again can lead to a permanent ban.',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: _tr(_isDriver ? 'Full name' : 'Store owner name'),
                  border: const OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: _tr('Phone number'),
                  hintText: '0XXXXXXXXX',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                  return digits.length < 9 || digits.length > 13
                      ? _tr('Enter a valid phone number.')
                      : null;
                },
              ),
              if (_isDriver) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vehicle,
                  decoration: InputDecoration(
                    labelText: _tr('Vehicle type'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _license,
                  decoration: InputDecoration(
                    labelText: _tr('License number'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: _required,
                ),
              ],
              const SizedBox(height: 20),
              Text(
                _tr('Photos'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(_tr(photoHint)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < _photos.length; i++)
                    Chip(
                      avatar: const Icon(Icons.image, size: 18),
                      label: Text('${i + 1}'),
                      onDeleted:
                          _sending
                              ? null
                              : () => setState(() => _photos.removeAt(i)),
                    ),
                  if (_photos.length < _maxPhotos)
                    ActionChip(
                      avatar: const Icon(Icons.add_a_photo, size: 18),
                      label: Text(_tr('Add photos')),
                      onPressed: _sending ? null : _addPhotos,
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _sending ? null : _send,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_tr(_sending ? 'Sending…' : 'Send')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
