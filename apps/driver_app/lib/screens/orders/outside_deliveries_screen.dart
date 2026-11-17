import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Deliveries for stores or customers who are not on Snako yet. The driver
/// shows a QR code; the store (at pickup) and the customer (at delivery) scan
/// it with any phone camera, confirm the handover on a web page, and are
/// invited to join Snako with the driver's referral link.
class OutsideDeliveriesScreen extends StatelessWidget {
  const OutsideDeliveriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Outside deliveries')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: Text(AppStrings.translate(context, 'New delivery')),
      ),
      body:
          uid == null
              ? const SizedBox.shrink()
              : StreamBuilder<List<DriverJob>>(
                stream: HandoverService().watchDriverJobs(uid),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        HandoverService.errorMessage(snapshot.error!),
                      ),
                    );
                  }
                  final jobs = snapshot.data;
                  if (jobs == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            AppStrings.translate(
                              context,
                              'Delivering for a store or customer not on Snako? Create a delivery here. At the store, show the pickup QR code; at the door, show the delivery QR code. They scan it with their phone camera to confirm, and get a link to join Snako.',
                            ),
                          ),
                        ),
                      ),
                      if (jobs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            AppStrings.translate(
                              context,
                              'No outside deliveries yet.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final job in jobs)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              job.deliveryConfirmed
                                  ? Icons.check_circle
                                  : job.pickupConfirmed
                                  ? Icons.delivery_dining
                                  : Icons.storefront,
                              color:
                                  job.deliveryConfirmed
                                      ? SnakoColors.mintTea
                                      : SnakoColors.harissa,
                            ),
                            title: Text(job.storeName),
                            subtitle: Text(
                              [
                                if (job.customerName.isNotEmpty)
                                  job.customerName,
                                AppStrings.translate(
                                  context,
                                  job.deliveryConfirmed
                                      ? 'Delivered'
                                      : job.pickupConfirmed
                                      ? 'Picked up'
                                      : 'Waiting for pickup',
                                ),
                              ].join(' · '),
                            ),
                            trailing: const Icon(Icons.qr_code_2),
                            onTap: () => _showCodes(context, job),
                          ),
                        ),
                    ],
                  );
                },
              ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final store = TextEditingController();
    final customer = TextEditingController();
    final note = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(AppStrings.translate(dialogContext, 'New delivery')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: store,
                    decoration: InputDecoration(
                      labelText: AppStrings.translate(
                        dialogContext,
                        'Store name',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customer,
                    decoration: InputDecoration(
                      labelText: AppStrings.translate(
                        dialogContext,
                        'Customer name (optional)',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: note,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: AppStrings.translate(
                        dialogContext,
                        'Note (optional)',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(AppStrings.translate(dialogContext, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(AppStrings.translate(dialogContext, 'Create')),
              ),
            ],
          ),
    );
    if (created == true && context.mounted) {
      try {
        await HandoverService().createDriverJob(
          storeName: store.text,
          customerName: customer.text,
          note: note.text,
        );
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(HandoverService.errorMessage(error))),
          );
        }
      }
    }
    store.dispose();
    customer.dispose();
    note.dispose();
  }

  void _showCodes(BuildContext context, DriverJob job) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (sheetContext) => DefaultTabController(
            length: 2,
            initialIndex: job.pickupConfirmed ? 1 : 0,
            child: SafeArea(
              child: SizedBox(
                height: 520,
                child: Column(
                  children: [
                    Text(
                      job.storeName,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                    TabBar(
                      tabs: [
                        Tab(
                          text: AppStrings.translate(
                            sheetContext,
                            'Pickup (store)',
                          ),
                        ),
                        Tab(
                          text: AppStrings.translate(
                            sheetContext,
                            'Delivery (customer)',
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _JobCode(
                            link: job.pickupUrl,
                            confirmed: job.pickupConfirmed,
                            hint:
                                'The store scans this with its phone camera to confirm it handed you the order.',
                          ),
                          _JobCode(
                            link: job.deliveryUrl,
                            confirmed: job.deliveryConfirmed,
                            hint:
                                'The customer scans this with their phone camera to confirm they received the order.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _JobCode extends StatelessWidget {
  final Uri link;
  final bool confirmed;
  final String hint;

  const _JobCode({
    required this.link,
    required this.confirmed,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (confirmed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Chip(
                avatar: const Icon(Icons.check, color: SnakoColors.mintTea),
                label: Text(AppStrings.translate(context, 'Confirmed')),
              ),
            ),
          LinkQrCode(link: link, size: 220),
          const SizedBox(height: 12),
          Text(
            AppStrings.translate(context, hint),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
