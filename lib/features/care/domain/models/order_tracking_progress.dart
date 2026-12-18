import 'care_models.dart';

const List<String> orderTrackingSteps = [
  'Order placed',
  'Preparing',
  'Picked up',
  'Out for delivery',
  'Delivered',
];

class OrderTrackingProgress {
  final int currentIndex;
  final String carrierStatus;
  final bool isCancelled;

  const OrderTrackingProgress({
    required this.currentIndex,
    required this.carrierStatus,
    required this.isCancelled,
  });
}

/// Converts Shiprocket scan text and the saved order state into stable steps.
/// Provider wording varies by courier, so matching is deliberately tolerant.
OrderTrackingProgress resolveOrderTrackingProgress(
  CareOrder order,
  CareOrderTracking? tracking,
) {
  final orderStatus = order.status.trim().toLowerCase();
  if (orderStatus == 'cancelled' ||
      orderStatus == 'canceled' ||
      orderStatus == 'refunded') {
    return OrderTrackingProgress(
      currentIndex: -1,
      carrierStatus: order.status,
      isCancelled: true,
    );
  }

  final latestEventStatus = tracking != null && tracking.events.isNotEmpty
      ? tracking.events.first.status.trim()
      : '';
  final providerStatus = tracking?.currentStatus.trim().isNotEmpty == true
      ? tracking!.currentStatus.trim()
      : latestEventStatus.isNotEmpty
      ? latestEventStatus
      : (order.shiprocketStatus ?? '').trim().isNotEmpty
      ? order.shiprocketStatus!.trim()
      : order.status.trim();
  final status = providerStatus
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ');

  final negative = RegExp(
    r'\b(undelivered|un delivered|not delivered|rto|return|returned|failed|cancelled|canceled|lost)\b',
  ).hasMatch(status);
  var currentIndex = 0;
  if (negative) {
    currentIndex = orderStatus == 'shipped' ? 2 : 0;
  } else if (status == 'delivered' || status == 'shipment delivered') {
    currentIndex = 4;
  } else if (status.contains('out for delivery') || status == 'ofd') {
    currentIndex = 3;
  } else if (status.contains('transit') ||
      status.contains('picked up') ||
      status.contains('pickup done') ||
      status.contains('reached hub') ||
      status.contains('departed') ||
      status.contains('arrived at')) {
    currentIndex = 2;
  } else if (status.contains('prepar') ||
      status.contains('manifest') ||
      status.contains('pickup scheduled') ||
      status.contains('shipment created') ||
      order.status.toLowerCase() == 'preparing') {
    currentIndex = 1;
  } else if (order.status.toLowerCase() == 'shipped') {
    currentIndex = 2;
  } else if (order.status.toLowerCase() == 'delivered') {
    currentIndex = 4;
  }

  return OrderTrackingProgress(
    currentIndex: currentIndex,
    carrierStatus: providerStatus,
    isCancelled: false,
  );
}
