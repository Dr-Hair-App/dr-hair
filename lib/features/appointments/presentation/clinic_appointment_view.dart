import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_cubit.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_state.dart';
import 'package:add_2_calendar/add_2_calendar.dart' as calendar;
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/location/user_location_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/storage/app_local_cache.dart';
import '../../../core/utils/sdui_overlay_event_bus.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/apple_bottom_sheet.dart';
import '../../../core/widgets/payment_result_sheet.dart';
import '../../../core/widgets/refund_destination_sheet.dart';
import '../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../auth/presentation/views/complete_profile_view.dart';
import '../domain/clinic_appointment.dart';
import 'clinic_appointment_cubit.dart';
import 'widgets/appointment_date_picker_bottom_sheet.dart';
import 'widgets/appointment_payment_sheet.dart';

class ClinicAppointmentView extends StatefulWidget {
  const ClinicAppointmentView({super.key});

  @override
  State<ClinicAppointmentView> createState() => _ClinicAppointmentViewState();
}

class _ClinicAppointmentViewState extends State<ClinicAppointmentView> {
  DateTime? _startsAt;
  final TextEditingController _reasonController = TextEditingController();
  String? _replacingId;
  String? _reschedulingId;
  String? _accessToken;
  Map<String, dynamic> _clinicConfig = const {
    'clinic_name': 'Dr. Hair & Cosmodent Clinic',
    'doctor_name': 'Dr. Jai Bansal',
    'room': 'Consultation Room 1',
    'appointment_duration_minutes': 30,
    'appointment_services': [
      'General hair & scalp consultation',
      'PRP / GFC Hair Therapy Assessment',
      'Trichoscopy Diagnostic Scan',
      'Hair Loss & Scalp Density Check',
    ],
    'sessions': [
      {'label': 'Morning OPD', 'opens_at': '09:00', 'closes_at': '13:00'},
      {'label': 'Evening OPD', 'opens_at': '16:00', 'closes_at': '20:00'},
    ],
    'is_configured': true,
  };
  bool _didLoadAppointments = false;
  bool _didLoadSchedule = false;
  bool _didCheckLocationAvailability = false;
  bool _saving = false;
  int _visitTab = 0;
  final PageController _visitPageController = PageController();

  String get _clinicName =>
      _clinicConfig['clinic_name']?.toString().trim().isNotEmpty == true
      ? _clinicConfig['clinic_name'].toString()
      : 'Clinic';
  String get _doctorName => _clinicConfig['doctor_name']?.toString() ?? '';
  String get _clinicAddress =>
      _clinicConfig['clinic_address']?.toString() ?? '';

  String get _clinicHours {
    final sessions = _clinicConfig['sessions'];
    if (sessions is! List || sessions.isEmpty) {
      return 'Clinic hours are unavailable';
    }
    return sessions
        .whereType<Map>()
        .map(
          (item) =>
              '${item['label']}: ${item['opens_at']}–${item['closes_at']}',
        )
        .join(' · ');
  }

  Future<void> _checkLocationAvailability() async {
    final appConfigCubit = context.read<AppConfigCubit?>();
    if (appConfigCubit == null) return;
    await appConfigCubit.loadConfig();
    if (!mounted) return;
    final rule = appConfigCubit.state.locationRuleFor('clinic_appointment');
    if (rule == null || rule.allowedCities.isEmpty || rule.locationMatched) {
      return;
    }

    final userCity = UserLocationService.instance.city;
    final providedLocation = rule.serviceLocation.isNotEmpty
        ? rule.serviceLocation
        : rule.allowedCities.join(', ');

    final confirmed = await showAppleBottomSheet<bool>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Not Available in Your Location',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  rule.allowTravelOptIn
                      ? 'This appointment is not available at your location${userCity.isNotEmpty ? ' ($userCity)' : ''}. Are you comfortable to go to this provided location ($providedLocation)?'
                      : 'Physical clinic appointments are currently only available in $providedLocation and are not available in your area.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: Text(
                          rule.allowTravelOptIn ? 'No, Go Back' : 'Go Back',
                        ),
                      ),
                    ),
                    if (rule.allowTravelOptIn) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          height: 46,
                          text: 'Yes, Book',
                          variant: AppButtonVariant.filled,
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                          onPressed: () => Navigator.of(sheetContext).pop(true),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true && mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        Navigator.of(context).maybePop();
      }
    }
  }

  @override
  void dispose() {
    _visitPageController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    tz_data.initializeTimeZones();
    context.read<AppConfigCubit?>()?.loadConfig();
    if (!_didCheckLocationAvailability) {
      _didCheckLocationAvailability = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkLocationAvailability();
      });
    }
    if (!_didLoadSchedule) {
      _didLoadSchedule = true;
      _loadClinicSchedule();
    }
    final auth = context.read<AuthCubit>().state;
    final token = auth.sessionToken;
    if (token != null && token.isNotEmpty && auth.isGuest != true) {
      _accessToken = token;
      if (!_didLoadAppointments) {
        _didLoadAppointments = true;
        context.read<ClinicAppointmentCubit>().loadFromApi(token);
      }
    }
  }

  static const String _cachedClinicScheduleKey = 'cached_clinic_schedule_v1';
  static const String _cachedClinicScheduleUpdatedAtKey =
      'cached_clinic_schedule_updated_at_v1';
  static const Duration _scheduleCacheFreshness = Duration(minutes: 5);

  Future<void> _loadClinicSchedule({bool force = false}) async {
    final cached = AppLocalCache.instance.getJson(_cachedClinicScheduleKey);
    final lastUpdated = AppLocalCache.instance.getInt(
      _cachedClinicScheduleUpdatedAtKey,
    );
    final isFresh =
        lastUpdated != null &&
        DateTime.now().difference(
              DateTime.fromMillisecondsSinceEpoch(lastUpdated),
            ) <
            _scheduleCacheFreshness;

    if (cached is Map && cached['is_configured'] == true) {
      if (mounted) {
        setState(() => _clinicConfig = Map<String, dynamic>.from(cached));
      }
      if (isFresh && !force) {
        return; // Fast cache hit: avoid redundant network roundtrip to Cloudflare
      }
    }

    final now = DateTime.now();
    try {
      final config = await context
          .read<ClinicAppointmentCubit>()
          .api
          .getAvailability(
            from: DateTime(now.year, now.month, 1),
            to: DateTime(now.year, now.month + 1, 0),
          );
      if (mounted && config['is_configured'] == true) {
        setState(() => _clinicConfig = config);
        await AppLocalCache.instance.putJson(_cachedClinicScheduleKey, config);
        await AppLocalCache.instance.put(
          _cachedClinicScheduleUpdatedAtKey,
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    } catch (_) {
      // Retain cached schedule if network is unavailable
    }
  }

  DateTime _inClinicTime(DateTime date) {
    try {
      return tz.TZDateTime.from(
        date,
        tz.getLocation(_clinicConfig['timezone']?.toString() ?? ''),
      );
    } catch (_) {
      return date;
    }
  }

  String _dateLabel(DateTime date) {
    final clinicDate = _inClinicTime(date);
    return '${MaterialLocalizations.of(context).formatMediumDate(clinicDate)} · ${TimeOfDay.fromDateTime(clinicDate).format(context)}';
  }

  Future<void> _pickDateAndSlot() async {
    final picked = await AppointmentDatePickerBottomSheet.show(
      context,
      initialDate: _startsAt,
      initialReason: _reasonController.text.trim(),
      api: context.read<ClinicAppointmentCubit>().api,
      onScheduleLoaded: (config) {
        if (mounted) setState(() => _clinicConfig = config);
      },
      onReasonSelected: (reason) {
        if (mounted) {
          setState(() {
            _reasonController.text = reason;
          });
        }
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _startsAt = picked;
    });
  }

  Future<void> _save(String patientId) async {
    final auth = context.read<AuthCubit>();
    var user = auth.state.user;
    final age = user?.age;
    final gender = user?.gender?.trim();
    if (age == null || gender == null || gender.isEmpty) {
      final completed = await CompleteProfileBottomSheet.show(
        context,
        requireAgeAndGender: true,
        title: 'Complete your profile',
        subtitle: 'Age and gender are required before booking an in-clinic consultation.',
      );
      if (completed != true || !mounted) {
        return;
      }
      user = context.read<AuthCubit>().state.user;
    }

    if (_startsAt == null || _replacingId == null) {
      await _pickDateAndSlot();
      if (!mounted || _startsAt == null) {
        return;
      }
    }

    final activePatientId = user?.patientId ?? patientId;
    final userReason = _reasonController.text.trim();
    final configuredServices = _clinicConfig['appointment_services'];
    final defaultReason =
        configuredServices is List && configuredServices.isNotEmpty
        ? configuredServices.first.toString()
        : 'General hair & scalp consultation';
    final finalReason = userReason.isEmpty ? defaultReason : userReason;

    final billing =
        context.read<AppConfigCubit?>()?.state.appointmentBilling ??
        const AppointmentBillingConfig();
    final feeAmount = billing.consultationFee ?? 500;
    final existingRequests = context.read<ClinicAppointmentCubit>().forPatient(
      activePatientId,
      userId: user?.id,
    );
    final hasPriorVisit = existingRequests.any((a) => a.status != 'Cancelled');
    final isFirstAppointment = !hasPriorVisit;

    final isFirstFree = billing.firstAppointmentFree && isFirstAppointment;
    final int fee = isFirstFree ? 0 : feeAmount;
    final paymentRequired = billing.paymentRequired && !isFirstFree;

    AppointmentPaymentResult? payment;
    if (_replacingId == null) {
      var retryCashfree = false;
      while (true) {
        payment = await AppointmentPaymentSheet.show(
          context,
          startsAt: _startsAt!,
          reason: finalReason,
          doctorName: _clinicConfig['doctor_name']?.toString() ?? '',
          timezone: _clinicConfig['timezone']?.toString() ?? '',
          fee: fee,
          paymentRequired: paymentRequired,
          payAtClinicEnabled: billing.payAtClinicEnabled,
          onlinePayEnabled: billing.onlinePayEnabled,
          patientToken: _accessToken ?? auth.state.sessionToken,
          patientPhone: user?.phone,
          patientName: user?.name,
          autoStartCashfree: retryCashfree,
        );
        if (payment == null || !mounted) {
          return;
        }
        if (payment.paymentStatus == 'Cancelled' ||
            payment.paymentStatus == 'Failed') {
          final retry = await showPaymentResultSheet(
            context,
            type: PaymentResultType.failed,
            title: payment.paymentStatus == 'Cancelled'
                ? 'Payment cancelled'
                : 'Payment unsuccessful',
            message: payment.errorMessage ?? 'Your payment was not completed. You can retry or choose another method.',
            actionLabel: 'Retry payment',
            secondaryLabel: 'Close',
          );
          if (retry == true && mounted) {
            retryCashfree = true;
            continue;
          }
          return;
        }
        break;
      }
    }

    setState(() => _saving = true);
    final requestedStart = _startsAt!;
    String? error;
    final activeToken = _accessToken ?? auth.state.sessionToken ?? '';

    if (payment != null &&
        payment.paymentStatus == 'Paid' &&
        payment.paymentMethod == 'Cashfree') {
      error = await context
          .read<ClinicAppointmentCubit>()
          .verifyAndBookPaidAppointment(
            patientId: activePatientId,
            accessToken: activeToken,
            startsAt: _startsAt!,
            reason: finalReason,
            cashfreeOrderId: payment.orderId ?? payment.transactionId,
          );
    } else {
      error = await context.read<ClinicAppointmentCubit>().saveRequest(
        patientId: activePatientId,
        accessToken: activeToken,
        startsAt: _startsAt!,
        reason: finalReason,
        replacingId: _replacingId,
        consultationFee: payment?.amount ?? fee,
        paymentMethod: payment?.paymentMethod ?? 'Pay at clinic',
        paymentStatus: payment?.paymentStatus ?? 'Pending',
        paymentTransactionId: payment?.transactionId,
      );
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (error == null) {
        _startsAt = null;
        _reasonController.clear();
        _replacingId = null;
      }
    });
    if (error != null) {
      await showPaymentResultSheet(
        context,
        type: PaymentResultType.failed,
        title: 'Booking failed',
        message: error,
        actionLabel: 'Close',
      );
    } else {
      AppointmentDatePickerBottomSheet.clearAvailabilityCache();
      SduiOverlayEventBus.emit('booking.confirmed');
      await _showAppointmentRequestSuccess(
        requestedStart,
        isPaid: payment?.paymentStatus == 'Paid',
        reference: payment?.orderId ?? payment?.transactionId,
      );
    }
  }

  Future<void> _showAppointmentRequestSuccess(
    DateTime startsAt, {
    bool isPaid = false,
    String? reference,
  }) async {
    final addCalendar = await showPaymentResultSheet(
      context,
      type: PaymentResultType.success,
      title: isPaid ? 'Appointment confirmed' : 'Appointment requested',
      message: isPaid
          ? 'Your payment was verified and your appointment is booked. Add it to your calendar?'
          : 'Your appointment request was sent. Add it to your calendar?',
      actionLabel: 'Add to calendar',
      secondaryLabel: 'Done',
      reference: reference,
    );
    if (addCalendar == true && mounted) {
      await _addAppointmentToCalendar(startsAt);
    }
  }

  Future<void> _addAppointmentToCalendar(DateTime startsAt) async {
    try {
      final duration = (_clinicConfig['appointment_duration_minutes'] as num?)
          ?.toInt();
      if (duration == null || duration <= 0) {
        _message(
          'Clinic calendar details are unavailable. Refresh appointment availability and try again.',
        );
        return;
      }
      final added = await calendar.Add2Calendar.addEvent2Cal(
        calendar.Event(
          title: '$_clinicName appointment (Requested)',
          description: 'Appointment request. The clinic will confirm the requested time.',
          location: _clinicConfig['clinic_address']?.toString() ?? '',
          startDate: startsAt,
          endDate: startsAt.add(Duration(minutes: duration)),
          iosParams: const calendar.IOSParams(),
        ),
      );
      if (!mounted) return;
      _message(
        added
            ? 'Calendar opened with your appointment details.'
            : 'Could not open the calendar app. Please try again.',
      );
    } catch (_) {
      if (mounted) {
        _message('Could not open the calendar app. Please try again.');
      }
    }
  }

  Future<void> _confirmCancel(
    ClinicAppointment request,
    String patientId,
  ) async {
    final id = request.id;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Cancel this appointment?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The clinic will be notified and this sitting will be released. You can request another appointment later.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: AppColors.secondaryDark,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: 'Keep appointment',
                      variant: AppButtonVariant.outlined,
                      onPressed: () => Navigator.pop(sheetContext, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: 'Cancel visit',
                      variant: AppButtonVariant.filled,
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    String? refundDestination;
    if (request.paymentStatus.toLowerCase() == 'paid' &&
        request.paymentMethod.toLowerCase() == 'cashfree') {
      refundDestination = await showRefundDestinationSheet(
        context,
        kind: 'appointment',
      );
      if (refundDestination == null || !mounted) return;
    }
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      _message('Sign in again to cancel this appointment.');
      return;
    }
    final error = await context.read<ClinicAppointmentCubit>().cancel(
      id,
      patientId,
      accessToken: token,
      refundDestination: refundDestination,
    );
    if (!mounted) return;
    if (error != null) {
      await showPaymentResultSheet(
        context,
        type: PaymentResultType.failed,
        title: 'Cancellation failed',
        message: error,
        actionLabel: 'Close',
      );
    } else {
      await showPaymentResultSheet(
        context,
        type: PaymentResultType.success,
        title: 'Appointment cancelled',
        message: refundDestination == 'wallet'
            ? 'Your appointment was cancelled and your refund is being credited to your Dr. Hair wallet.'
            : refundDestination == 'original'
            ? 'Your appointment was cancelled and your refund will be processed to your original payment method.'
            : 'Your appointment request has been cancelled.',
        actionLabel: 'Done',
      );
    }
  }

  Future<void> _rescheduleAppointment(
    ClinicAppointment request,
    String patientId,
  ) async {
    final initialDate = request.startsAt;
    final hour = initialDate.hour;
    final minute = initialDate.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    final standardHour = hour % 12 == 0 ? 12 : hour % 12;
    final initialSlot =
        '${standardHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';

    final picked = await AppointmentDatePickerBottomSheet.show(
      context,
      initialDate: initialDate,
      initialSlot: initialSlot,
      api: context.read<ClinicAppointmentCubit>().api,
    );

    if (picked == null || !mounted) return;

    if (picked.isAtSameMomentAs(request.startsAt)) {
      _message('Appointment slot unchanged.');
      return;
    }

    final token = _accessToken ?? context.read<AuthCubit>().state.sessionToken;
    setState(() => _reschedulingId = request.id);

    final error = await context.read<ClinicAppointmentCubit>().reschedule(
      id: request.id,
      patientId: patientId,
      newStartsAt: picked,
      accessToken: token,
    );

    if (!mounted) return;
    setState(() {
      _reschedulingId = null;
      if (_replacingId == request.id) {
        _replacingId = null;
        _startsAt = null;
        _reasonController.clear();
      }
    });

    if (error != null) {
      _message(error);
    } else {
      _message(
        'Appointment rescheduled to ${_dateLabel(picked)}. Confirmed slot updated.',
      );
    }
  }

  void _message(String message) => AppToast.showInfo(context, message);

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthCubit>().state.user;
    final patientId = user?.patientId ?? 'GUEST';
    final canRequest = user != null && !user.isGuest;
    final billing =
        context.watch<AppConfigCubit?>()?.state.appointmentBilling ??
        const AppointmentBillingConfig();
    final existingRequests = context.watch<ClinicAppointmentCubit>().forPatient(
      patientId,
      userId: user?.id,
    );
    final hasPriorVisit = existingRequests.any((a) => a.status != 'Cancelled');
    final isFirstAppointment = !hasPriorVisit;

    final isFirstFree = billing.firstAppointmentFree && isFirstAppointment;
    final int fee = isFirstFree ? 0 : (billing.consultationFee ?? 500);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final motionDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: context.pop,
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primary),
        ),
        title: const Text(
          'In-Clinic Appointment',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          notificationPredicate: (notification) => notification.depth == 1,
          onRefresh: () async {
            context.read<AppConfigCubit?>()?.loadConfig(force: true);
            final token =
                _accessToken ?? context.read<AuthCubit>().state.sessionToken;
            if (token != null && token.isNotEmpty) {
              await context.read<ClinicAppointmentCubit>().loadFromApi(token);
            }
          },
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x060F172A),
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppColors.primary5,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.primary100),
                              ),
                              child: const Icon(
                                LucideIcons.stethoscope,
                                color: AppColors.primary,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _doctorName.isEmpty
                                              ? 'Dr. Jai Bansal'
                                              : _doctorName,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryDark,
                                            letterSpacing: -0.2,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(
                                        LucideIcons.badgeCheck,
                                        size: 16,
                                        color: Color(0xFF0F766E),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Trichologist & Hair Restoration Specialist',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(
                            height: 1,
                            thickness: 1,
                            color: Color(0xFFF1F5F9),
                          ),
                        ),
                        // Clinic Venue Details
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDFA),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.mapPin,
                                color: AppColors.primary,
                                size: 15,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _clinicName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _clinicAddress.isEmpty
                                        ? 'Dr. Hair & Cosmodent Clinic, Jaipur'
                                        : _clinicAddress,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      height: 1.35,
                                      color: AppColors.secondaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  InkWell(
                                    onTap: () async {
                                      final uri = Uri.parse(
                                        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(_clinicAddress.isEmpty ? _clinicName : _clinicAddress)}',
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.externalApplication,
                                        );
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDFA),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(0xFFCCFBF1),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.navigation,
                                            size: 12,
                                            color: AppColors.primary,
                                          ),
                                          SizedBox(width: 5),
                                          Text(
                                            'Directions on Google Maps',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.clock,
                                color: AppColors.primary,
                                size: 14,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _clinicHours,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _VisitsTabHeaderDelegate(
                  selectedTab: _visitTab,
                  onTabChanged: (next) {
                    setState(() => _visitTab = next);
                    _visitPageController.animateToPage(
                      next,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    );
                  },
                ),
              ),
            ],
            body: BlocBuilder<ClinicAppointmentCubit, List<ClinicAppointment>>(
              builder: (context, _) {
                final requests = context
                    .read<ClinicAppointmentCubit>()
                    .forPatient(patientId, userId: user?.id);
                final upcoming = requests
                    .where((r) => !_isPastVisit(r))
                    .toList(growable: false);
                final past = requests
                    .where(_isPastVisit)
                    .toList(growable: false);

                return PageView(
                  controller: _visitPageController,
                  onPageChanged: (index) {
                    if (_visitTab != index) {
                      setState(() => _visitTab = index);
                    }
                  },
                  children: [
                    _buildVisitsTabList(
                      visits: upcoming,
                      emptyText: 'No upcoming clinic visits scheduled.',
                      patientId: patientId,
                      billing: billing,
                    ),
                    _buildVisitsTabList(
                      visits: past,
                      emptyText: 'No past clinic visits yet.',
                      patientId: patientId,
                      billing: billing,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
            boxShadow: [
              BoxShadow(
                color: Color(0x0E0F172A),
                blurRadius: 16,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: isFirstFree
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFF0FDFA),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isFirstFree
                          ? LucideIcons.sparkles
                          : (billing.payAtClinicEnabled &&
                                    billing.onlinePayEnabled
                                ? LucideIcons.wallet
                                : (!billing.onlinePayEnabled
                                      ? LucideIcons.banknote
                                      : LucideIcons.receipt)),
                      size: 15,
                      color: isFirstFree
                          ? const Color(0xFF16A34A)
                          : (billing.payAtClinicEnabled &&
                                    billing.onlinePayEnabled
                                ? const Color(0xFF0F766E)
                                : (!billing.onlinePayEnabled
                                      ? const Color(0xFF0D9488)
                                      : AppColors.primary)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isFirstFree
                          ? 'First visit · Free'
                          : 'Consultation · ₹$fee',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  if (billing.onlinePayEnabled &&
                      billing.payAtClinicEnabled &&
                      !isFirstFree)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Text(
                        'Clinic or Online',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ),
                  if (billing.onlinePayEnabled &&
                      !billing.payAtClinicEnabled &&
                      !isFirstFree)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Text(
                        'Online payment',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  if (!billing.onlinePayEnabled &&
                      billing.payAtClinicEnabled &&
                      !isFirstFree)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Text(
                        'Pay at clinic desk',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving
                      ? null
                      : canRequest
                      ? () => _save(patientId)
                      : () => context.push(RouteNames.signin),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                  child: AnimatedSwitcher(
                    duration: motionDuration,
                    child: _saving
                        ? const Row(
                            key: ValueKey('saving'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Saving…',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            canRequest
                                ? _replacingId == null
                                      ? isFirstFree
                                            ? 'Book free consultation'
                                            : billing.paymentRequired
                                            ? 'Continue · ₹$fee'
                                            : 'Continue · Pay at clinic'
                                      : 'Update appointment time'
                                : 'Sign in to book',
                            key: ValueKey(
                              canRequest ? _replacingId : 'sign-in',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              letterSpacing: 0.2,
                            ),
                          ),
                  ),
                ),
              ),
              if (_replacingId != null)
                TextButton(
                  onPressed: () => setState(() {
                    _replacingId = null;
                    _startsAt = null;
                    _reasonController.clear();
                  }),
                  child: const Text('Cancel rescheduling'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isPastVisit(ClinicAppointment request) {
    final status = request.status.trim().toLowerCase();
    if (status == 'cancelled' || status == 'completed' || status == 'no show') {
      return true;
    }
    return request.startsAt.isBefore(DateTime.now());
  }

  Widget _buildVisitsTabList({
    required List<ClinicAppointment> visits,
    required String emptyText,
    required String patientId,
    required AppointmentBillingConfig billing,
  }) {
    if (visits.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text(
                emptyText,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.secondaryDark,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: visits.length,
      itemBuilder: (context, index) =>
          _buildVisitCard(visits[index], patientId, billing),
    );
  }

  Widget _buildVisitCard(
    ClinicAppointment request,
    String patientId,
    AppointmentBillingConfig billing,
  ) {
    final isCancelled = request.status == 'Cancelled';
    final isRequested = request.status == 'Requested';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.building2,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _clinicName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isCancelled
                        ? const Color(0xFFFEF2F2)
                        : isRequested
                        ? const Color(0xFFFFFBEB)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    request.status,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isCancelled
                          ? AppColors.danger
                          : isRequested
                          ? const Color(0xFFB45309)
                          : const Color(0xFF059669),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _dateLabel(request.startsAt),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
            if (request.reason.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                request.reason,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.secondaryDark,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: request.paymentStatus == 'Refunded'
                        ? const Color(0xFFFFF1F2)
                        : request.paymentStatus == 'Paid'
                        ? const Color(0xFFECFDF5)
                        : (request.paymentStatus == 'Waived' ||
                                  request.consultationFee == 0
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFFFFBEB)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: request.paymentStatus == 'Refunded'
                          ? const Color(0xFFFECDD3)
                          : request.paymentStatus == 'Paid'
                          ? const Color(0xFFA7F3D0)
                          : (request.paymentStatus == 'Waived' ||
                                    request.consultationFee == 0
                                ? const Color(0xFFBBF7D0)
                                : const Color(0xFFFDE68A)),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        request.paymentStatus == 'Refunded'
                            ? LucideIcons.rotateCcw
                            : request.paymentStatus == 'Paid'
                            ? LucideIcons.checkCircle2
                            : (request.paymentStatus == 'Waived' ||
                                      request.consultationFee == 0
                                  ? LucideIcons.gift
                                  : LucideIcons.clock),
                        size: 12,
                        color: request.paymentStatus == 'Refunded'
                            ? const Color(0xFFE11D48)
                            : request.paymentStatus == 'Paid'
                            ? const Color(0xFF059669)
                            : (request.paymentStatus == 'Waived' ||
                                      request.consultationFee == 0
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD97706)),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        request.paymentStatus == 'Refunded'
                            ? 'Payment Refunded'
                            : request.paymentStatus == 'Paid'
                            ? '${request.consultationFee != null ? "₹${request.consultationFee} " : ""}Paid (${request.paymentMethod})'
                            : (request.paymentStatus == 'Waived' ||
                                      request.consultationFee == 0
                                  ? 'Free 1st Visit · ₹0'
                                  : 'Payment Pending · ${request.consultationFee != null ? "₹${request.consultationFee}" : (billing.consultationFee != null ? "₹${billing.consultationFee}" : "Fee pending")} (Pay at clinic)'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: request.paymentStatus == 'Refunded'
                              ? const Color(0xFFBE123C)
                              : request.paymentStatus == 'Paid'
                              ? const Color(0xFF047857)
                              : (request.paymentStatus == 'Waived' ||
                                        request.consultationFee == 0
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFB45309)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (request.rescheduleReason.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Rescheduled by Clinic',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(request.rescheduleReason),
            ],
            if (isCancelled && request.cancellationReason.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.alertCircle,
                      size: 14,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Cancellation Reason',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF991B1B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            request.cancellationReason,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!isCancelled && request.startsAt.isAfter(DateTime.now())) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _reschedulingId == request.id
                        ? null
                        : () => _rescheduleAppointment(request, patientId),
                    icon: _reschedulingId == request.id
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : const Icon(LucideIcons.calendarClock, size: 14),
                    label: Text(
                      _reschedulingId == request.id
                          ? 'Rescheduling…'
                          : 'Reschedule',
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _confirmCancel(request, patientId),
                    icon: const Icon(LucideIcons.xCircle, size: 14),
                    label: const Text('Cancel Visit'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VisitsTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _VisitsTabHeaderDelegate({
    required this.selectedTab,
    required this.onTabChanged,
  });

  final int selectedTab;
  final ValueChanged<int> onTabChanged;

  @override
  double get minExtent => 96;

  @override
  double get maxExtent => 96;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your Scheduled Visits',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: selectedTab,
                backgroundColor: const Color(0xFFE8EEF5),
                thumbColor: Colors.white,
                padding: const EdgeInsets.all(4),
                children: const {
                  0: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Upcoming Visits',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  1: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Past Visits',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                },
                onValueChanged: (value) {
                  if (value != null) onTabChanged(value);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _VisitsTabHeaderDelegate oldDelegate) =>
      oldDelegate.selectedTab != selectedTab;
}
