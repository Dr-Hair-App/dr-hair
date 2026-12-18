import 'package:material_ui/material_ui.dart';
import 'package:dio/dio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/constants/app_colors.dart';
import '../../../../core/payment/cashfree_payment_service.dart';
import '../../../../core/utils/sdui_overlay_event_bus.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../../../../core/widgets/payment_result_sheet.dart';
import '../../data/patient_appointment_api.dart';
import '../../../rewards/data/rewards_api.dart';
import '../../../rewards/presentation/widgets/wallet_components.dart';

class AppointmentPaymentResult {
  final int amount;
  final String paymentMethod;
  final String paymentStatus;
  final String transactionId;
  final String? orderId;
  final String? errorMessage;

  const AppointmentPaymentResult({
    required this.amount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.transactionId,
    this.orderId,
    this.errorMessage,
  });
}

class AppointmentPaymentSheet extends StatefulWidget {
  final DateTime startsAt;
  final String reason;
  final String doctorName;
  final String timezone;
  final int fee;
  final bool paymentRequired;
  final bool payAtClinicEnabled;
  final bool onlinePayEnabled;
  final String? patientToken;
  final String? patientPhone;
  final String? patientName;
  final PatientAppointmentApi? appointmentApi;
  final bool autoStartCashfree;

  const AppointmentPaymentSheet({
    super.key,
    required this.startsAt,
    this.reason = '',
    this.doctorName = '',
    this.timezone = '',
    required this.fee,
    this.paymentRequired = true,
    this.payAtClinicEnabled = true,
    this.onlinePayEnabled = true,
    this.patientToken,
    this.patientPhone,
    this.patientName,
    this.appointmentApi,
    this.autoStartCashfree = false,
  });

  static Future<AppointmentPaymentResult?> show(
    BuildContext context, {
    required DateTime startsAt,
    String reason = '',
    String doctorName = '',
    String timezone = '',
    required int fee,
    bool paymentRequired = true,
    bool payAtClinicEnabled = true,
    bool onlinePayEnabled = true,
    String? patientToken,
    String? patientPhone,
    String? patientName,
    PatientAppointmentApi? appointmentApi,
    bool autoStartCashfree = false,
  }) {
    return showAppleBottomSheet<AppointmentPaymentResult>(
      context,
      isScrollControlled: true,
      builder: (ctx) => AppointmentPaymentSheet(
        startsAt: startsAt,
        reason: reason,
        doctorName: doctorName,
        timezone: timezone,
        fee: fee,
        paymentRequired: paymentRequired,
        payAtClinicEnabled: payAtClinicEnabled,
        onlinePayEnabled: onlinePayEnabled,
        patientToken: patientToken,
        patientPhone: patientPhone,
        patientName: patientName,
        appointmentApi: appointmentApi,
        autoStartCashfree: autoStartCashfree,
      ),
    );
  }

  @override
  State<AppointmentPaymentSheet> createState() =>
      _AppointmentPaymentSheetState();
}

class _AppointmentPaymentSheetState extends State<AppointmentPaymentSheet> {
  late String _selectedMethod;
  bool _isProcessing = false;
  WalletSnapshot? _wallet;
  String? _errorMessage;

  Future<void> _loadWallet() async {
    try {
      final wallet = await RewardsApi().wallet();
      if (mounted) setState(() => _wallet = wallet);
    } catch (_) {
      // Cashfree and clinic payment options remain available.
    }
  }

  Duration get _motionDuration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);

  @override
  void initState() {
    super.initState();
    tz_data.initializeTimeZones();
    if (widget.fee > 0 && widget.patientToken?.isNotEmpty == true) {
      _loadWallet();
    }
    final canOnline = widget.onlinePayEnabled && widget.fee > 0;
    final canClinic = widget.payAtClinicEnabled;
    if (widget.fee <= 0) {
      _selectedMethod = 'Free Consultation';
    } else if (canOnline && !canClinic) {
      _selectedMethod = 'Cashfree';
    } else if (canClinic && !canOnline) {
      _selectedMethod = 'Cash at Clinic';
    } else {
      _selectedMethod = (widget.paymentRequired && widget.fee > 0)
          ? 'Cashfree'
          : 'Cashfree';
    }
    if (widget.autoStartCashfree && canOnline) {
      _selectedMethod = 'Cashfree';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isProcessing) {
          _handlePayment();
        }
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    DateTime clinicStart;
    try {
      clinicStart = tz.TZDateTime.from(
        widget.startsAt,
        tz.getLocation(widget.timezone),
      );
    } catch (_) {
      clinicStart = widget.startsAt;
    }
    final timeStr = TimeOfDay.fromDateTime(clinicStart).format(context);
    final dateStr =
        '${clinicStart.day}/${clinicStart.month}/${clinicStart.year}';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Minimal iOS Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.primary5,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.creditCard,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Consultation Checkout',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                            letterSpacing: -0.2,
                          ),
                        ),

                        Text(
                          widget.fee <= 0
                              ? '100% Free Consultation · No payment required'
                              : widget.paymentRequired
                              ? 'Secure OPD token reservation & consultation fee'
                              : 'Reserve your sitting slot · Pay at clinic desk',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Appointment Summary Pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        LucideIcons.calendarCheck,
                        size: 16,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.doctorName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '$dateStr at $timeStr · Physical Clinic Visit',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.secondaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Payment Method Section Header
              Text(
                widget.fee <= 0
                    ? 'FREE CONSULTATION CONFIRMATION'
                    : (widget.payAtClinicEnabled && widget.onlinePayEnabled)
                    ? 'SELECT PAYMENT METHOD'
                    : widget.onlinePayEnabled
                    ? 'SELECT PAYMENT METHOD'
                    : 'BOOKING CONFIRMATION MODE',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.secondaryDark,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),

              if (widget.fee <= 0) ...[
                _buildPaymentOption(
                  id: 'Free Consultation',
                  title: '100% Free Consultation (₹0)',
                  subtitle: 'Complimentary consultation slot reservation',
                  icon: LucideIcons.gift,
                  badge: 'Complimentary',
                ),
              ] else ...[
                if (widget.onlinePayEnabled) ...[
                  _buildPaymentOption(
                    id: 'Cashfree',
                    title: 'Online payment (UPI / cards / net banking)',
                    subtitle: 'Instant OPD token confirmation with Cashfree',
                    icon: LucideIcons.smartphone,
                    badge: 'Recommended',
                  ),
                ],
                if (widget.payAtClinicEnabled) ...[
                  if (widget.onlinePayEnabled) const SizedBox(height: 8),
                  _buildPaymentOption(
                    id: 'Cash at Clinic',
                    title: 'Pay Cash at Clinic Desk',
                    subtitle: 'Pay ₹${widget.fee} upon arrival at reception',
                    icon: LucideIcons.banknote,
                    badge: 'Pay Later',
                  ),
                ],
              ],

              if (_wallet?.enabled == true && widget.fee > 0) ...[
                const SizedBox(height: 8),
                _buildPaymentOption(
                  id: 'Wallet',
                  title: 'Pay with wallet',
                  subtitle: _wallet!.balance >= widget.fee * 100
                      ? '${walletAmount(_wallet!.balance)} available · Instant booking'
                      : '${walletAmount(_wallet!.balance)} available · Tap to add money',
                  icon: LucideIcons.walletCards,
                  badge: walletAmount(_wallet!.balance),
                  onTap: () {
                    setState(() {
                      _selectedMethod = 'Wallet';
                      _errorMessage = null;
                    });
                    if (_wallet!.balance < widget.fee * 100 && !_isProcessing) {
                      _openWalletTopup();
                    }
                  },
                ),
              ],

              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        size: 16,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB91C1C),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Fee Breakdown
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildFeeRow(
                      'In-Clinic Consultation Fee',
                      widget.fee <= 0 ? '₹0 · Complimentary' : '₹${widget.fee}',
                    ),
                    const Divider(color: AppColors.border, height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Payable',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          widget.fee <= 0 ? '₹0 FREE' : '₹${widget.fee}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: widget.fee <= 0
                                ? const Color(0xFF0D9488)
                                : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Policy Reassurance
              Row(
                children: [
                  const Icon(
                    LucideIcons.shieldCheck,
                    size: 14,
                    color: Color(0xFF059669),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.fee <= 0
                          ? 'No payment is due for this appointment.'
                          : widget.paymentRequired
                          ? 'Payment is securely processed through Cashfree PG.'
                          : 'You can request changes from your appointments screen.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Pay & Confirm Button
              AppButton(
                height: 50,
                isLoading: _isProcessing,
                icon: const Icon(
                  LucideIcons.checkCircle2,
                  size: 18,
                  color: Colors.white,
                ),
                text: _isProcessing
                    ? 'Opening Cashfree Checkout…'
                    : widget.fee <= 0
                    ? 'Confirm Free Consultation (₹0)'
                    : _selectedMethod == 'Cash at Clinic'
                    ? 'Confirm Booking (Pay ₹${widget.fee} at Clinic)'
                    : _selectedMethod == 'Wallet'
                    ? (_wallet != null && _wallet!.balance < widget.fee * 100
                          ? 'Add Money & Pay ₹${widget.fee}'
                          : 'Pay ₹${widget.fee} with Wallet')
                    : 'Pay ₹${widget.fee} & Confirm Visit',
                variant: AppButtonVariant.filled,
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: _isProcessing ? null : _handlePayment,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentOption({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
    String? badge,
    VoidCallback? onTap,
  }) {
    final isSelected = _selectedMethod == id;

    return InkWell(
      onTap:
          onTap ??
          () => setState(() {
            _selectedMethod = id;
            _errorMessage = null;
          }),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: _motionDuration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            top: BorderSide(
              color: isSelected ? AppColors.primary : AppColors.border,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.2),
                    blurRadius: 4,
                  ),
                ]
              : [],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? AppColors.primary : AppColors.secondaryDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primaryDark
                                : Colors.grey.shade800,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.secondary
                                : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.secondaryDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 20,
              color: isSelected ? AppColors.primary : Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.secondaryDark),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryDark,
          ),
        ),
      ],
    );
  }

  Future<void> _openWalletTopup() async {
    final currentBalance = _wallet?.balance ?? 0;
    final remainingPaise = widget.fee * 100 - currentBalance;
    final res = await showAddMoneyBottomSheet(
      context,
      _wallet,
      RewardsApi(),
      initialAmountPaise: remainingPaise > 0 ? remainingPaise : null,
    );
    if (!mounted) return;
    await _loadWallet();
    if (res == 'credited' && mounted) {
      SduiOverlayEventBus.emit('wallet.topped_up');
      await showPaymentResultSheet(
        context,
        type: PaymentResultType.success,
        title: 'Wallet topped up',
        message: 'Your wallet balance was updated and is ready to use.',
        actionLabel: 'Done',
      );
    }
  }

  Future<void> _handlePayment() async {
    if (_selectedMethod == 'Wallet') {
      if (_wallet == null || _wallet!.balance < widget.fee * 100) {
        await _openWalletTopup();
        return;
      }
      Navigator.pop(
        context,
        AppointmentPaymentResult(
          amount: widget.fee,
          paymentMethod: 'Wallet',
          paymentStatus: 'Paid',
          transactionId: '',
        ),
      );
      return;
    }
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    final isCash =
        _selectedMethod == 'Cash at Clinic' ||
        _selectedMethod == 'Pay at Clinic' ||
        (!widget.onlinePayEnabled && widget.fee > 0);
    final isFree = widget.fee <= 0 || _selectedMethod == 'Free Consultation';

    // 1. Free appointment: confirm immediately with ₹0 fee
    if (isFree) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
      Navigator.pop(
        context,
        AppointmentPaymentResult(
          amount: 0,
          paymentMethod: 'Free First Consultation',
          paymentStatus: 'Waived',
          transactionId: 'FREE-APT-${DateTime.now().millisecondsSinceEpoch}',
        ),
      );
      return;
    }

    // 2. Pay at Clinic Desk: confirm with Pending status
    if (isCash) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
      Navigator.pop(
        context,
        AppointmentPaymentResult(
          amount: widget.fee,
          paymentMethod: 'Pay at clinic',
          paymentStatus: 'Pending',
          transactionId: '',
        ),
      );
      return;
    }

    // 3. Open a Cashfree session created and priced by the backend.
    final token = widget.patientToken;

    // If authenticated, request payment intent order from backend
    if (token != null && token.trim().isNotEmpty && token != 'test-token') {
      try {
        final api = widget.appointmentApi ?? PatientAppointmentApi();
        final res = await api.createPaymentIntent(
          token: token,
          startsAt: widget.startsAt,
          reason: widget.reason.trim().isEmpty
              ? 'General hair & scalp consultation'
              : widget.reason.trim(),
        );

        if (!mounted) return;
        final intentId =
            (res['orderId'] ??
                    res['intent_id'] ??
                    res['intentId'] ??
                    res['order_id'])
                ?.toString();
        final provider = (res['provider'] ?? res['gateway'])
            ?.toString()
            .toLowerCase();
        final paymentSessionId =
            (res['payment_session_id'] ?? res['paymentSessionId'])?.toString();
        if (provider == 'cashfree' ||
            (paymentSessionId != null && paymentSessionId.isNotEmpty)) {
          final session = CashfreePaymentSession(
            orderId:
                intentId ??
                (res['order_id'] ?? res['orderId'])?.toString() ??
                '',
            paymentSessionId: paymentSessionId ?? '',
            orderAmount: widget.fee,
            environment:
                (res['environment']?.toString().toUpperCase().contains(
                      'PROD',
                    ) ??
                    false)
                ? CashfreeEnvironment.production
                : CashfreeEnvironment.sandbox,
          );
          final cfResult = await CashfreePaymentService.instance
              .launchPaymentSession(context: context, session: session);
          if (!mounted) return;
          if (cfResult.isCancelled) {
            setState(() => _isProcessing = false);
            if (!mounted) return;
            Navigator.pop(
              context,
              const AppointmentPaymentResult(
                amount: 0,
                paymentMethod: 'Cashfree',
                paymentStatus: 'Cancelled',
                transactionId: '',
                errorMessage: 'Online payment was cancelled. You can retry or choose Pay at Clinic.',
              ),
            );
            return;
          }
          if (cfResult.isFailed) {
            setState(() => _isProcessing = false);
            if (!mounted) return;
            Navigator.pop(
              context,
              AppointmentPaymentResult(
                amount: 0,
                paymentMethod: 'Cashfree',
                paymentStatus: 'Failed',
                transactionId: '',
                errorMessage:
                    cfResult.message ??
                    'Payment failed. You can retry or choose Pay at Clinic.',
              ),
            );
            return;
          }
          setState(() => _isProcessing = false);
          if (!mounted) return;
          Navigator.pop(
            context,
            AppointmentPaymentResult(
              amount: widget.fee,
              paymentMethod: 'Cashfree',
              paymentStatus: 'Paid',
              transactionId: cfResult.referenceId ?? cfResult.orderId,
              orderId: cfResult.orderId,
            ),
          );
          return;
        }
        throw const FormatException(
          'Backend did not return a Cashfree payment session.',
        );
      } catch (e) {
        if (!mounted) return;
        final serverMessage = e is DioException && e.response?.data is Map
            ? (e.response?.data as Map)['message']?.toString()
            : null;
        setState(() {
          _isProcessing = false;
          _errorMessage =
              serverMessage != null && serverMessage.trim().isNotEmpty
              ? 'Secure payment could not be started. $serverMessage'
              : 'Secure payment could not be started. Check your connection and try again. Your appointment has not been booked.';
        });
        return;
      }
    }

    if (token == null || token.trim().isEmpty || token == 'test-token') {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Sign in to pay securely with Cashfree. You can also choose Pay at Clinic.';
      });
    }
  }
}
