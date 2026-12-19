import 'package:cloud_functions/cloud_functions.dart';

/// The delivery fee and time for a cart, calculated by the Snako server from
/// the Google road distance (never typed by the store or the driver).
class DeliveryQuote {
  final String quoteId;
  final double fee;
  final double distanceKm;
  final double routeMin;
  final int prepMin;
  final int etaMin;
  final int stores;

  /// Pickup order of the stores; the first one's order carries the fee.
  final List<String> routeStoreIds;

  const DeliveryQuote({
    required this.quoteId,
    required this.fee,
    required this.distanceKm,
    required this.routeMin,
    required this.prepMin,
    required this.etaMin,
    required this.stores,
    required this.routeStoreIds,
  });

  factory DeliveryQuote.fromMap(Map<String, dynamic> m) => DeliveryQuote(
    quoteId: m['quoteId'] as String,
    fee: (m['fee'] as num).toDouble(),
    distanceKm: (m['distanceKm'] as num).toDouble(),
    routeMin: (m['routeMin'] as num?)?.toDouble() ?? 0,
    prepMin: (m['prepMin'] as num?)?.toInt() ?? 0,
    etaMin: (m['etaMin'] as num).toInt(),
    stores: (m['stores'] as num?)?.toInt() ?? 1,
    routeStoreIds: [
      for (final id in (m['routeStoreIds'] as List? ?? const [])) '$id',
    ],
  );

  /// The store whose order carries the delivery fee.
  String? get leadStoreId => routeStoreIds.isEmpty ? null : routeStoreIds.first;
}

class DeliveryQuoteService {
  DeliveryQuoteService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFunctions _functions;

  /// Throws [FirebaseFunctionsException] with a readable message when the
  /// address is too far, a store has no location, or there are too many stores.
  Future<DeliveryQuote> quote({
    required Iterable<String> storeIds,
    required double latitude,
    required double longitude,
  }) async {
    final result = await _functions.httpsCallable('quoteDelivery').call({
      'storeIds': storeIds.toSet().toList(),
      'lat': latitude,
      'lng': longitude,
    });
    return DeliveryQuote.fromMap(Map<String, dynamic>.from(result.data as Map));
  }
}
