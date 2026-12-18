import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/payment_result_sheet.dart';
import '../../../../core/widgets/refund_destination_sheet.dart';
import '../../domain/models/care_models.dart';
import '../viewmodels/care_cubit.dart';
import '../viewmodels/care_state.dart';
import '../widgets/care_widgets.dart';
import '../widgets/order_progress_stepper.dart';

/// 6. Order Tracking View
/// Live prescription & clinical kit dispatch tracking, compounding status, and WhatsApp support.
class OrderTrackingView extends StatefulWidget {
  final String? initialOrderId;
  const OrderTrackingView({super.key, this.initialOrderId});

  @override
  State<OrderTrackingView> createState() => _OrderTrackingViewState();
}

class _OrderTrackingViewState extends State<OrderTrackingView>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _refreshAnimationController;
  int _selectedOrderIndex = 0;
  bool _isCancelling = false;
  bool _initialIndexSet = false;
  bool _isTrackingLoading = false;
  String? _trackingError;
  CareOrderTracking? _liveTracking;
  Timer? _trackingRefreshTimer;
  int _trackingRequestId = 0;

  @override
  void initState() {
    super.initState();
    _refreshAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOrdersAndTracking();
    });
  }

  bool _isTerminalStatus(String? status) {
    if (status == null) return false;
    final s = status.trim().toLowerCase();
    return s == 'delivered' ||
        s == 'cancelled' ||
        s == 'canceled' ||
        s == 'completed' ||
        s == 'refunded';
  }

  void _startTrackingTimer() {
    _trackingRefreshTimer?.cancel();
    final currentOrders = context.read<CareCubit>().state.orders;
    if (currentOrders.isEmpty) return;
    final index = _selectedOrderIndex.clamp(0, currentOrders.length - 1);
    final selectedOrder = currentOrders[index];

    // Cancel / do not schedule polling if order or tracking is terminal
    if (_isTerminalStatus(selectedOrder.status) ||
        (_liveTracking != null &&
            _isTerminalStatus(_liveTracking!.currentStatus))) {
      return;
    }

    _trackingRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted) return;
      final orders = context.read<CareCubit>().state.orders;
      if (orders.isEmpty) {
        _trackingRefreshTimer?.cancel();
        return;
      }
      final idx = _selectedOrderIndex.clamp(0, orders.length - 1);
      final ord = orders[idx];
      if (_isTerminalStatus(ord.status) ||
          (_liveTracking != null &&
              _isTerminalStatus(_liveTracking!.currentStatus))) {
        _trackingRefreshTimer?.cancel();
        return;
      }
      unawaited(_refreshTracking(ord));
    });
  }

  Future<void> _loadOrdersAndTracking() async {
    try {
      final orders = await context.read<CareCubit>().fetchPatientOrders();
      if (!mounted) return;
      final requestedIndex = widget.initialOrderId == null
          ? -1
          : orders.indexWhere(
              (order) => order.orderId == widget.initialOrderId,
            );
      setState(() {
        _selectedOrderIndex = requestedIndex >= 0 ? requestedIndex : 0;
        _initialIndexSet = true;
      });
      if (orders.isNotEmpty) {
        await _refreshTracking(orders[_selectedOrderIndex]);
      }
      _startTrackingTimer();
    } catch (_) {
      if (mounted) {
        setState(() {
          _initialIndexSet = true;
          _trackingError =
              'Orders could not be loaded. Check your connection and retry.';
        });
      }
    }
  }

  Future<void> _refreshTracking(CareOrder order) async {
    if ((order.trackingNumber.isEmpty && order.shiprocketShipmentId.isEmpty) ||
        order.status.startsWith('Preview only')) {
      return;
    }
    final requestId = ++_trackingRequestId;
    setState(() {
      _isTrackingLoading = true;
      _trackingError = null;
    });
    _refreshAnimationController.repeat();
    try {
      final tracking = await context.read<CareCubit>().fetchOrderTracking(
        order.orderId,
      );
      if (mounted && requestId == _trackingRequestId) {
        setState(() => _liveTracking = tracking);
        if (_isTerminalStatus(order.status) ||
            _isTerminalStatus(tracking.currentStatus)) {
          _trackingRefreshTimer?.cancel();
        }
      }
    } catch (_) {
      if (mounted && requestId == _trackingRequestId) {
        setState(
          () => _trackingError =
              'Tracking updates could not be loaded. Try again shortly.',
        );
      }
    } finally {
      if (mounted && requestId == _trackingRequestId) {
        setState(() => _isTrackingLoading = false);
        _refreshAnimationController.stop();
        _refreshAnimationController.reset();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTrackingTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _trackingRefreshTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _refreshAnimationController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _trackingRefreshTimer?.cancel();
    _trackingRequestId++;
    super.dispose();
  }

  String _formatTrackingDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _openTrackingLink() async {
    final value = _liveTracking?.trackUrl ?? '';
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https') return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
        return const Color(0xFF10B981);
      case 'shipped':
        return const Color(0xFF3B82F6);
      case 'preparing':
        return const Color(0xFFF59E0B);
      case 'cancelled':
      case 'refunded':
        return const Color(0xFFEF4444);
      case 'new':
      default:
        return AppColors.primary;
    }
  }

  Future<void> _handleCancelOrder(CareOrder order) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _CancelOrderBottomSheet(order: order),
    );

    if (reason != null && mounted) {
      String? refundDestination;
      if (order.paymentStatus?.toLowerCase() == 'paid' &&
          order.paymentGateway?.toLowerCase() == 'cashfree') {
        refundDestination = await showRefundDestinationSheet(
          context,
          kind: 'order',
        );
        if (refundDestination == null || !mounted) return;
      }
      setState(() => _isCancelling = true);
      HapticFeedback.mediumImpact();
      final success = await context.read<CareCubit>().cancelOrder(
        order.orderId,
        reason: reason,
        refundDestination: refundDestination,
      );
      if (!mounted) return;
      setState(() => _isCancelling = false);
      if (success) {
        final orderCode = order.orderId.length > 8
            ? order.orderId.substring(0, 8).toUpperCase()
            : order.orderId;
        await showPaymentResultSheet(
          context,
          type: PaymentResultType.success,
          title: 'Order cancelled',
          message: refundDestination == 'wallet'
              ? 'Order #$orderCode cancelled. Your refund is being credited to your Dr. Hair wallet.'
              : refundDestination == 'original'
                  ? 'Order #$orderCode cancelled. Your refund will be processed to your original payment method.'
                  : 'Order #$orderCode cancelled. Refund eligibility and status are shown below.',
          actionLabel: 'Done',
          reference: orderCode,
        );
      } else {
        await showPaymentResultSheet(
          context,
          type: PaymentResultType.failed,
          title: 'Cancellation failed',
          message: 'Failed to cancel order. Please try again or contact clinic support.',
          actionLabel: 'Close',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CareCubit, CareState>(
      builder: (context, state) {
        if (!_initialIndexSet &&
            widget.initialOrderId != null &&
            state.orders.isNotEmpty) {
          final targetIdx = state.orders.indexWhere(
            (o) => o.orderId == widget.initialOrderId,
          );
          if (targetIdx != -1) {
            _selectedOrderIndex = targetIdx;
            _initialIndexSet = true;
          }
        }
        final safeIndex = state.orders.isEmpty
            ? 0
            : _selectedOrderIndex.clamp(0, state.orders.length - 1);
        final order = state.orders.isNotEmpty ? state.orders[safeIndex] : null;
        final isPreviewOrder =
            order?.status.startsWith('Preview only') ?? false;
        final isCancellable =
            order != null &&
            !isPreviewOrder &&
            (order.paymentStatus ?? 'Pending').toLowerCase() != 'paid' &&
            (order.status == 'New' ||
                (order.status == 'Preparing' &&
                    order.shiprocketShipmentId.isEmpty &&
                    order.trackingNumber.isEmpty));

        return CarePageScaffold(
          title: 'Track Order',
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (state.orders.length > 1) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: List.generate(state.orders.length, (idx) {
                      final ord = state.orders[idx];
                      final isSelected = idx == safeIndex;
                      final shortId = ord.orderId.length > 12
                          ? '${ord.orderId.substring(0, 8)}...'
                          : ord.orderId;
                      return Padding(
                        padding: EdgeInsets.only(
                          right: idx == state.orders.length - 1 ? 0 : 8,
                          bottom: 12,
                        ),
                        child: ChoiceChip(
                          label: Text('#$shortId (${ord.status})'),
                          selected: isSelected,
                          selectedColor: AppColors.primary100,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedOrderIndex = idx;
                                _liveTracking = null;
                                _trackingError = null;
                                _isTrackingLoading = false;
                                _trackingRequestId++;
                              });
                              _trackingRefreshTimer?.cancel();
                              unawaited(
                                _refreshTracking(ord).then((_) {
                                  if (mounted) _startTrackingTimer();
                                }),
                              );
                            }
                          },
                        ),
                      );
                    }),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (order == null)
                      careCard(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              children: [
                                const Icon(
                                  LucideIcons.packageOpen,
                                  size: 44,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _trackingError == null
                                      ? 'No active orders found'
                                      : 'Orders unavailable',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _trackingError ?? 'Orders placed in the shop will appear here for live tracking.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                                if (_trackingError != null) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() => _trackingError = null);
                                      unawaited(_loadOrdersAndTracking());
                                    },
                                    icon: const Icon(
                                      LucideIcons.refreshCw,
                                      size: 16,
                                    ),
                                    label: const Text('Retry'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      )
                    else ...[
                      // Order Status Banner Card
                      careCard(
                        backgroundColor: _getStatusColor(order.status)
                            .withValues(alpha: 0.08),
                        border: Border.all(
                          color: _getStatusColor(order.status)
                              .withValues(alpha: 0.3),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Order #${order.orderId}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                    Text(
                                      'Placed on ${order.orderDate}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.secondaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(order.status),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    order.status,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  isPreviewOrder
                                      ? LucideIcons.package
                                      : LucideIcons.truck,
                                  size: 16,
                                  color: isPreviewOrder
                                      ? AppColors.primary
                                      : const Color(0xFF059669),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isPreviewOrder
                                      ? 'Preview saved locally · no delivery scheduled'
                                      : (_liveTracking
                                                    ?.estimatedDelivery
                                                    .isNotEmpty ==
                                                true
                                            ? 'Estimated arrival: ${_liveTracking!.estimatedDelivery}'
                                            : 'Shipment updates refresh automatically'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (!isPreviewOrder) ...[
                        careSectionHeader(title: 'Order progress'),
                        careCard(
                          child: OrderProgressStepper(
                            order: order,
                            tracking: _liveTracking,
                          ),
                        ),

                        careSectionHeader(title: 'Live courier tracking'),
                        careCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _liveTracking?.currentStatus.isNotEmpty ==
                                              true
                                          ? _liveTracking!.currentStatus
                                          : order
                                                    .shiprocketShipmentId
                                                    .isNotEmpty &&
                                                order.status == 'Preparing'
                                          ? 'Shipment created · waiting for courier pickup'
                                          : order.status == 'Shipped'
                                          ? 'Waiting for the courier’s first scan'
                                          : 'Live courier tracking starts after dispatch',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                  Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: _isTrackingLoading
                                          ? null
                                          : () {
                                              HapticFeedback.lightImpact();
                                              _refreshTracking(order);
                                            },
                                      child: RotationTransition(
                                        turns: _refreshAnimationController,
                                        child: Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: const Icon(
                                            LucideIcons.refreshCw,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_trackingError != null)
                                Text(
                                  _trackingError!,
                                  style: const TextStyle(
                                    color: AppColors.danger,
                                    fontSize: 12,
                                  ),
                                ),
                              if (order.trackingNumber.isNotEmpty ||
                                  order.shiprocketShipmentId.isNotEmpty)
                                Text(
                                  'AWB: ${order.trackingNumber.isNotEmpty ? order.trackingNumber : 'Assigned, waiting for courier AWB'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                              if (_liveTracking?.courier.isNotEmpty == true)
                                Text(
                                  'Courier: ${_liveTracking!.courier}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                              if (_liveTracking?.updatedAt.isNotEmpty == true)
                                Text(
                                  'Last update: ${_formatTrackingDate(_liveTracking!.updatedAt)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              if (_liveTracking == null &&
                                  !_isTrackingLoading &&
                                  _trackingError == null)
                                const Text(
                                  'Tracking details will appear here when Shiprocket receives courier scans.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                              if (_liveTracking?.events.isNotEmpty == true)
                                ..._liveTracking!.events.map(
                                  (event) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(
                                            top: 3,
                                            right: 10,
                                          ),
                                          child: Icon(
                                            LucideIcons.mapPin,
                                            size: 15,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                event.activity.isNotEmpty
                                                    ? event.activity
                                                    : event.status,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              if (event.location.isNotEmpty ||
                                                  event.date.isNotEmpty)
                                                Text(
                                                  [
                                                        event.location,
                                                        if (event
                                                            .date
                                                            .isNotEmpty)
                                                          _formatTrackingDate(
                                                            event.date,
                                                          ),
                                                      ]
                                                      .where(
                                                        (value) =>
                                                            value.isNotEmpty,
                                                      )
                                                      .join(' · '),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.secondaryDark,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (_liveTracking?.trackUrl.isNotEmpty == true)
                                TextButton.icon(
                                  onPressed: _openTrackingLink,
                                  icon: const Icon(
                                    LucideIcons.externalLink,
                                    size: 15,
                                  ),
                                  label: const Text('Open carrier tracking'),
                                ),
                            ],
                          ),
                        ),

                        careSectionHeader(title: 'Shipping and items'),

                        // Courier & AWB Card
                        careCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Order ID & Shipment ID section
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'ORDER ID',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textSecondary,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '#${order.orderId}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () {
                                        Clipboard.setData(
                                          ClipboardData(text: order.orderId),
                                        );
                                        HapticFeedback.lightImpact();
                                        AppToast.show(
                                          context,
                                          const SnackBar(
                                            content: Text(
                                              'Order ID copied to clipboard!',
                                            ),
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Icon(
                                          LucideIcons.copy,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (order.shiprocketShipmentId.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Text(
                                      'Shipment ID: ',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      order.shiprocketShipmentId,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const Divider(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        order.courierName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'AWB: ${order.trackingNumber.isNotEmpty ? order.trackingNumber : 'Not assigned yet'}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.secondaryDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (order.trackingNumber.isNotEmpty)
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () {
                                          Clipboard.setData(
                                            ClipboardData(
                                              text: order.trackingNumber,
                                            ),
                                          );
                                          HapticFeedback.lightImpact();
                                          AppToast.show(
                                            context,
                                            const SnackBar(
                                              content: Text(
                                                'Tracking number copied to clipboard!',
                                              ),
                                            ),
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.copy,
                                                size: 12,
                                                color: AppColors.secondaryDark,
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                'Copy AWB',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      AppColors.secondaryDark,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const Divider(height: 20),
                              const Text(
                                'Delivery Address',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                order.deliveryAddress,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.secondaryDark,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else
                        careCard(
                          backgroundColor: AppColors.primary5,
                          child: const Text(
                            'This is a local preview only. No payment was taken, the order was not sent to the shop, and there is no courier tracking yet.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: AppColors.secondaryDark,
                            ),
                          ),
                        ),

                      // Order items breakdown
                      careCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isPreviewOrder
                                      ? 'Items in this preview'
                                      : 'Items in this shipment',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    order.orderId,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...order.items.map(
                              (it) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.package,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        it,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isPreviewOrder
                                      ? 'Estimated total (not paid)'
                                      : (order.paymentStatus ?? 'Pending')
                                                .toLowerCase() ==
                                            'paid'
                                      ? 'Total paid'
                                      : 'Order total',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '₹${order.totalAmount}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (!isPreviewOrder) ...[
                        careSectionHeader(title: 'Payment and refund'),
                        careCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _detailRow(
                                'Payment',
                                order.paymentStatus ?? 'Pending',
                              ),
                              if ((order.paymentGateway ?? '').isNotEmpty)
                                _detailRow(
                                  'Payment method',
                                  order.paymentGateway ?? '',
                                ),
                              if ((order.refundAmount ?? 0) > 0)
                                _detailRow(
                                  'Refund amount',
                                  '₹${(order.refundAmount ?? 0).toStringAsFixed(2)}',
                                ),
                              if ((order.refundPendingAmount ?? 0) > 0)
                                _detailRow(
                                  'Refund pending',
                                  '₹${(order.refundPendingAmount ?? 0).toStringAsFixed(2)}',
                                ),
                              if ((order.cancellationReason ?? '')
                                  .isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  'Cancellation reason',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  order.cancellationReason ?? '',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                              ],
                              if (order.status.toLowerCase().contains(
                                'cancel',
                              )) ...[
                                const SizedBox(height: 8),
                                Text(
                                  (order.paymentStatus ?? 'Pending')
                                                  .toLowerCase() ==
                                              'paid' &&
                                          (order.refundStatus ?? '').isEmpty
                                      ? 'No refund is recorded yet. If your order is eligible under the Returns & Refunds policy, contact support to review it.'
                                      : (order.refundStatus ?? '').isNotEmpty
                                      ? 'Refund status: ${order.refundStatus}. Processing depends on payment provider confirmation.'
                                      : 'Refunds are reviewed under the Returns & Refunds policy. Cancellation does not automatically guarantee a refund.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: AppColors.secondaryDark,
                                  ),
                                ),
                              ],
                              Align(
                                alignment: Alignment.center,
                                child: TextButton(
                                  onPressed: () =>
                                      context.push(RouteNames.returnsRefunds),
                                  child: const Text(
                                    'View Returns & Refunds Policy',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (!isPreviewOrder &&
                          (order.history ?? const []).isNotEmpty) ...[
                        careSectionHeader(title: 'Order activity'),
                        careCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: (order.history ?? const []).reversed
                                .take(5)
                                .map(
                                  (event) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          LucideIcons.circleCheck,
                                          size: 15,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                event.label,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              if (event.timestamp.isNotEmpty)
                                                Text(
                                                  _formatTrackingDate(
                                                    event.timestamp,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.secondaryDark,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],

                      // Cancel Order button (if status is New or Preparing)
                      if (isCancellable) ...[
                        const SizedBox(height: 12),
                        AppButton(
                          height: 48,
                          isLoading: _isCancelling,
                          icon: const Icon(
                            LucideIcons.ban,
                            size: 18,
                            color: AppColors.error,
                          ),
                          text: _isCancelling
                              ? 'Cancelling...'
                              : 'Cancel Order & Release Items',
                          variant: AppButtonVariant.outlined,
                          foregroundColor: AppColors.error,
                          borderColor: AppColors.error,
                          borderRadius: BorderRadius.circular(14),
                          onPressed: _isCancelling
                              ? null
                              : () => _handleCancelOrder(order),
                        ),
                      ],

                      if (!isPreviewOrder &&
                          (order.paymentStatus ?? 'Pending').toLowerCase() ==
                              'paid' &&
                          (order.status == 'New' ||
                              order.status == 'Preparing')) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'This prepaid order needs a support review before cancellation. Any refund is subject to the Returns & Refunds policy.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: AppColors.secondaryDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        AppButton(
                          height: 48,
                          icon: const Icon(LucideIcons.messageCircle, size: 18),
                          text: 'Contact Support about cancellation',
                          variant: AppButtonVariant.outlined,
                          foregroundColor: AppColors.primaryDark,
                          borderColor: AppColors.border,
                          borderRadius: BorderRadius.circular(14),
                          onPressed: () => WhatsAppLauncher.launchOrderInquiry(
                            orderId: order.orderId,
                            status: order.status,
                            trackingNumber: order.trackingNumber,
                          ),
                        ),
                      ],

                      // Support button
                      if (!isPreviewOrder) ...[
                        const SizedBox(height: 12),
                        AppButton(
                          height: 48,
                          icon: Image.asset(
                            'assets/icons/whatsapp.png',
                            height: 18,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  LucideIcons.messageCircle,
                                  size: 18,
                                  color: Color(0xFF25D366),
                                ),
                          ),
                          text: 'Contact Support regarding this order',
                          variant: AppButtonVariant.outlined,
                          foregroundColor: AppColors.primaryDark,
                          borderColor: AppColors.border,
                          borderRadius: BorderRadius.circular(14),
                          onPressed: () {
                            WhatsAppLauncher.launchOrderInquiry(
                              orderId: order.orderId,
                              status: order.status,
                              trackingNumber: order.trackingNumber,
                            );
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.secondaryDark,
            ),
          ),
        ),
        Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Dedicated, clinical bottom sheet providing empathetic order cancellation,
/// clear policy explanation, and feedback reasons for the Dr. Hair care team.
class _CancelOrderBottomSheet extends StatefulWidget {
  final CareOrder order;

  const _CancelOrderBottomSheet({required this.order});

  @override
  State<_CancelOrderBottomSheet> createState() =>
      _CancelOrderBottomSheetState();
}

class _CancelOrderBottomSheetState extends State<_CancelOrderBottomSheet> {
  String? _selectedReason = 'Ordered by mistake';
  final TextEditingController _otherReasonController = TextEditingController();
  String? _validationError;

  static const List<String> _reasons = [
    'Ordered by mistake',
    'Need to change delivery address',
    'Want to re-consult doctor first',
    'Delivery timeframe too long',
    'Found another alternative',
    'Other reason',
  ];

  @override
  void dispose() {
    _otherReasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final orderCode = order.orderId.length > 8
        ? order.orderId.substring(0, 8).toUpperCase()
        : order.orderId;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Drag Handle
            Center(
              child: Container(
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Header Row with Red Badge & Close Button
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFEE2E2)),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.packageX,
                      color: AppColors.danger,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cancel Care Order',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Order #$orderCode · ₹${order.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Clinical Policy Notice Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        LucideIcons.alertTriangle,
                        size: 16,
                        color: Color(0xFFD97706),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'What happens when you cancel?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildBullet(
                    'Personalized compounding & dispensary dispatch will be halted immediately.',
                  ),
                  const SizedBox(height: 6),
                  _buildBullet(
                    'Reserved prescription stock will be returned to clinic inventory.',
                  ),
                  const SizedBox(height: 6),
                  _buildBullet(
                    'Cancellation does not automatically confirm a refund. Eligibility and amount are reviewed under the Returns & Refunds policy.',
                  ),
                  const SizedBox(height: 6),
                  _buildBullet(
                    'If approved, refund status and amount will appear on this order after the payment provider confirms it.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Reason for Cancellation
            const Text(
              'Reason for cancellation (required)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _reasons.map((reason) {
                final isSelected = _selectedReason == reason;
                return InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedReason = reason);
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      reason,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : AppColors.primaryDark,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_selectedReason == 'Other reason') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otherReasonController,
                maxLength: 300,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Tell us why you are cancelling',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() => _validationError = null),
              ),
            ],
            if (_validationError != null) ...[
              const SizedBox(height: 6),
              Text(
                _validationError!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ],
            const SizedBox(height: 24),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: 'Keep Order',
                    variant: AppButtonVariant.outlined,
                    onPressed: () => Navigator.pop(context),
                    height: 48,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    text: 'Cancel Order',
                    variant: AppButtonVariant.filled,
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                    onPressed: () {
                      final reason = _selectedReason == 'Other reason'
                          ? _otherReasonController.text.trim()
                          : _selectedReason?.trim() ?? '';
                      if (reason.isEmpty || reason.length > 300) {
                        setState(
                          () => _validationError = 'Enter a cancellation reason (up to 300 characters).',
                        );
                        return;
                      }
                      Navigator.pop(context, reason);
                    },
                    height: 48,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBullet(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 4, right: 8),
          child: Icon(LucideIcons.check, size: 13, color: Color(0xFFD97706)),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Color(0xFF78350F),
            ),
          ),
        ),
      ],
    );
  }
}
