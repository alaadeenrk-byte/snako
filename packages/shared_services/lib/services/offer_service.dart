import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_utils/shared_utils.dart' show Formatters;

/// A store's discount: a percentage or an amount off the food price, for a
/// time window or open-ended, optionally from a minimum order.
class StoreOffer {
  final String id;
  final String restaurantId;
  final String restaurantName;
  final String title;
  final String? description;

  /// 'percent' or 'amount'.
  final String discountType;
  final double value;
  final double minOrder;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool active;

  const StoreOffer({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.title,
    this.description,
    required this.discountType,
    required this.value,
    this.minOrder = 0,
    this.startsAt,
    this.endsAt,
    this.active = true,
  });

  factory StoreOffer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    DateTime? time(Object? v) => v is Timestamp ? v.toDate() : null;
    return StoreOffer(
      id: doc.id,
      restaurantId: d['restaurantId'] as String? ?? '',
      restaurantName: d['restaurantName'] as String? ?? '',
      title: d['title'] as String? ?? '',
      description: d['description'] as String?,
      discountType: d['discountType'] == 'percent' ? 'percent' : 'amount',
      value: (d['value'] as num?)?.toDouble() ?? 0,
      minOrder: (d['minOrder'] as num?)?.toDouble() ?? 0,
      startsAt: time(d['startsAt']),
      endsAt: time(d['endsAt']),
      active: d['active'] != false,
    );
  }

  bool get isRunning {
    final now = DateTime.now();
    return active &&
        (startsAt == null || !startsAt!.isAfter(now)) &&
        (endsAt == null || endsAt!.isAfter(now));
  }

  bool get isScheduled =>
      active && startsAt != null && startsAt!.isAfter(DateTime.now());

  /// Amount taken off a food price of [subtotal] (0 when below the minimum).
  double discountFor(double subtotal) {
    if (!isRunning || subtotal <= 0 || subtotal < minOrder) return 0;
    final off = discountType == 'percent' ? subtotal * value / 100 : value;
    return off > subtotal ? subtotal : (off * 100).roundToDouble() / 100;
  }

  /// Short label like "-20%" or "-300 DZD".
  String get badge =>
      discountType == 'percent'
          ? '-${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}%'
          : '-${Formatters.formatPrice(value)}';
}

/// Store offers (partner app creates them, customers see and use them).
class OfferService {
  OfferService._();

  static final _offers = FirebaseFirestore.instance.collection('offers');

  /// All offers of one store, newest first.
  static Stream<List<StoreOffer>> forStore(String restaurantId) => _offers
      .where('restaurantId', isEqualTo: restaurantId)
      .snapshots()
      .map((snap) {
        final list = snap.docs.map(StoreOffer.fromDoc).toList();
        list.sort(
          (a, b) => (b.startsAt ?? DateTime(2000)).compareTo(
            a.startsAt ?? DateTime(2000),
          ),
        );
        return list;
      });

  /// Every offer running right now, in all stores.
  static Stream<List<StoreOffer>> running() => _offers.snapshots().map(
    (snap) =>
        snap.docs
            .map(StoreOffer.fromDoc)
            .where((offer) => offer.isRunning)
            .toList(),
  );

  /// Offers a customer can use right now at this store.
  static Stream<List<StoreOffer>> runningForStore(String restaurantId) =>
      forStore(restaurantId).map(
        (list) => list.where((offer) => offer.isRunning).toList(),
      );

  /// Running offers for these stores, for the cart.
  static Future<Map<String, List<StoreOffer>>> runningForStores(
    Iterable<String> restaurantIds,
  ) async {
    final result = <String, List<StoreOffer>>{};
    final ids = restaurantIds.where((id) => id.isNotEmpty).toSet().toList();
    for (var i = 0; i < ids.length; i += 10) {
      final end = i + 10 > ids.length ? ids.length : i + 10;
      final snap =
          await _offers.where('restaurantId', whereIn: ids.sublist(i, end)).get();
      for (final offer in snap.docs.map(StoreOffer.fromDoc)) {
        if (offer.isRunning) {
          result.putIfAbsent(offer.restaurantId, () => []).add(offer);
        }
      }
    }
    return result;
  }

  /// The offer that takes the most off [subtotal], if any applies.
  static StoreOffer? best(List<StoreOffer> offers, double subtotal) {
    StoreOffer? best;
    for (final offer in offers) {
      if (offer.discountFor(subtotal) > (best?.discountFor(subtotal) ?? 0)) {
        best = offer;
      }
    }
    return best;
  }

  static Future<void> create({
    required String restaurantId,
    required String restaurantName,
    required String title,
    String? description,
    required String discountType,
    required double value,
    double minOrder = 0,
    DateTime? startsAt,
    DateTime? endsAt,
  }) => _offers.add({
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'title': title,
    if (description != null && description.isNotEmpty)
      'description': description,
    'discountType': discountType,
    'value': value,
    'minOrder': minOrder,
    'startsAt': startsAt != null ? Timestamp.fromDate(startsAt) : null,
    'endsAt': endsAt != null ? Timestamp.fromDate(endsAt) : null,
    'active': true,
    'createdAt': FieldValue.serverTimestamp(),
  });

  static Future<void> setActive(String offerId, bool active) =>
      _offers.doc(offerId).update({'active': active});

  static Future<void> delete(String offerId) => _offers.doc(offerId).delete();
}

/// Reasons for cancelled / unanswered orders, and a store's special price.
class OrderExtrasService {
  OrderExtrasService._();

  static HttpsCallable _call(String name) =>
      FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable(name);

  /// [kind]: customer_cancel, store_cancel or store_no_answer.
  static Future<void> submitReason({
    required String orderId,
    required String kind,
    required String reason,
  }) async {
    try {
      await _call('submitCancellationReason').call({
        'orderId': orderId,
        'kind': kind,
        'reason': reason,
      });
    } on FirebaseFunctionsException catch (error) {
      throw Exception(error.message ?? 'Could not send the reason.');
    }
  }

  /// The store's new food price and delivery fee for one order (lower only).
  static Future<double> setSpecialPrice({
    required String orderId,
    required double subtotal,
    required double deliveryFee,
    String? note,
  }) async {
    try {
      final result = await _call('setOrderSpecialPrice').call({
        'orderId': orderId,
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });
      return ((result.data as Map)['total'] as num).toDouble();
    } on FirebaseFunctionsException catch (error) {
      throw Exception(error.message ?? 'Could not set the special price.');
    }
  }
}
