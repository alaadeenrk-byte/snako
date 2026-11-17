import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Driver scans the store's pickup code or the customer's delivery code.
/// The code can also be typed. Without a code, the driver can still confirm
/// with a reason; the order is then flagged for review.
class HandoverScanScreen extends StatefulWidget {
  final String orderId;
  final HandoverStage stage;

  const HandoverScanScreen({
    super.key,
    required this.orderId,
    required this.stage,
  });

  /// Returns true when the handover was confirmed.
  static Future<bool> open(
    BuildContext context, {
    required String orderId,
    required HandoverStage stage,
  }) async {
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => HandoverScanScreen(orderId: orderId, stage: stage),
      ),
    );
    return confirmed ?? false;
  }

  @override
  State<HandoverScanScreen> createState() => _HandoverScanScreenState();
}

class _HandoverScanScreenState extends State<HandoverScanScreen> {
  final _service = HandoverService();
  final _codeController = TextEditingController();
  final _scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _submitting = false;
  bool _showCamera = true;
  String? _error;

  bool get _isPickup => widget.stage == HandoverStage.pickup;

  @override
  void dispose() {
    _codeController.dispose();
    _scanner.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_submitting) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final code = HandoverService.codeFrom(raw, orderId: widget.orderId);
      if (code != null) {
        _submit(code: code);
        return;
      }
      setState(
        () =>
            _error = AppStrings.translate(
              context,
              'This QR code is not for this order.',
            ),
      );
    }
  }

  Future<void> _submit({
    String? code,
    bool withoutCode = false,
    String? reason,
  }) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _service.confirm(
        widget.orderId,
        widget.stage,
        code: code,
        withoutCode: withoutCode,
        reason: reason,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = HandoverService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _submitTyped() {
    final code = HandoverService.codeFrom(_codeController.text);
    if (code == null) {
      setState(
        () => _error = AppStrings.translate(context, 'Enter the 6-digit code.'),
      );
      return;
    }
    _submit(code: code);
  }

  Future<void> _confirmWithoutCode() async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(
              AppStrings.translate(dialogContext, 'Confirm without a code'),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.translate(
                    dialogContext,
                    'Use this only if the code cannot be shown. Snako will review this order.',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: AppStrings.translate(dialogContext, 'Reason'),
                    hintText: AppStrings.translate(
                      dialogContext,
                      'e.g. customer phone is off',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(AppStrings.translate(dialogContext, 'Cancel')),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.of(
                      dialogContext,
                    ).pop(reasonController.text.trim()),
                child: Text(AppStrings.translate(dialogContext, 'Confirm')),
              ),
            ],
          ),
    );
    reasonController.dispose();
    if (reason == null || !mounted) return;
    if (reason.length < 5) {
      setState(
        () =>
            _error = AppStrings.translate(
              context,
              'Explain why there is no code.',
            ),
      );
      return;
    }
    _submit(withoutCode: true, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppStrings.translate(
            context,
            _isPickup ? 'Scan pickup code' : 'Scan delivery code',
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              AppStrings.translate(
                context,
                _isPickup
                    ? 'Ask the store to open the order and tap "Pickup code", then scan it.'
                    : 'Ask the customer to tap "Show my delivery code" in the Snako app, then scan it.',
              ),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            if (_showCamera)
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: MobileScanner(
                    controller: _scanner,
                    onDetect: _onDetect,
                    errorBuilder:
                        (context, error, child) => Container(
                          color: Colors.black,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            AppStrings.translate(
                              context,
                              'Camera is not available. Type the code below.',
                            ),
                            style: const TextStyle(color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                        ),
                  ),
                ),
              ),
            TextButton.icon(
              onPressed: () => setState(() => _showCamera = !_showCamera),
              icon: Icon(
                _showCamera ? Icons.videocam_off : Icons.qr_code_scanner,
              ),
              label: Text(
                AppStrings.translate(
                  context,
                  _showCamera ? 'Hide camera' : 'Scan with camera',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.translate(context, 'Or type the 6-digit code'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    maxLength: 7,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 6,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      hintText: '000 000',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _submitTyped(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submitTyped,
                  child:
                      _submitting
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Text(AppStrings.translate(context, 'Confirm')),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: _submitting ? null : _confirmWithoutCode,
              style: OutlinedButton.styleFrom(
                foregroundColor: SnakoColors.harissa,
              ),
              child: Text(
                AppStrings.translate(context, 'No code? Confirm without it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
