import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

import 'video_help.dart';

class AffiliateProgramCard extends StatefulWidget {
  final String userId;
  final VoidCallback onShare;

  const AffiliateProgramCard({
    required this.userId,
    required this.onShare,
    super.key,
  });

  @override
  State<AffiliateProgramCard> createState() => _AffiliateProgramCardState();
}

class _AffiliateProgramCardState extends State<AffiliateProgramCard> {
  final _service = AffiliateProgramService();
  bool _isJoining = false;
  String? _error;

  Future<void> _join() async {
    setState(() {
      _isJoining = true;
      _error = null;
    });
    try {
      await _service.joinProgram();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<AffiliateMember?>(
          stream: _service.watchMember(widget.userId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildError(
                AppStrings.format(
                  context,
                  'Could not load affiliate details: {error}',
                  values: {'error': snapshot.error.toString()},
                ),
              );
            }

            final member = snapshot.data;
            if (snapshot.connectionState == ConnectionState.waiting &&
                member == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(context, 'Affiliate Program'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const VideoHelpButton(
                  label: 'Watch how the affiliate program works',
                  url: SnakoVideos.affiliate,
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.translate(
                    context,
                    'Join for free and share driver or restaurant registration links. Approved driver and restaurant accounts count once. Customer-app shares are free and do not count.',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.translate(
                    context,
                    'When subscriptions launch, commission is 40% of collected monthly subscription payments for up to 18 months, starting with the first paid month. Cancelled months earn nothing; refunds are deducted from the next payout. Payouts are handled outside the app.',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.translate(
                    context,
                    'Commission payouts are not active yet. Your approved referrals are being counted.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (member == null)
                  FilledButton.icon(
                    onPressed: _isJoining ? null : _join,
                    icon:
                        _isJoining
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.group_add_outlined),
                    label: Text(
                      AppStrings.translate(context, 'Join the program'),
                    ),
                  )
                else ...[
                  _counter(
                    context,
                    'Successful registrations',
                    member.approvedRegistrations,
                  ),
                  _counter(
                    context,
                    'Pending approvals',
                    member.pendingRegistrations,
                  ),
                  _counter(context, 'Restaurants', member.approvedRestaurants),
                  _counter(context, 'Drivers', member.approvedDrivers),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.format(
                      context,
                      'Affiliate place {number} of 1,000',
                      values: {'number': member.memberNumber.toString()},
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: widget.onShare,
                    icon: const Icon(Icons.share_outlined),
                    label: Text(
                      AppStrings.translate(context, 'Share an invite'),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.translate(context, _error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _counter(BuildContext context, String label, int value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(AppStrings.translate(context, label))),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}
