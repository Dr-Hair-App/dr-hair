import 'package:dr_hair/core/widgets/public_cache_freshness_notice.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_skeletonizer.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../../core/routes/app_destination.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/custom_cached_image.dart';
import '../../../../core/storage/app_local_cache.dart';
import '../../../../core/utils/sdui_overlay_event_bus.dart';
import '../../../../core/utils/sdui_schedule.dart';
import '../../../care/presentation/viewmodels/care_cubit.dart';
import '../../../care/presentation/viewmodels/care_state.dart';
import '../../../hair_test/presentation/viewmodels/hair_test_cubit.dart';
import '../../../hair_test/presentation/viewmodels/hair_test_state.dart';
import '../../../hair_test/presentation/widgets/expert_review_notice_card.dart';
import '../../../shop/data/models/product_model.dart';
import '../../../shop/data/repositories/product_repository_impl.dart';
import '../../../shop/domain/repositories/product_repository.dart';
import '../../../videos/data/repositories/video_repository_impl.dart';
import '../../../videos/domain/models/video_story_model.dart';
import '../../../videos/domain/repositories/video_repository.dart';
import '../../../videos/presentation/viewmodels/video_availability_notifier.dart';
import '../../data/content_api.dart';
import '../../../app_config/presentation/viewmodels/app_config_cubit.dart';
import '../../../app_config/presentation/viewmodels/app_config_state.dart';
import '../../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../../reviews/data/datasources/review_remote_data_source.dart';
import '../../../reviews/data/models/review_model.dart';
import '../../../reviews/presentation/widgets/google_reviews_section.dart';
import '../../domain/models/home_action_card.dart';
import '../viewmodels/home_journey_selector.dart';
import '../viewmodels/home_summary_cubit.dart';
import '../viewmodels/home_summary_state.dart';
import '../../../treatment/presentation/widgets/clinical_report_card.dart';
import '../widgets/medicine_card.dart';

String resolveHomeContentPlatform({
  required bool isWeb,
  required TargetPlatform targetPlatform,
}) {
  if (isWeb) return 'web';
  return targetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
}

class HomeView extends StatefulWidget {
  final VoidCallback onStartHairTest;
  final VideoRepository? videoRepository;
  final ProductRepository? productRepository;
  final HomeSummaryCubit? homeSummaryCubit;
  final ReviewRemoteDataSource? reviewDataSource;
  final ContentApi? contentApi;

  const HomeView({
    super.key,
    required this.onStartHairTest,
    this.videoRepository,
    this.productRepository,
    this.homeSummaryCubit,
    this.reviewDataSource,
    this.contentApi,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  Future<List<VideoStoryModel>>? _videoStoriesFuture;
  Future<List<ProductItem>>? _productsFuture;
  Future<List<ReviewModel>>? _reviewsFuture;
  Future<GoogleReviewsPayload>? _googleReviewsFuture;
  Future<List<ContentItem>>? _tipsFuture;
  Future<List<ContentItem>>? _faqsFuture;
  Future<List<ContentItem>>? _bannersFuture;
  int _heroPageIndex = 0;
  late final ContentApi _contentApi;
  bool _homeContentLoaded = false;
  bool? _videosEnabled;
  bool? _shopEnabled;
  bool? _reviewsEnabled;
  List<ContentItem> _sduiOverlays = const [];
  final Set<String> _shownSduiThisSession = <String>{};
  StreamSubscription<String>? _sduiEventSubscription;
  bool _homeOverlayCheckQueued = false;
  bool _sduiOverlayShowing = false;

  void _fetchVideoStories() {
    _videoStoriesFuture = widget.videoRepository == null && _isTestExecution
        ? Future.value(const <VideoStoryModel>[]).then((items) {
            VideoAvailabilityNotifier.instance.updateAvailability(
              items.isNotEmpty,
            );
            return items;
          })
        : (widget.videoRepository ?? VideoRepositoryImpl())
              .getVideos(limit: 6, placement: 'home')
              .then((res) {
                final hasStories = res.items.isNotEmpty;
                VideoAvailabilityNotifier.instance.updateAvailability(
                  hasStories,
                );
                return res.items;
              });
  }

  void _fetchProducts() {
    _productsFuture = widget.productRepository == null && _isTestExecution
        ? Future.value(const <ProductItem>[])
        : (widget.productRepository ?? ProductRepositoryImpl())
              .getProducts(limit: 6)
              .then((res) => res.items);
  }

  void _fetchReviews() {
    if (widget.reviewDataSource != null) {
      _reviewsFuture = widget.reviewDataSource!.getReviews();
      _googleReviewsFuture = widget.reviewDataSource!.getGoogleReviews();
    } else {
      _reviewsFuture = _isTestExecution
          ? Future.value(const <ReviewModel>[])
          : ReviewRemoteDataSource().getReviews();
      _googleReviewsFuture = _isTestExecution
          ? Future.value(GoogleReviewsPayload.empty())
          : ReviewRemoteDataSource().getGoogleReviews();
    }
  }

  void _loadHomeContent({bool forceRefresh = false}) {
    if (_isTestExecution && widget.contentApi == null) {
      _tipsFuture = Future.value(const <ContentItem>[]);
      _faqsFuture = Future.value(const <ContentItem>[]);
      _bannersFuture = Future.value(const <ContentItem>[]);
      _homeContentLoaded = true;
      return;
    }
    final platform = resolveHomeContentPlatform(
      isWeb: kIsWeb,
      targetPlatform: defaultTargetPlatform,
    );
    final Future<List<ContentItem>> content = _contentApi
        .getPublishedHomeContent(platform: platform, forceRefresh: forceRefresh)
        .then<List<ContentItem>>((items) async {
          if (items != null) return items;
          return _contentApi.getPublishedContent(
            types: const ['tip', 'faq', 'banner'],
            platform: platform,
            placement: 'home',
            limit: 100,
            forceRefresh: forceRefresh,
          );
        });
    content
        .then((items) {
          if (!mounted) return;
          _sduiOverlays = items
              .where((item) {
                final type = item.type.trim().toLowerCase();
                return type == 'dialog' || type == 'bottom_sheet';
              })
              .toList(growable: false);
          if (_homeOverlayCheckQueued) return;
          _homeOverlayCheckQueued = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _homeOverlayCheckQueued = false;
            if (mounted) {
              unawaited(_showMatchingSduiOverlay(triggerType: 'home_entry'));
              SduiOverlayEventBus.emit('home.entered');
            }
          });
        })
        .catchError((Object _) {});
    _tipsFuture = content.then(
      (items) => items
          .where((item) => item.type.trim().toLowerCase() == 'tip')
          .toList(),
    );
    _faqsFuture = content.then(
      (items) => items
          .where((item) => item.type.trim().toLowerCase() == 'faq')
          .toList(),
    );
    _bannersFuture = content.then(
      (items) => items.any((item) => item.id == '__empty_home_layout__')
          ? const [
              ContentItem(
                id: '__empty_home_layout__',
                type: '__empty_home_layout__',
                title: '',
              ),
            ]
          : items
                .where((item) => item.type.trim().toLowerCase() == 'banner')
                .toList(),
    );
    _homeContentLoaded = true;
  }

  void _syncOptionalHomeRequests(AppConfigState? config, {bool force = false}) {
    if (!_homeContentLoaded) {
      _loadHomeContent(forceRefresh: widget.contentApi != null ? true : force);
    }
    // The root config cubit serves cached flags immediately, then revalidates.
    // Wait for that first load when no cached flags exist so disabled sections
    // do not issue avoidable Worker requests during startup.
    if (config?.isLoading == true) return;

    final videosEnabled = config?.isFeatureEnabled('videos') ?? true;
    final shopEnabled = config?.isFeatureEnabled('shop') ?? true;
    final reviewsEnabled = config?.isFeatureEnabled('reviews') ?? true;

    if (videosEnabled && (force || _videosEnabled != true)) {
      _fetchVideoStories();
    } else if (!videosEnabled && _videosEnabled != false) {
      _videoStoriesFuture = Future.value(const <VideoStoryModel>[]);
      VideoAvailabilityNotifier.instance.updateAvailability(false);
    }
    if (shopEnabled && (force || _shopEnabled != true)) {
      _fetchProducts();
    } else if (!shopEnabled && _shopEnabled != false) {
      _productsFuture = Future.value(const <ProductItem>[]);
    }
    if (reviewsEnabled && (force || _reviewsEnabled != true)) {
      _fetchReviews();
    } else if (!reviewsEnabled && _reviewsEnabled != false) {
      _reviewsFuture = Future.value(const <ReviewModel>[]);
      _googleReviewsFuture = Future.value(GoogleReviewsPayload.empty());
    }

    _videosEnabled = videosEnabled;
    _shopEnabled = shopEnabled;
    _reviewsEnabled = reviewsEnabled;
  }

  static const bool _isFlutterTest = bool.fromEnvironment(
    'flutter.test',
    defaultValue: false,
  );

  bool get _isTestExecution =>
      _isFlutterTest ||
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _contentApi = widget.contentApi ?? ContentApi();
    _sduiEventSubscription = SduiOverlayEventBus.events.listen((eventKey) {
      unawaited(
        _showMatchingSduiOverlay(triggerType: 'app_event', eventKey: eventKey),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authState = context.read<AuthCubit?>()?.state;
    final token = authState?.sessionToken;
    final homeCubit =
        widget.homeSummaryCubit ?? context.read<HomeSummaryCubit?>();
    if (token != null && token.isNotEmpty && homeCubit?.sessionToken != token) {
      homeCubit?.loadHomeSummary(token);
    }
    _syncOptionalHomeRequests(context.read<AppConfigCubit?>()?.state);
  }

  @override
  void dispose() {
    unawaited(_sduiEventSubscription?.cancel());
    super.dispose();
  }

  Future<bool> _matchesSduiAudience(String? audience) async {
    final normalized = audience?.trim() ?? 'all';
    if (normalized.isEmpty || normalized == 'all') return true;
    try {
      final token = context.read<AuthCubit?>()?.state.sessionToken;
      if (token == null || token.isEmpty) return false;
      if (normalized == 'assessment_pending' ||
          normalized == 'assessment_completed') {
        final summary =
            (widget.homeSummaryCubit ?? context.read<HomeSummaryCubit?>())
                ?.state;
        final data = summary?.data;
        if (data == null ||
            summary!.isLoading ||
            summary.errorMessage != null) {
          return false;
        }
        return normalized == 'assessment_completed'
            ? data.hasCompletedAssessment
            : !data.hasCompletedAssessment;
      }
      if (normalized == 'no_orders') {
        final care = context.read<CareCubit>();
        final orders = await care.fetchPatientOrders(
          sessionToken: token,
          forceRefresh: true,
        );
        return orders.isEmpty;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<void> _showMatchingSduiOverlay({
    required String triggerType,
    String? eventKey,
  }) async {
    if (!mounted || _sduiOverlays.isEmpty || _sduiOverlayShowing) return;
    _sduiOverlayShowing = true;
    final now = DateTime.now();
    try {
      for (final item in _sduiOverlays) {
        final metadata = item.metadata;
        final configuredTrigger =
            metadata['triggerType']?.toString() ?? 'home_entry';
        if (configuredTrigger != triggerType) continue;
        if (triggerType == 'app_event' &&
            metadata['triggerValue'] != eventKey) {
          continue;
        }
        if (!await _matchesSduiAudience(
          metadata['targetAudience']?.toString(),
        )) {
          continue;
        }
        final startsAt = sduiScheduleInstant(
          metadata['startsAt']?.toString() ?? '',
        );
        final rawEnd = metadata['endsAt']?.toString() ?? '';
        final parsedEnd = sduiScheduleInstant(rawEnd);
        final end = parsedEnd == null
            ? null
            : RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawEnd)
            ? parsedEnd.add(const Duration(days: 1))
            : parsedEnd;
        if ((startsAt != null && now.isBefore(startsAt)) ||
            (end != null && !now.isBefore(end))) {
          continue;
        }
        if (metadata['enabled'] == false || metadata['dismissed'] == true) {
          continue;
        }
        if (_shownSduiThisSession.contains(item.id)) continue;
        final frequencyCap = metadata['frequencyCap']?.toString() ?? 'session';
        final dayKey =
            'sdui_daily_${item.id}_${now.year}-${now.month}-${now.day}';
        if (frequencyCap == 'daily' &&
            AppLocalCache.instance.containsKey(dayKey)) {
          continue;
        }
        final animation = metadata['animation'] is Map
            ? Map<String, dynamic>.from(metadata['animation'] as Map)
            : const <String, dynamic>{};
        final delay =
            (animation['delayMs'] is num
                    ? (animation['delayMs'] as num).toInt()
                    : 0)
                .clamp(0, 1500);
        if (delay > 0) {
          await Future<void>.delayed(Duration(milliseconds: delay));
        }
        if (!mounted) return;
        _shownSduiThisSession.add(item.id);
        if (frequencyCap == 'daily') {
          await AppLocalCache.instance.put(dayKey, true);
        }
        await _presentSduiOverlay(item, animation);
        return;
      }
    } finally {
      _sduiOverlayShowing = false;
    }
  }

  Future<void> _presentSduiOverlay(
    ContentItem item,
    Map<String, dynamic> animation,
  ) async {
    if (!mounted) return;
    final preset = animation['preset']?.toString() ?? 'fade_slide';
    final durationMs =
        (animation['durationMs'] is num
                ? (animation['durationMs'] as num).toInt()
                : 320)
            .clamp(0, 1200);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: durationMs);
    final metadata = item.metadata;
    final dismissible = metadata['dismissible'] != false;
    final isSheet = item.type.trim().toLowerCase() == 'bottom_sheet';
    final destination = AppDestination.fromBannerRoute(item.actionUrl);
    void onAction(BuildContext overlayContext) {
      Navigator.of(overlayContext).pop();
      final location = destination?.location;
      if (location != null && mounted) context.go(location);
    }

    if (isSheet) {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        isDismissible: dismissible,
        enableDrag: dismissible,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _SduiOverlayCard(
          item: item,
          metadata: metadata,
          animationPreset: preset,
          duration: duration,
          onAction: () => onAction(sheetContext),
        ),
      );
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: dismissible,
      barrierLabel: 'Dismiss ${item.title}',
      barrierColor: Colors.black54,
      transitionDuration: duration,
      pageBuilder: (dialogContext, _, _) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _SduiOverlayCard(
            item: item,
            metadata: metadata,
            animationPreset: preset,
            duration: duration,
            onAction: () => onAction(dialogContext),
          ),
        ),
      ),
      transitionBuilder: (dialogContext, animationValue, _, child) {
        final curved = CurvedAnimation(
          parent: animationValue,
          curve: Curves.easeOutCubic,
        );
        return switch (preset) {
          'none' => child,
          'fade' => FadeTransition(opacity: curved, child: child),
          'scale' => ScaleTransition(
            scale: Tween<double>(begin: .94, end: 1).animate(curved),
            child: FadeTransition(opacity: curved, child: child),
          ),
          'slide_up' => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, .08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
          _ => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, .05),
              end: Offset.zero,
            ).animate(curved),
            child: FadeTransition(opacity: curved, child: child),
          ),
        };
      },
    );
  }

  Widget _revealSection(int _, Widget child) => RepaintBoundary(child: child);

  Future<void> _launchWhatsapp() async {
    final success = await WhatsAppLauncher.launchGeneralConsultation();
    if (!success && mounted) {
      AppToast.showError(context, 'Could not open WhatsApp. Please try again.');
    }
  }

  Future<void> _requestDoctorReview(HairTestState state) async {
    final user = context.read<AuthCubit?>()?.state.user;
    final patientDatabaseId = user?.id.trim() ?? '';
    final patientCode = state.patientId?.trim().isNotEmpty == true
        ? state.patientId!.trim()
        : user?.patientId.trim() ?? '';
    final referenceNo = state.referenceNo?.trim() ?? '';
    if (patientDatabaseId.isEmpty ||
        patientCode.isEmpty ||
        referenceNo.isEmpty) {
      AppToast.showError(
        context,
        'Assessment details are not ready yet. Please try again shortly.',
      );
      return;
    }

    final launched = await WhatsAppLauncher.launchAssessmentReviewRequest(
      patientDatabaseId: patientDatabaseId,
      patientCode: patientCode,
      referenceNo: referenceNo,
    );
    if (!launched && mounted) {
      AppToast.showError(context, 'Could not open WhatsApp. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = context.watch<AppConfigCubit?>()?.state;
    final showShop = appConfig?.isFeatureEnabled('shop') ?? true;
    final showClinicAppointment =
        appConfig?.isFeatureEnabled('clinic_appointment') ?? true;
    final showReviews = appConfig?.isFeatureEnabled('reviews') ?? true;
    final showVideos = appConfig?.isFeatureEnabled('videos') ?? true;

    return BlocBuilder<HairTestCubit, HairTestState>(
      builder: (context, hairState) {
        final homeSummaryState = widget.homeSummaryCubit != null
            ? widget.homeSummaryCubit!.state
            : context.watch<HomeSummaryCubit?>()?.state;
        final summaryData = homeSummaryState?.data;
        final assessmentSummary = summaryData?.assessment;

        // Sync HairTestCubit silently in real time if home summary has authoritative data
        if (assessmentSummary != null) {
          final currentStatus = hairState.assessmentStatus.trim().toLowerCase();
          final summaryStatus = assessmentSummary.status.trim().toLowerCase();
          if (currentStatus != summaryStatus || !hairState.isCompleted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                context.read<HairTestCubit?>()?.syncFromHomeSummary(
                  status: assessmentSummary.status,
                  referenceNo: assessmentSummary.referenceNo,
                  stage: assessmentSummary.hairLossStage,
                  doctorReviewNote: assessmentSummary.doctorReviewNote,
                );
              }
            });
          }
        }

        final completed =
            hairState.isCompleted ||
            (summaryData?.hasCompletedAssessment ?? false) ||
            assessmentSummary != null;

        final doctorReviewComplete =
            assessmentSummary?.isReviewed ??
            (summaryData?.isReviewed ??
                (hairState.assessmentStatus == 'reviewed'));

        final isUnderReview =
            assessmentSummary?.isUnderReview ??
            (summaryData?.isUnderReview ??
                (hairState.assessmentStatus == 'under_review'));

        final aiReviewComplete =
            assessmentSummary?.aiReviewComplete ??
            (hairState.aiAssessment?.isAvailable == true &&
                !hairState.aiAssessment!.requiresClinician &&
                hairState.assessmentStatus != 'under_review');

        final assessmentReviewComplete =
            assessmentSummary?.assessmentReviewComplete ??
            (summaryData?.showTodayCard ??
                (doctorReviewComplete || aiReviewComplete));

        final showExpertCard =
            assessmentSummary?.showExpertReviewCard ??
            (summaryData?.showExpertReviewCard ??
                (completed && !assessmentReviewComplete));

        final hasDynamicCards = homeSummaryState?.hasCards ?? false;
        final showPendingStepper =
            !completed &&
            !(homeSummaryState?.actionCards.any((c) => c.isPendingAssessment) ??
                false);

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            final configCubit = context.read<AppConfigCubit?>();
            final hairTestCubit = context.read<HairTestCubit?>();
            final cubit =
                widget.homeSummaryCubit ?? context.read<HomeSummaryCubit?>();
            if (configCubit != null) {
              await configCubit.loadConfig(force: true);
            }
            _syncOptionalHomeRequests(configCubit?.state, force: true);
            _loadHomeContent(forceRefresh: true);
            final clinicalRefresh = hairTestCubit?.refreshClinicalReports();
            if (mounted) setState(() {});
            Future<void> settle<T>(Future<T> future) async {
              try {
                await future;
              } catch (_) {
                // FutureBuilder owns the section-level error and retry state.
              }
            }

            await Future.wait([
              if (_videosEnabled == true)
                settle(
                  _videoStoriesFuture ??
                      Future.value(const <VideoStoryModel>[]),
                ),
              if (_shopEnabled == true)
                settle(_productsFuture ?? Future.value(const <ProductItem>[])),
              if (_reviewsEnabled == true)
                settle(_reviewsFuture ?? Future.value(const <ReviewModel>[])),
              settle(_tipsFuture ?? Future.value(const <ContentItem>[])),
              settle(_faqsFuture ?? Future.value(const <ContentItem>[])),
              settle(_bannersFuture ?? Future.value(const <ContentItem>[])),
              settle(clinicalRefresh ?? Future<void>.value()),
              settle(cubit?.refresh() ?? Future<void>.value()),
            ]);
            if (mounted) setState(() {});
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(
                child: PublicCacheFreshnessNotice(
                  namespaces: {'home_content', 'products', 'videos', 'reviews'},
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _revealSection(0, _buildHeroSection(context)),

                    if (summaryData?.reminders.isNotEmpty == true)
                      _buildRemindersSection(context, summaryData!.reminders),

                    if (showPendingStepper) ...[
                      const SizedBox(height: 16),
                      _buildPendingAssessmentStepper(context, hairState),
                    ],

                    if (completed) ...[
                      const SizedBox(height: 16),
                      if (assessmentReviewComplete)
                        _buildTodayCard(context)
                      else if (showExpertCard)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: ExpertReviewNoticeCard(
                            state: hairState,
                            isReviewed: doctorReviewComplete,
                            isUnderReview: isUnderReview,
                            reviewerNameOverride: assessmentSummary?.doctorName,
                            layout: ExpertReviewCardLayout.detailed,
                            showProgress: true,
                            showReviewer: true,
                            actionLabel: 'View full report',
                            onPressed: () =>
                                context.push(RouteNames.assessmentResult),
                            secondaryActionLabel: 'Request doctor review',
                            onSecondaryPressed: () =>
                                _requestDoctorReview(hairState),
                          ),
                        ),
                    ],

                    _revealSection(
                      1,
                      _buildNewClinicalReportSection(context, homeSummaryState),
                    ),

                    if (showClinicAppointment) ...[
                      const SizedBox(height: 16),
                      _revealSection(2, _buildClinicAppointmentCard(context)),
                    ],

                    if (showShop) ...[
                      const SizedBox(height: 16),
                      _revealSection(3, _buildEssentialProducts(context)),
                    ],

                    if (!hasDynamicCards) ...[
                      const SizedBox(height: 16),
                      _revealSection(4, _buildUrgentCareCard()),
                    ],

                    if (showReviews) ...[
                      const SizedBox(height: 16),
                      _revealSection(5, _buildReviewsSection(context)),
                    ],

                    if (showVideos) ...[
                      _revealSection(6, _buildVideoStories(context)),
                    ],

                    const SizedBox(height: 16),
                    _revealSection(7, _buildExpertTips()),

                    const SizedBox(height: 16),
                    _revealSection(8, _buildCareSupport()),

                    const SizedBox(height: 16),
                    _revealSection(10, _buildFaqSection()),

                    const SizedBox(height: 16),
                    _revealSection(11, _buildCertifications()),

                    const SizedBox(height: 16),
                    _buildMedicalDisclaimer(),

                    const SizedBox(height: 28),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRemindersSection(
    BuildContext context,
    List<HomeReminder> reminders,
  ) {
    if (reminders.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14, left: 16, right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: reminders.map((reminder) {
          final isHighPriority = reminder.priority == 'high';
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: isHighPriority
                  ? const Color(0xFFFFFBEB)
                  : const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isHighPriority
                    ? const Color(0xFFFDE68A)
                    : const Color(0xFFBBF7D0),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: reminder.actionRoute != null
                    ? () {
                        final route = reminder.actionRoute!;
                        final targetRoute = route == '/appointments'
                            ? RouteNames.clinicAppointment
                            : route;
                        context.push(targetRoute);
                      }
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isHighPriority
                              ? const Color(0xFFF59E0B)
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          isHighPriority
                              ? LucideIcons.bellRing
                              : LucideIcons.calendarClock,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reminder.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isHighPriority
                                    ? const Color(0xFF92400E)
                                    : AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              reminder.message,
                              style: TextStyle(
                                fontSize: 12,
                                color: isHighPriority
                                    ? const Color(0xFFB45309)
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (reminder.actionRoute != null) ...[
                        const SizedBox(width: 8),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: isHighPriority
                              ? const Color(0xFF92400E)
                              : AppColors.primary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- SECTION 1: HERO SECTION ---
  Widget _buildHeroSkeleton(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final screenWidth = mediaQuery.size.width;
    final topPadding = mediaQuery.padding.top + kToolbarHeight;
    final imageWidth = (screenWidth * 0.50).clamp(150.0, 280.0);
    final minBannerHeight = topPadding + 155.0;
    final maxBannerHeight = math.max(minBannerHeight, 380.0);
    final bannerHeight = (screenHeight * 0.34).clamp(
      minBannerHeight,
      maxBannerHeight,
    );

    return Semantics(
      label: 'Loading home banners',
      child: AppSkeletonizer(
        key: const ValueKey('home_banner_loading'),
        enabled: true,
        effect: _kHomeShimmerEffect,
        containersColor: Colors.white,
        child: Container(
          height: bannerHeight,
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(36),
              bottomRight: Radius.circular(36),
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -28,
                bottom: 0,
                width: imageWidth + 28,
                height: 200,
                child: AppSkeletonizer.bone(
                  borderRadius: BorderRadius.circular(120),
                  color: AppColors.border,
                ),
              ),
              Positioned(
                left: 20,
                top: topPadding - 35,
                bottom: 16,
                width: screenWidth - imageWidth - 28,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppSkeletonizer.bone(
                      width: 106,
                      height: 22,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    const SizedBox(height: 14),
                    AppSkeletonizer.bone(width: 164, height: 24),
                    const SizedBox(height: 8),
                    AppSkeletonizer.bone(width: 130, height: 13),
                    const SizedBox(height: 16),
                    AppSkeletonizer.bone(
                      width: 124,
                      height: 38,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    final future = _bannersFuture;
    if (future == null) return _buildDefaultHeroSection(context);
    return FutureBuilder<List<ContentItem>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildHeroSkeleton(context);
        }
        final now = DateTime.now();
        final active = (snapshot.data ?? const <ContentItem>[])
            .where((item) {
              if (item.id == '__empty_home_layout__') return true;
              if (item.type.trim().toLowerCase() != 'banner') return false;
              final start = sduiScheduleInstant(
                item.metadata['startsAt']?.toString() ?? '',
              );
              final end = sduiScheduleInstant(
                item.metadata['endsAt']?.toString() ?? '',
              );
              final endExclusive = end == null
                  ? null
                  : RegExp(r'^\d{4}-\d{2}-\d{2}$')
                        .hasMatch(item.metadata['endsAt']?.toString() ?? '')
                  ? end.add(const Duration(days: 1))
                  : end;
              return (start == null || !now.isBefore(start)) &&
                  (endExclusive == null || now.isBefore(endExclusive));
            })
            .toList(growable: false);
        if (active.any((item) => item.id == '__empty_home_layout__')) {
          return const SizedBox.shrink();
        }
        final heroBanners = active
            .where((item) => item.metadata['bannerPlacement'] != 'Home card')
            .toList(growable: false);
        final cards = active
            .where((item) => item.metadata['bannerPlacement'] == 'Home card')
            .toList(growable: false);
        final hero = heroBanners.firstOrNull;
        final heroHeight = heroBanners
            .map((item) {
              final percent = item.metadata['heightPercent'] is num
                  ? (item.metadata['heightPercent'] as num).toDouble()
                  : 34.0;
              return (MediaQuery.sizeOf(context).height * percent / 100).clamp(
                140.0,
                480.0,
              );
            })
            .fold<double>(0, math.max);
        final currentHeroPage = heroBanners.isEmpty
            ? 0
            : _heroPageIndex.clamp(0, heroBanners.length - 1);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hero == null)
              _buildDefaultHeroSection(context)
            else if (heroBanners.length == 1)
              _buildManagedBanner(context, hero, isHero: true)
            else ...[
              SizedBox(
                key: const ValueKey('shared_home_hero_carousel'),
                height: heroHeight,
                child: PageView.builder(
                  itemCount: heroBanners.length,
                  onPageChanged: (index) {
                    if (mounted && index != _heroPageIndex) {
                      setState(() => _heroPageIndex = index);
                    }
                  },
                  itemBuilder: (context, index) => _buildManagedBanner(
                    context,
                    heroBanners[index],
                    isHero: true,
                  ),
                ),
              ),
              Semantics(
                liveRegion: true,
                label: 'Banner ${currentHeroPage + 1} of ${heroBanners.length}',
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(heroBanners.length, (index) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: index == currentHeroPage ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: index == currentHeroPage
                              ? AppColors.primary
                              : AppColors.border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              Text(
                '${currentHeroPage + 1} / ${heroBanners.length}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
            for (final card in cards)
              _buildManagedBanner(context, card, isHero: false),
          ],
        );
      },
    );
  }

  Color _bannerColor(dynamic value, Color fallback) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return fallback;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
  }

  Map<String, dynamic> _bannerLayer(
    ContentItem item,
    String id,
    Map<String, dynamic> fallback,
  ) {
    final layers = item.metadata['layers'];
    if (layers is! Map || layers[id] is! Map) return fallback;
    return {...fallback, ...Map<String, dynamic>.from(layers[id] as Map)};
  }

  Widget _buildManagedBanner(
    BuildContext context,
    ContentItem item, {
    required bool isHero,
  }) {
    final media = MediaQuery.of(context);
    final heroDefaults = <String, Map<String, dynamic>>{
      'image': {
        'x': 38,
        'y': 30,
        'width': 78,
        'height': 70,
        'z': 0,
        'visible': true,
        'fit': 'contain',
      },
      'badge': {
        'x': 6,
        'y': 17,
        'width': 49,
        'height': 12,
        'z': 2,
        'visible': true,
      },
      'title': {
        'x': 6,
        'y': 33,
        'width': 45,
        'height': 27,
        'z': 3,
        'visible': true,
      },
      'subtitle': {
        'x': 6,
        'y': 59,
        'width': 48,
        'height': 14,
        'z': 4,
        'visible': false,
      },
      'cta': {
        'x': 6,
        'y': 76,
        'width': 48,
        'height': 17,
        'z': 5,
        'visible': true,
      },
    };
    final cardDefaults = <String, Map<String, dynamic>>{
      'image': {
        'x': 0,
        'y': 0,
        'width': 100,
        'height': 100,
        'z': 0,
        'visible': true,
        'fit': 'cover',
      },
      'badge': {
        'x': 6,
        'y': 11,
        'width': 76,
        'height': 14,
        'z': 2,
        'visible': true,
      },
      'title': {
        'x': 6,
        'y': 45,
        'width': 87,
        'height': 24,
        'z': 3,
        'visible': true,
      },
      'subtitle': {
        'x': 6,
        'y': 68,
        'width': 87,
        'height': 16,
        'z': 4,
        'visible': true,
      },
      'cta': {
        'x': 6,
        'y': 84,
        'width': 62,
        'height': 14,
        'z': 5,
        'visible': true,
      },
    };
    final defaults = isHero ? heroDefaults : cardDefaults;
    final layers = <String, Map<String, dynamic>>{
      for (final id in defaults.keys) id: _bannerLayer(item, id, defaults[id]!),
      for (final id in ['extra1', 'extra2', 'extra3'])
        if (_bannerLayer(item, id, const {})['kind'] == 'text' ||
            _bannerLayer(item, id, const {})['kind'] == 'image')
          id: _bannerLayer(item, id, const {}),
    };
    double layerNumber(String id, String key, double fallback) {
      final value = layers[id]?[key];
      return value is num ? value.toDouble() : fallback;
    }

    final layerKeys =
        layers.keys.where((id) => layers[id]?['visible'] != false).toList()
          ..sort(
            (a, b) => layerNumber(a, 'z', 0).compareTo(layerNumber(b, 'z', 0)),
          );
    final appearance = item.metadata['appearance'] is Map
        ? Map<String, dynamic>.from(item.metadata['appearance'] as Map)
        : const <String, dynamic>{};
    double appearanceNumber(
      String key,
      double fallback,
      double min,
      double max,
    ) =>
        (appearance[key] is num
                ? (appearance[key] as num).toDouble()
                : fallback)
            .clamp(min, max)
            .toDouble();
    final fillOpacity = appearanceNumber('fillOpacity', 100, 0, 100) / 100;
    final cornerRadius = appearanceNumber('cornerRadius', 0, 0, 48);
    final strokeWidth = appearanceNumber('strokeWidth', 0, 0, 12);
    final strokeColor = _bannerColor(
      appearance['strokeColor'],
      AppColors.primaryDark,
    );
    final shadowOpacity = appearanceNumber('shadowOpacity', 0, 0, 100) / 100;
    final shadowColor = _bannerColor(
      appearance['shadowColor'],
      AppColors.primaryDark,
    );
    final bannerRadius = cornerRadius > 0
        ? BorderRadius.circular(cornerRadius)
        : isHero
        ? const BorderRadius.only(
            bottomLeft: Radius.circular(36),
            bottomRight: Radius.circular(36),
          )
        : BorderRadius.circular(18);
    final background = _bannerColor(
      item.metadata['backgroundColor'],
      const Color(0xFFFFF7ED),
    ).withValues(alpha: fillOpacity);
    final backgroundEnd = _bannerColor(
      item.metadata['backgroundColorEnd'],
      const Color(0xFFFDE68A),
    ).withValues(alpha: fillOpacity);
    final backgroundType =
        item.metadata['backgroundType']?.toString() ?? 'solid';
    final gradientAngle =
        (item.metadata['gradientAngle'] is num
                ? (item.metadata['gradientAngle'] as num).toDouble()
                : 135.0)
            .clamp(0.0, 360.0);
    final stopStart =
        ((item.metadata['gradientStopStart'] is num
                    ? (item.metadata['gradientStopStart'] as num).toDouble()
                    : 0.0) /
                100.0)
            .clamp(0.0, 1.0);
    final stopEnd =
        ((item.metadata['gradientStopEnd'] is num
                    ? (item.metadata['gradientStopEnd'] as num).toDouble()
                    : 100.0) /
                100.0)
            .clamp(0.0, 1.0);
    final centerX =
        ((item.metadata['gradientCenterX'] is num
                ? (item.metadata['gradientCenterX'] as num).toDouble()
                : 50.0) /
            50.0) -
        1.0;
    final centerY =
        ((item.metadata['gradientCenterY'] is num
                ? (item.metadata['gradientCenterY'] as num).toDouble()
                : 50.0) /
            50.0) -
        1.0;
    Gradient? bannerGradient;
    if (backgroundType == 'linear') {
      final rad = (gradientAngle - 90.0) * math.pi / 180.0;
      final dx = math.cos(rad);
      final dy = math.sin(rad);
      bannerGradient = LinearGradient(
        begin: Alignment(-dx, -dy),
        end: Alignment(dx, dy),
        stops: [stopStart, stopEnd < stopStart ? stopStart : stopEnd],
        colors: [background, backgroundEnd],
      );
    } else if (backgroundType == 'radial') {
      bannerGradient = RadialGradient(
        center: Alignment(centerX.clamp(-1.0, 1.0), centerY.clamp(-1.0, 1.0)),
        radius: 0.85,
        stops: [stopStart, stopEnd < stopStart ? stopStart : stopEnd],
        colors: [background, backgroundEnd],
      );
    }
    final titleColor = _bannerColor(
      item.metadata['titleColor'],
      isHero ? AppColors.primaryDark : Colors.white,
    );
    final accentColor = _bannerColor(
      item.metadata['titleAccentColor'],
      AppColors.primary,
    );
    final subtitleColor = _bannerColor(
      item.metadata['subtitleColor'],
      isHero ? AppColors.secondaryDark : Colors.white,
    );
    final badgeBgColor = _bannerColor(
      item.metadata['badgeColor'],
      Colors.white.withValues(alpha: .92),
    );
    final badgeFgColor = _bannerColor(
      item.metadata['badgeTextColor'],
      AppColors.primary,
    );
    final ctaBgColor = _bannerColor(
      item.metadata['ctaColor'],
      AppColors.primaryDark,
    );
    final ctaFgColor = _bannerColor(
      item.metadata['ctaTextColor'],
      Colors.white,
    );
    final heightPercent =
        (item.metadata['heightPercent'] is num
                ? (item.metadata['heightPercent'] as num).toDouble()
                : (isHero ? 34.0 : 26.0))
            .clamp(18.0, 52.0);
    final height = (media.size.height * heightPercent / 100).clamp(
      140.0,
      480.0,
    );
    final accentText = item.metadata['richTextTitle'] == true
        ? item.metadata['titleAccentText']?.toString().trim() ?? ''
        : '';
    final rawAlignment = item.metadata['contentAlignment']?.toString().trim();
    final alignment = switch (rawAlignment) {
      'center' => TextAlign.center,
      'right' => TextAlign.right,
      _ => TextAlign.left,
    };
    final centerAlignment = switch (rawAlignment) {
      'center' => Alignment.center,
      'right' => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    final topAlignment = switch (rawAlignment) {
      'center' => Alignment.topCenter,
      'right' => Alignment.topRight,
      _ => Alignment.topLeft,
    };
    final destination = AppDestination.fromBannerRoute(item.actionUrl);
    final targetLocation = destination?.location;
    final bannerAnimation = item.metadata['animation'] is Map
        ? Map<String, dynamic>.from(item.metadata['animation'] as Map)
        : const <String, dynamic>{};

    Widget renderLayer(String id) {
      final layer = layers[id]!;
      final typography = item.metadata['typography'];
      if (id.startsWith('extra')) {
        if (layer['kind'] == 'image') {
          final url = layer['src']?.toString().trim() ?? '';
          if (!url.startsWith('https://')) return const SizedBox.shrink();
          return CustomCachedImage(
            imageUrl: url,
            fit: layer['fit'] == 'cover' ? BoxFit.cover : BoxFit.contain,
            borderRadius: 0,
            errorWidget: const SizedBox.expand(),
          );
        }
        return Text(
          layer['text']?.toString() ?? '',
          overflow: TextOverflow.clip,
          style: _sduiTextStyle(
            TextStyle(
              color: _bannerColor(layer['color'], AppColors.primaryDark),
            ),
            typography,
            id,
          ),
        );
      }

      switch (id) {
        case 'image':
          final url = item.imageUrl.trim();
          final fit = layer['fit'] == 'cover' ? BoxFit.cover : BoxFit.contain;
          if (url.isEmpty) {
            if (!isHero) return const SizedBox.shrink();
            return Image.asset(
              'assets/images/hair_bennar.png',
              fit: fit,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            );
          }
          return CustomCachedImage(
            imageUrl: url,
            fit: fit,
            borderRadius: isHero ? 0 : 16,
            errorWidget: const SizedBox.expand(),
          );
        case 'badge':
          final rawBadge = item.metadata['badge']?.toString().trim() ?? '';
          final badge = rawBadge.isNotEmpty
              ? rawBadge
              : (item.metadata['category']?.toString().trim() ?? '');
          if (badge.isEmpty) return const SizedBox.shrink();
          return Align(
            alignment: centerAlignment,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBgColor,
                border: Border.all(color: badgeFgColor.withValues(alpha: .2)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sduiTextStyle(
                  TextStyle(
                    color: badgeFgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  typography,
                  'badge',
                ),
              ),
            ),
          );
        case 'title':
          final text = item.title.trim();
          final accentIndex = accentText.isEmpty
              ? -1
              : text.indexOf(accentText);
          final spans = accentIndex < 0
              ? <TextSpan>[TextSpan(text: text)]
              : <TextSpan>[
                  TextSpan(text: text.substring(0, accentIndex)),
                  TextSpan(
                    text: accentText,
                    style: TextStyle(color: accentColor),
                  ),
                  TextSpan(
                    text: text.substring(accentIndex + accentText.length),
                  ),
                ];
          return Align(
            alignment: topAlignment,
            child: Text.rich(
              TextSpan(
                style: _sduiTextStyle(
                  TextStyle(
                    color: titleColor,
                    fontSize: isHero ? 16 : 18,
                    fontWeight: FontWeight.w700,
                    height: 1.16,
                    letterSpacing: -.3,
                  ),
                  typography,
                  'title',
                ),
                children: spans,
              ),
              textAlign: _sduiTextAlign(typography, 'title', alignment),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          );
        case 'subtitle':
          final text = item.subtitle.trim();
          if (text.isEmpty) return const SizedBox.shrink();
          return Align(
            alignment: topAlignment,
            child: Text(
              text,
              textAlign: _sduiTextAlign(typography, 'subtitle', alignment),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: _sduiTextStyle(
                TextStyle(color: subtitleColor, fontSize: 12, height: 1.3),
                typography,
                'subtitle',
              ),
            ),
          );
        case 'cta':
          final label = item.metadata['ctaText']?.toString().trim() ?? '';
          if (label.isEmpty || targetLocation == null) {
            return const SizedBox.shrink();
          }
          return Align(
            alignment: centerAlignment,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => context.push(targetLocation),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: ctaBgColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sduiTextStyle(
                            TextStyle(
                              color: ctaFgColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            typography,
                            'cta',
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(LucideIcons.arrowRight, size: 12, color: ctaFgColor),
                    ],
                  ),
                ),
              ),
            ),
          );
        default:
          return const SizedBox.shrink();
      }
    }

    final canvas = SizedBox(
      width: double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: bannerRadius,
          boxShadow: shadowOpacity > 0
              ? [
                  BoxShadow(
                    color: shadowColor.withValues(alpha: shadowOpacity),
                    blurRadius: appearanceNumber('shadowBlur', 0, 0, 48),
                    offset: Offset(0, appearanceNumber('shadowY', 4, -24, 24)),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: bannerRadius,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: bannerRadius,
              border: strokeWidth > 0
                  ? Border.all(color: strokeColor, width: strokeWidth)
                  : null,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bannerGradient == null ? background : null,
                gradient: bannerGradient,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final canvasHeight = constraints.maxHeight;
                  Widget buildPositionedLayer(String id) => Positioned(
                    left: width * layerNumber(id, 'x', 0) / 100,
                    top: canvasHeight * layerNumber(id, 'y', 0) / 100,
                    width: width * layerNumber(id, 'width', 100) / 100,
                    height: canvasHeight * layerNumber(id, 'height', 100) / 100,
                    child: _sduiLayerWidget(
                      renderLayer(id),
                      item.metadata['typography'],
                      id,
                    ),
                  );
                  final layersBeforeScrim = isHero
                      ? layerKeys
                      : layerKeys
                            .where((id) {
                              final z = layerNumber(id, 'z', 0);
                              return z < 1 || (z == 1 && id == 'image');
                            })
                            .toList(growable: false);
                  final layersAfterScrim = isHero
                      ? const <String>[]
                      : layerKeys
                            .where((id) {
                              final z = layerNumber(id, 'z', 0);
                              return z > 1 || (z == 1 && id != 'image');
                            })
                            .toList(growable: false);
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      for (final id in layersBeforeScrim)
                        buildPositionedLayer(id),
                      if (!isHero)
                        Positioned.fill(
                          key: const ValueKey('home_card_scrim'),
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: .52),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (final id in layersAfterScrim)
                        buildPositionedLayer(id),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final bannerCard = isHero
        ? canvas
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: canvas,
          );
    return _SduiBannerEntrance(
      key: ValueKey<String>('banner-motion-${item.id}'),
      preset: bannerAnimation['preset']?.toString() ?? 'none',
      durationMs: bannerAnimation['durationMs'] is num
          ? (bannerAnimation['durationMs'] as num).toInt().clamp(0, 1200)
          : 0,
      delayMs: bannerAnimation['delayMs'] is num
          ? (bannerAnimation['delayMs'] as num).toInt().clamp(0, 1500)
          : 0,
      child: bannerCard,
    );
  }

  Widget _buildDefaultHeroSection(BuildContext context) {
    final hairState = context.watch<HairTestCubit>().state;
    final hasCompletedAssessment = hairState.isCompleted;
    final hasAssessmentProgress = HomeJourneySelector.hasAssessmentProgress(
      hairState,
    );
    final mediaQuery = MediaQuery.of(context);
    final double screenHeight = mediaQuery.size.height;
    final double screenWidth = mediaQuery.size.width;
    final double topPadding = mediaQuery.padding.top + kToolbarHeight;
    final double imageWidth = (screenWidth * 0.50).clamp(150.0, 280.0);
    final double minBannerHeight = topPadding + 155.0;
    final double maxBannerHeight = math.max(minBannerHeight, 380.0);
    final double bannerHeight = (screenHeight * 0.34).clamp(
      minBannerHeight,
      maxBannerHeight,
    );

    return Column(
      children: [
        // Hero Image with Rounded Bottom using CustomCachedImage + Skeletonizer
        Container(
          height: bannerHeight,
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(36),
              bottomRight: Radius.circular(36),
            ),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(36),
              bottomRight: Radius.circular(36),
            ),
            child: Stack(
              children: [
                // Crop the image into the right-hand panel so it sits close to
                // the headline instead of leaving a large empty image margin.
                Positioned(
                  bottom: 0,
                  right: -60,

                  child: SizedBox(
                    height: 200,
                    child: Image.asset(
                      'assets/images/hair_bennar.png',
                      // alignment: Alignment.center,
                      height: 200,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.shrink(),
                    ),
                  ),
                ),

                // Left-aligned content (Badge, Headline, CTA)
                Positioned(
                  left: 20,
                  top: topPadding - 35,
                  bottom: 16,
                  width: screenWidth - imageWidth - 28,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Neutral care badge; avoid unverified clinical claims.
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryDark.withValues(
                                alpha: 0.04,
                              ),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.heartPulse,
                              color: AppColors.primary,
                              size: 12,
                            ),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                'Personal Care',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ), ////////
                      ),
                      const SizedBox(height: 20),
                      RichText(
                        textAlign: TextAlign.left,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                            height: 1.25,
                            letterSpacing: -0.3,
                          ),
                          children: [
                            TextSpan(text: 'Your hair care\n'),
                            TextSpan(text: 'journey starts\n'),
                            TextSpan(
                              text: 'right here',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                      // CTA Button
                      AppButton(
                        height: 35,
                        text: hasCompletedAssessment
                            ? 'Connect with us'
                            : hasAssessmentProgress
                            ? 'Continue Test'
                            : 'Free Hair Test',
                        trailingIcon: hasCompletedAssessment
                            ? Image.asset(
                                "assets/icons/whatsapp.png",
                                height: 15,
                              )
                            : Icon(
                                LucideIcons.arrowRight,
                                size: 14,
                                color: Colors.white,
                              ),
                        variant: AppButtonVariant.filled,
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        borderRadius: BorderRadius.circular(25),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                        onPressed: hasCompletedAssessment
                            ? _launchWhatsapp
                            : widget.onStartHairTest,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewClinicalReportSection(
    BuildContext context,
    HomeSummaryState? summaryState,
  ) {
    if (summaryState == null) return const SizedBox.shrink();

    final reportData = summaryState.data?.latestReport;
    final sharedCard = summaryState.actionCards
        .where((c) => c.isSharedReport)
        .firstOrNull;

    final reportId =
        reportData?['id']?.toString() ?? sharedCard?.entityId ?? '';
    if (reportId.isEmpty) return const SizedBox.shrink();

    final activeCubit =
        widget.homeSummaryCubit ?? context.read<HomeSummaryCubit?>();
    final isUnread = activeCubit?.isReportUnread(reportId) ?? true;
    if (!isUnread) return const SizedBox.shrink();

    final title =
        reportData?['title']?.toString() ??
        (sharedCard?.title.isNotEmpty == true
            ? sharedCard!.title
            : 'Clinical Doctor\'s Report');
    final fileName =
        reportData?['file_name']?.toString() ?? 'clinical_report.pdf';
    final bytes = reportData?['bytes'];
    final fileSize = bytes is num && bytes > 0
        ? _formatBytes(bytes)
        : 'PDF Document';
    final uploadedBy =
        reportData?['uploaded_by']?.toString() ?? 'Dr. Jai Bansal';
    final createdAtRaw =
        reportData?['created_at'] ?? sharedCard?.createdAt?.toIso8601String();
    final uploadDate = _formatReportDate(createdAtRaw);

    final isOpening = summaryState.openingReportId == reportId;

    return Padding(
      padding: const EdgeInsets.only(top: 16, left: 16, right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'Clinical Reports',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  context.push('${RouteNames.treatmentDetails}?tab=reports');
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View all',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 15,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClinicalReportCard(
            title: title,
            fileName: fileName,
            fileSize: fileSize,
            uploadedBy: 'Shared by $uploadedBy',
            uploadDate: uploadDate,
            isNew: true,
            isLoading: isOpening,
            onTap: () async {
              await activeCubit?.markSharedReportViewed(reportId);
              if (context.mounted) {
                context.push(
                  '${RouteNames.treatmentDetails}?tab=reports&report_id=$reportId',
                );
              }
            },
          ),
        ],
      ),
    );
  }

  String _formatReportDate(dynamic raw) {
    if (raw == null) return 'Recent';
    final date = DateTime.tryParse(raw.toString());
    if (date == null) return 'Recent';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatBytes(num bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${bytes.toInt()} B';
  }

  // --- SECTION 2: URGENT CARE CARD ---
  Widget _buildUrgentCareCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary5,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.primary100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'URGENT CARE',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Worried about hair fall?',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Talk with a specialist about your hair concerns and the care options that may suit you.',
              style: TextStyle(
                color: AppColors.secondaryDark,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _launchWhatsapp,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Consult a specialist',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      LucideIcons.arrowRight,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- SECTION 4: ESSENTIAL PRODUCTS ---
  Widget _buildEssentialProducts(BuildContext context) {
    return _EssentialProductsSection(
      productsFuture: _productsFuture,
      onRetry: () {
        _fetchProducts();
        if (mounted) setState(() {});
      },
    );
  }

  Widget _buildTodayCard(BuildContext context) {
    return BlocBuilder<CareCubit, CareState>(
      builder: (context, state) {
        final pendingTasks = state.routineTasks
            .where((task) => !task.isCompleted && !task.isSkipped)
            .toList();
        final nextTask = pendingTasks.isEmpty ? null : pendingTasks.first;
        final isComplete =
            state.routineTasks.isNotEmpty &&
            state.routineTasks.every((task) => task.isCompleted);
        final allTasksHandled =
            state.routineTasks.isNotEmpty &&
            state.routineTasks.every(
              (task) => task.isCompleted || task.isSkipped,
            );
        final routineActionLabel = state.routineTasks.isEmpty
            ? 'Set up routine'
            : isComplete || allTasksHandled
            ? 'View routine'
            : 'Continue routine';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.primary100),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x080D1B2A),
                  blurRadius: 14,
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
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primary5,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.sun,
                        color: AppColors.primary,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your care today',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    Text(
                      state.routineTasks.isEmpty
                          ? 'Set up'
                          : '${state.completedRoutineCount}/${state.routineTasks.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isComplete
                      ? 'You’ve completed today’s care steps.'
                      : nextTask == null
                      ? allTasksHandled
                            ? 'No care steps are left for today.'
                            : 'Add a care step to start tracking today.'
                      : 'Next up: ${nextTask.title}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.secondaryDark,
                  ),
                ),
                ...state.patientDietSuggestions
                    .where((item) => item.isDueOn(DateTime.now()))
                    .take(3)
                    .map(
                      (item) => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: item.isCompleted,
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        subtitle: const Text(
                          'Optional food idea',
                          style: TextStyle(fontSize: 12),
                        ),
                        onChanged: (value) => context
                            .read<CareCubit>()
                            .togglePatientDietSuggestion(
                              item.id,
                              value ?? false,
                            ),
                      ),
                    ),
                if (state.patientDietSuggestions.any(
                  (item) => item.isDueOn(DateTime.now()),
                ))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push(RouteNames.dietPlan),
                      child: const Text(
                        'View food schedule',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                if (state.isCareEventSyncPending) ...[
                  const SizedBox(height: 5),
                  const Text(
                    'Some check-ins are waiting to sync.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: state.routineProgress,
                    minHeight: 7,
                    backgroundColor: AppColors.primary5,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => context.push(RouteNames.routine),
                        icon: const Icon(LucideIcons.listChecks, size: 16),
                        label: Text(
                          routineActionLabel,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () =>
                            context.push(RouteNames.progress, extra: true),
                        icon: const Icon(LucideIcons.camera, size: 16),
                        label: const Text(
                          'Log progress',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingAssessmentStepper(
    BuildContext context,
    HairTestState hairState,
  ) {
    final hasProgress = HomeJourneySelector.hasAssessmentProgress(hairState);
    final currentStep = hairState.currentStep.clamp(0, hairState.totalSteps);
    final progressPercent = ((currentStep / hairState.totalSteps) * 100)
        .toInt();

    // Determine milestone statuses across 4 core clinical stages
    final stage1Done =
        hairState.currentStep > 0 ||
        hairState.stage != null ||
        hairState.primaryConcern != null;
    final stage2Done =
        hairState.currentStep > 2 ||
        (hairState.duration != null && hairState.dandruff != null);
    final stage3Done =
        hairState.currentStep > 5 ||
        (hairState.gutHealth != null &&
            hairState.stressLevel != null &&
            hairState.familyHistory != null);
    final stage4Done = hairState.photos.isNotEmpty || hairState.isCompleted;

    final stages = [
      (label: 'Pattern', isDone: stage1Done, stepNum: '1'),
      (label: 'Scalp', isDone: stage2Done, stepNum: '2'),
      (label: 'Habits', isDone: stage3Done, stepNum: '3'),
      (label: 'Photos', isDone: stage4Done, stepNum: '4'),
    ];

    int activeIndex = 0;
    if (stage1Done && !stage2Done) {
      activeIndex = 1;
    } else if (stage2Done && !stage3Done) {
      activeIndex = 2;
    } else if (stage3Done && !stage4Done) {
      activeIndex = 3;
    } else if (stage4Done) {
      activeIndex = 3;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C0D1B2A),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Icon, Title, Subtitle, and Pending Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Icon(
                    LucideIcons.clipboardCheck,
                    color: Color(0xFFD97706),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Hair & Scalp Assessment',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasProgress
                            ? 'In progress · Step ${currentStep + 1} of ${hairState.totalSteps} ($progressPercent%)'
                            : 'Pending assessment · Takes 2 minutes',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: AppColors.secondaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Text(
                    'PENDING',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 4-Stage Visual Stepper
            Row(
              children: [
                for (int i = 0; i < stages.length; i++) ...[
                  // Step Node
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: stages[i].isDone
                              ? const Color(0xFF10B981)
                              : i == activeIndex
                              ? AppColors.primary
                              : const Color(0xFFF3F4F6),
                          border: Border.all(
                            color: stages[i].isDone
                                ? const Color(0xFF059669)
                                : i == activeIndex
                                ? const Color(0xFF99F6E4)
                                : const Color(0xFFE5E7EB),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: stages[i].isDone
                              ? const Icon(
                                  LucideIcons.check,
                                  color: Colors.white,
                                  size: 14,
                                )
                              : Text(
                                  stages[i].stepNum,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: i == activeIndex
                                        ? Colors.white
                                        : const Color(0xFF9CA3AF),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        stages[i].label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: i == activeIndex
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: i == activeIndex
                              ? AppColors.primaryDark
                              : AppColors.secondaryDark,
                        ),
                      ),
                    ],
                  ),
                  // Connecting line between nodes
                  if (i < stages.length - 1)
                    Expanded(
                      child: Container(
                        height: 2.5,
                        margin: const EdgeInsets.only(
                          bottom: 16,
                          left: 4,
                          right: 4,
                        ),
                        decoration: BoxDecoration(
                          color: stages[i].isDone
                              ? const Color(0xFF10B981)
                              : const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // Clinical Explanation Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Row(
                children: [
                  Icon(
                    LucideIcons.shieldCheck,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Complete the assessment to view your screening result and next steps. Any clinician review will be shown separately.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // CTA Button to Resume / Start Assessment
            AppButton(
              width: double.infinity,
              height: 45,
              text: hasProgress
                  ? 'Resume Assessment (Step ${currentStep + 1} of ${hairState.totalSteps})'
                  : 'Start Free Hair Assessment',
              icon: const Icon(
                LucideIcons.playCircle,
                size: 16,
                color: Colors.white,
              ),
              variant: AppButtonVariant.filled,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              borderRadius: BorderRadius.circular(21),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
              onPressed: widget.onStartHairTest,
            ),
          ],
        ),
      ),
    );
  }

  // --- SECTION 6: SUPPORT THROUGH YOUR CARE JOURNEY ---
  Widget _buildCareSupport() {
    final trustPoints = [
      {
        'title': 'Personalized Guidance',
        'icon': LucideIcons.flaskConical,
        'bg': const Color(0xFFEAF1F6),
        'color': const Color(0xFF1A365D),
      },
      {
        'title': 'Doctor Support',
        'icon': LucideIcons.stethoscope,
        'bg': const Color(0xFFECFDF5),
        'color': const Color(0xFF0D9488),
      },
      {
        'title': 'Assessment Tools',
        'icon': LucideIcons.shieldCheck,
        'bg': const Color(0xFFFAF5FF),
        'color': const Color(0xFF7E22CE),
      },
      {
        'title': 'Clear Next Steps',
        'icon': LucideIcons.flower2,
        'bg': const Color(0xFFFFF7ED),
        'color': const Color(0xFFEA580C),
      },
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Support for your care journey',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Clinical standards, verified ingredients, and personalized trichology care.',
            style: TextStyle(fontSize: 12, color: AppColors.secondaryDark),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: trustPoints.length,
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 1.4,
            ),
            itemBuilder: (context, index) {
              final item = trustPoints[index];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary5,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.primary100),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: item['bg'] as Color,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          item['icon'] as IconData,
                          color: item['color'] as Color,
                          size: 22,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item['title'] as String,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVideoStories(BuildContext context) {
    return FutureBuilder<List<VideoStoryModel>>(
      future: _videoStoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          if (!VideoAvailabilityNotifier.instance.value) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildVideoStoriesHeader(context),
                const SizedBox(height: 16),
                SizedBox(
                  height: 240,
                  child: AppSkeletonizer(
                    enabled: true,
                    effect: _kHomeShimmerEffect,
                    containersColor: Colors.white,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: 4,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 16),
                      itemBuilder: (context, index) =>
                          const _VideoCardSkeleton(),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: TextButton.icon(
              onPressed: () {
                _fetchVideoStories();
                if (mounted) setState(() {});
              },
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Stories could not load. Tap to retry.'),
            ),
          );
        }

        final stories = snapshot.data ?? const <VideoStoryModel>[];
        if (stories.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildVideoStoriesHeader(context),
              const SizedBox(height: 16),
              SizedBox(
                height: 240,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: stories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, index) {
                    final story = stories[index];
                    return GestureDetector(
                      onTap: () {
                        final shell = StatefulNavigationShell.maybeOf(context);
                        if (shell != null) {
                          shell.goBranch(2);
                        }
                        context.go(
                          '${RouteNames.videos}?videoId=${Uri.encodeComponent(story.id)}',
                          extra: story.id,
                        );
                      },
                      child: _buildVideoCard(
                        image: story.effectiveThumbnail,
                        title: story.name,
                        subtitle: story.treatment.isNotEmpty
                            ? story.treatment
                            : story.caption,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVideoStoriesHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'Real Patient Stories',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              final shell = StatefulNavigationShell.maybeOf(context);
              if (shell != null) {
                shell.goBranch(2);
              }
              context.go(RouteNames.videos);
            },
            child: const Text(
              'Watch All',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoCard({
    required String image,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: 170,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomCachedImage(
            imageUrl: image,
            fit: BoxFit.cover,
            borderRadius: 0,
            errorWidget: Container(
              color: AppColors.primary100,
              child: const Icon(LucideIcons.video, color: AppColors.primary),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.8),
                ],
              ),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.white,
                  child: Icon(
                    LucideIcons.play,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClinicAppointmentCard(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2EAF3)),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.045),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary50,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  LucideIcons.calendarDays,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Clinic Consultation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 14,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Meet our care team in person.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppButton(
                height: 40,
                text: compact ? 'Book' : 'Book visit',
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                trailingIcon: const Icon(
                  LucideIcons.arrowRight,
                  size: 15,
                  color: Colors.white,
                ),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                borderRadius: BorderRadius.circular(30),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                semanticLabel: 'Book an in-clinic appointment',
                onPressed: () => context.push(RouteNames.clinicAppointment),
              ),
            ],
          ),
        );
      },
    ),
  );

  // --- SECTION 10: REVIEWS ---
  Widget _buildReviewsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<GoogleReviewsPayload>(
          future: _googleReviewsFuture,
          builder: (context, googleSnapshot) {
            if (googleSnapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: _HomeReviewHorizontalSkeleton(),
              );
            }
            final payload = googleSnapshot.data ?? GoogleReviewsPayload.empty();
            if (payload.reviews.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: GoogleReviewsSection(
                reviews: payload.reviews,
                googleMapsUrl: payload.googleMapsUrl,
                averageRating: payload.averageRating,
                onViewAll: () => context.push(RouteNames.reviews),
              ),
            );
          },
        ),
        FutureBuilder<List<ReviewModel>>(
          future: _reviewsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const _HomeReviewHorizontalSkeleton();
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: TextButton.icon(
                  onPressed: () {
                    _fetchReviews();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: const Text('Reviews could not load. Tap to retry.'),
                ),
              );
            }
            final reviews = snapshot.data ?? const <ReviewModel>[];
            if (reviews.isEmpty) {
              return const SizedBox.shrink();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Voices of Success',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => context.push(RouteNames.reviews),
                        child: const Text(
                          'All Reviews',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 175,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: reviews.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 16),
                    itemBuilder: (context, index) {
                      final r = reviews[index];
                      final initial = r.name.isNotEmpty ? r.name[0] : 'P';
                      return Container(
                        width: 280,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primary5,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppColors.primary100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppColors.primary,
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                      Row(
                                        children: List.generate(
                                          r.rating,
                                          (i) => const Icon(
                                            LucideIcons.star,
                                            color: AppColors.starGold,
                                            size: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              r.comment,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.secondaryDark,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // --- SECTION 11: EXPERT TIPS ---
  Widget _buildExpertTips() {
    return FutureBuilder<List<ContentItem>>(
      future: _tipsFuture,
      builder: (context, snapshot) {
        final List<Map<String, Object>> tips;
        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          tips = snapshot.data!
              .map(
                (item) => {
                  'icon': LucideIcons.lightbulb,
                  'title': item.title,
                  'desc': item.content,
                },
              )
              .toList();
        } else {
          tips = [
            {
              'icon': LucideIcons.flame,
              'title': 'Avoid excessive heat styling',
              'desc': 'High heat can dry and weaken hair strands. Use lower settings when possible.',
            },
            {
              'icon': LucideIcons.salad,
              'title': 'Protein-rich diet',
              'desc': 'Hair is built of keratin, requiring healthy dietary protein.',
            },
            {
              'icon': LucideIcons.brain,
              'title': 'Manage stress levels',
              'desc': 'Stress can affect hair shedding. Seek clinical advice if changes persist.',
            },
            {
              'icon': LucideIcons.droplets,
              'title': 'Gentle scalp care',
              'desc': 'Choose hair products that suit your scalp and follow clinician guidance.',
            },
          ];
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Expert Tips',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 156,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: tips.length,
                separatorBuilder: (context, index) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final t = tips[index];
                  return AppCard(
                    width: 250,
                    padding: const EdgeInsets.all(16),
                    color: AppColors.primary5,
                    borderColor: AppColors.primary100,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          t['icon'] as IconData,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t['title']! as String,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t['desc']! as String,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryDark,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // --- SECTION 13: FAQS ---
  Widget _buildFaqSection() {
    return FutureBuilder<List<ContentItem>>(
      future: _faqsFuture,
      builder: (context, snapshot) {
        final faqs = (snapshot.data ?? const <ContentItem>[])
            .map(
              (item) => {
                'question': item.title,
                'answer': item.content.isNotEmpty
                    ? item.content
                    : item.subtitle,
              },
            )
            .where(
              (item) =>
                  item['question']!.trim().isNotEmpty &&
                  item['answer']!.trim().isNotEmpty,
            )
            .toList();
        if (faqs.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Frequently Asked',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 14),
              ...faqs.map(
                (f) => _buildFaqItem(
                  question: f['question']!,
                  answer: f['answer']!,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFaqItem({required String question, required String answer}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: ThemeData(dividerColor: Colors.transparent),
          child: ExpansionTile(
            iconColor: AppColors.primary,
            collapsedIconColor: AppColors.textSecondary,
            title: Text(
              question,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                child: Text(
                  answer,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryDark,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- SECTION 14: CERTIFICATIONS ---
  Widget _buildCertifications() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Expanded(
            child: _buildCertBadge(
              'Clinically\nApproved',
              LucideIcons.badgeCheck,
            ),
          ),
          Expanded(
            child: _buildCertBadge('ISO\nCertified', LucideIcons.shieldPlus),
          ),
          Expanded(
            child: _buildCertBadge(
              'Dermatologist\nVerified',
              LucideIcons.stethoscope,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCertBadge(String title, IconData icon) {
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.primary5,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary100),
          ),
          child: Icon(icon, color: AppColors.primary, size: 24),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryDark,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMedicalDisclaimer() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(LucideIcons.shieldAlert, size: 16, color: Color(0xFF64748B)),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Clinical Medical Notice: Dr. Hair provides trichological wellness guidance, personalized follicular care plans, and licensed doctor consultations. Digital assessments are informational and do not replace emergency medical diagnosis or hospital care.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _sduiTextStyle(TextStyle base, dynamic styles, String id) {
  if (styles is! Map || styles[id] is! Map) return base;
  final style = styles[id] as Map;
  final size = style['size'];
  final weight = switch (style['weight']) {
    400 => FontWeight.w400,
    500 => FontWeight.w500,
    600 => FontWeight.w600,
    700 => FontWeight.w700,
    800 => FontWeight.w800,
    _ => null,
  };
  return base.copyWith(
    fontSize: size is num ? size.toDouble().clamp(10, 48).toDouble() : null,
    fontWeight: weight,
    fontStyle: style['italic'] == true ? FontStyle.italic : null,
    fontFamily: switch (style['family']) {
      'serif' => 'serif',
      'monospace' => 'monospace',
      _ => null,
    },
    height: style['lineHeight'] is num
        ? (style['lineHeight'] as num).toDouble().clamp(1, 2.5).toDouble()
        : null,
    letterSpacing: style['letterSpacing'] is num
        ? (style['letterSpacing'] as num).toDouble().clamp(-2, 8).toDouble()
        : null,
  );
}

TextAlign _sduiTextAlign(dynamic styles, String id, TextAlign fallback) {
  final align = styles is Map && styles[id] is Map ? styles[id]['align'] : null;
  return switch (align) {
    'left' => TextAlign.left,
    'center' => TextAlign.center,
    'right' => TextAlign.right,
    _ => fallback,
  };
}

Widget _sduiLayerWidget(
  Widget child,
  dynamic styles,
  String id, {
  bool allowWidth = false,
}) {
  if (styles is! Map || styles[id] is! Map) return child;
  final style = styles[id] as Map;
  double number(String key, double fallback, double min, double max) =>
      style[key] is num
      ? (style[key] as num).toDouble().clamp(min, max).toDouble()
      : fallback;
  Widget result = child;
  if (allowWidth && style['width'] is num) {
    result = FractionallySizedBox(
      widthFactor: number('width', 100, 20, 100) / 100,
      alignment: Alignment.centerLeft,
      child: result,
    );
  }
  result = Transform.translate(
    offset: Offset(
      number('offsetX', 0, -100, 100),
      number('offsetY', 0, -100, 100),
    ),
    child: Transform.rotate(
      angle: number('rotation', 0, -180, 180) * math.pi / 180,
      child: result,
    ),
  );
  return Opacity(opacity: number('opacity', 100, 0, 100) / 100, child: result);
}

class _SduiOverlayCard extends StatelessWidget {
  const _SduiOverlayCard({
    required this.item,
    required this.metadata,
    required this.animationPreset,
    required this.duration,
    required this.onAction,
  });

  final ContentItem item;
  final Map<String, dynamic> metadata;
  final String animationPreset;
  final Duration duration;
  final VoidCallback onAction;

  Color _color(dynamic value, Color fallback) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return fallback;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
  }

  double _number(dynamic value, double fallback, double min, double max) =>
      value is num ? value.toDouble().clamp(min, max).toDouble() : fallback;

  Gradient? _gradient(Color start, double opacity) {
    final type = metadata['backgroundType'];
    if (type != 'linear' && type != 'radial') return null;
    final end = _color(metadata['backgroundColorEnd'], start);
    final a = _number(metadata['gradientStopStart'], 0, 0, 100) / 100;
    final b = _number(metadata['gradientStopEnd'], 100, 0, 100) / 100;
    final colors = [
      start.withValues(alpha: opacity),
      end.withValues(alpha: opacity),
    ];
    final stops = [a, b < a ? a : b];
    if (type == 'radial') {
      return RadialGradient(
        center: Alignment(
          _number(metadata['gradientCenterX'], 50, 0, 100) / 50 - 1,
          _number(metadata['gradientCenterY'], 50, 0, 100) / 50 - 1,
        ),
        radius: .85,
        colors: colors,
        stops: stops,
      );
    }
    final angle =
        (_number(metadata['gradientAngle'], 135, 0, 360) - 90) * math.pi / 180;
    return LinearGradient(
      begin: Alignment(-math.cos(angle), -math.sin(angle)),
      end: Alignment(math.cos(angle), math.sin(angle)),
      colors: colors,
      stops: stops,
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = _color(metadata['backgroundColor'], Colors.white);
    final foreground = _color(metadata['textColor'], AppColors.primaryDark);
    final actionLabel =
        (metadata['ctaText']?.toString().trim().isNotEmpty ?? false)
        ? metadata['ctaText'].toString().trim()
        : 'Continue';
    final isSheet = item.type.trim().toLowerCase() == 'bottom_sheet';
    final hidden = metadata['hiddenLayers'] is List
        ? metadata['hiddenLayers'] as List
        : const [];
    final styles = metadata['typography'];
    final extraLayers = metadata['extraLayers'] is Map
        ? metadata['extraLayers'] as Map
        : const {};
    final sheetHeight = metadata['sheetHeightPercent'];
    final appearance = metadata['appearance'] is Map
        ? metadata['appearance'] as Map
        : const {};
    final opacity = _number(appearance['fillOpacity'], 100, 0, 100) / 100;
    final gradient = _gradient(background, opacity);
    final radius = _number(appearance['cornerRadius'], 0, 0, 48);
    final borderRadius = BorderRadius.vertical(
      top: Radius.circular(radius > 0 ? radius : (isSheet ? 24 : 20)),
      bottom: Radius.circular(isSheet ? 0 : (radius > 0 ? radius : 20)),
    );
    final strokeWidth = _number(appearance['strokeWidth'], 0, 0, 12);
    final shadowOpacity = _number(appearance['shadowOpacity'], 0, 0, 100) / 100;
    const defaultOrder = [
      'image',
      'title',
      'subtitle',
      'message',
      'extra1',
      'extra2',
      'extra3',
      'cta',
    ];
    final rawOrder = metadata['layerOrder'];
    final order = <String>{
      if (rawOrder is List)
        for (final id in rawOrder)
          if (id is String && defaultOrder.contains(id)) id,
      ...defaultOrder,
    };
    Widget renderLayer(String id) {
      if (hidden.contains(id)) return const SizedBox.shrink();
      switch (id) {
        case 'image':
          if (item.imageUrl.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: double.infinity,
                height: 150,
                child: CustomCachedImage(
                  imageUrl: item.imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: const SizedBox.shrink(),
                ),
              ),
            ),
          );
        case 'title':
          return Text(
            item.title,
            textAlign: _sduiTextAlign(styles, id, TextAlign.start),
            style: _sduiTextStyle(
              TextStyle(
                color: foreground,
                fontSize: 21,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
              styles,
              id,
            ),
          );
        case 'subtitle':
          if (item.subtitle.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              item.subtitle,
              textAlign: _sduiTextAlign(styles, id, TextAlign.start),
              style: _sduiTextStyle(
                TextStyle(
                  color: _color(
                    metadata['subtitleColor'],
                    foreground.withValues(alpha: .7),
                  ),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                styles,
                id,
              ),
            ),
          );
        case 'message':
          if (item.content.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              item.content,
              textAlign: _sduiTextAlign(styles, id, TextAlign.start),
              style: _sduiTextStyle(
                TextStyle(
                  color: _color(
                    metadata['messageColor'],
                    foreground.withValues(alpha: .78),
                  ),
                  fontSize: 14,
                  height: 1.5,
                ),
                styles,
                id,
              ),
            ),
          );
        case 'cta':
          if (item.actionUrl.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: _color(
                    metadata['ctaColor'],
                    AppColors.primary,
                  ),
                  foregroundColor: _color(
                    metadata['ctaTextColor'],
                    Colors.white,
                  ),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  actionLabel,
                  style: _sduiTextStyle(const TextStyle(), styles, id),
                ),
              ),
            ),
          );
        default:
          final layer = extraLayers[id];
          return layer is Map && layer['visible'] != false
              ? _buildExtraLayer(layer, styles, id, foreground)
              : const SizedBox.shrink();
      }
    }

    final card = Material(
      color: gradient == null
          ? background.withValues(alpha: opacity)
          : Colors.transparent,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: strokeWidth > 0
                ? Border.all(
                    color: _color(
                      appearance['strokeColor'],
                      AppColors.primaryDark,
                    ),
                    width: strokeWidth,
                  )
                : null,
          ),
          child: SafeArea(
            top: !isSheet,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: isSheet && sheetHeight is num
                    ? MediaQuery.sizeOf(context).height *
                          (sheetHeight.toDouble().clamp(20, 90) / 100)
                    : 0,
                maxHeight: MediaQuery.sizeOf(context).height * .90,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isSheet)
                      Center(
                        child: Container(
                          width: 34,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        tooltip: 'Close message',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x, size: 18),
                      ),
                    ),
                    for (final id in order)
                      _sduiLayerWidget(
                        renderLayer(id),
                        styles,
                        id,
                        allowWidth: true,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!isSheet || duration == Duration.zero || animationPreset == 'none') {
      return shadowOpacity > 0
          ? DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                boxShadow: [
                  BoxShadow(
                    color: _color(
                      appearance['shadowColor'],
                      AppColors.primaryDark,
                    ).withValues(alpha: shadowOpacity),
                    blurRadius: _number(appearance['shadowBlur'], 0, 0, 48),
                    offset: Offset(
                      0,
                      _number(appearance['shadowY'], 4, -24, 24),
                    ),
                  ),
                ],
              ),
              child: card,
            )
          : card;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        final offset =
            animationPreset == 'slide_up' || animationPreset == 'fade_slide'
            ? Offset(0, .12 * (1 - value))
            : Offset.zero;
        final scale = animationPreset == 'scale' ? .96 + (.04 * value) : 1.0;
        return Opacity(
          opacity: animationPreset == 'none' ? 1 : value,
          child: Transform.translate(
            offset: offset,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: card,
    );
  }

  Widget _buildExtraLayer(
    Map layer,
    dynamic styles,
    String id,
    Color foreground,
  ) {
    if (layer['kind'] == 'image') {
      final url = layer['src']?.toString() ?? '';
      if (!url.startsWith('https://')) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
          width: double.infinity,
          height: 140,
          child: CustomCachedImage(
            imageUrl: url,
            fit: BoxFit.contain,
            borderRadius: 0,
            errorWidget: const SizedBox.shrink(),
          ),
        ),
      );
    }
    if (layer['kind'] != 'text') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        layer['text']?.toString() ?? '',
        textAlign: _sduiTextAlign(styles, id, TextAlign.start),
        style: _sduiTextStyle(
          TextStyle(color: _color(layer['color'], foreground), fontSize: 14),
          styles,
          id,
        ),
      ),
    );
  }
}

class _SduiBannerEntrance extends StatefulWidget {
  const _SduiBannerEntrance({
    super.key,
    required this.preset,
    required this.durationMs,
    required this.delayMs,
    required this.child,
  });

  final String preset;
  final int durationMs;
  final int delayMs;
  final Widget child;

  @override
  State<_SduiBannerEntrance> createState() => _SduiBannerEntranceState();
}

class _SduiBannerEntranceState extends State<_SduiBannerEntrance>
    with TickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.durationMs),
  );
  Timer? _delayTimer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context) ||
        widget.preset == 'none' ||
        widget.durationMs == 0) {
      _controller.value = 1;
      return;
    }
    _delayTimer = Timer(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void didUpdateWidget(covariant _SduiBannerEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.durationMs != widget.durationMs) {
      _controller.duration = Duration(milliseconds: widget.durationMs);
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.preset == 'none' ||
        widget.durationMs == 0 ||
        MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final value = Curves.easeOutCubic.transform(_controller.value);
        final usesFade =
            widget.preset == 'fade' ||
            widget.preset == 'fade_slide' ||
            widget.preset == 'scale';
        final offset =
            widget.preset == 'slide_up' || widget.preset == 'fade_slide'
            ? Offset(0, .06 * (1 - value))
            : Offset.zero;
        final scale = widget.preset == 'scale' ? .96 + .04 * value : 1.0;
        return Opacity(
          opacity: usesFade ? value : 1,
          child: Transform.translate(
            offset: offset,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

class _EssentialProductsSection extends StatelessWidget {
  final Future<List<ProductItem>>? productsFuture;
  final VoidCallback? onRetry;

  const _EssentialProductsSection({this.productsFuture, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final appConfig = context.watch<AppConfigCubit?>()?.state;
    final bool isShopEnabled = appConfig?.isFeatureEnabled('shop') ?? true;
    if (!isShopEnabled) return const SizedBox.shrink();

    return FutureBuilder<List<ProductItem>>(
      future: productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 12),
              SizedBox(
                height: 270,
                child: AppSkeletonizer(
                  enabled: true,
                  effect: _kHomeShimmerEffect,
                  containersColor: Colors.white,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: 3,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 14),
                    itemBuilder: (context, index) =>
                        const _MedicineCardSkeleton(),
                  ),
                ),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Products could not load. Tap to retry.'),
            ),
          );
        }
        final products = snapshot.data ?? const <ProductItem>[];
        if (products.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            SizedBox(
              height:
                  272 +
                  math.max(0, MediaQuery.textScalerOf(context).scale(14) - 14) *
                      6,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: products.length,
                separatorBuilder: (context, index) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final item = products[index];
                  return MedicineCard(
                    width: 200,
                    title: item.name,
                    desc: item.subtitle,
                    heroTag: 'product_image_${item.id}_0',
                    price: item.supplyPlans.isEmpty
                        ? 'Price unavailable'
                        : '₹${item.supplyPlans.first.price}',
                    imageUrl: item.images.isEmpty ? '' : item.images.first,
                    category: item.category.toLowerCase().contains('ayurveda')
                        ? MedicineCategory.ayurveda
                        : MedicineCategory.dermatologist,
                    rating: item.rating,
                    showAddToCart: false,
                    onTap: () => context.push(
                      AppDestination.product(item.id).location ??
                          RouteNames.products,
                      extra: item,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Essential Products',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Doctor-approved formulations & therapies',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => context.push(RouteNames.products),
            child: const Text(
              'See All',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clinical medical shimmer effect matching Dr. Hair design system
const _kHomeShimmerEffect = ShimmerEffect(
  baseColor: Color(0xFFE9EEF5),
  highlightColor: Colors.white,
  duration: Duration(milliseconds: 1400),
);

/// Skeleton placeholder for MedicineCard in the Essential Products section
class _MedicineCardSkeleton extends StatelessWidget {
  const _MedicineCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFE9EEF5),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 14,
                  width: 140,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9EEF5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 11,
                  width: 175,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9EEF5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      height: 15,
                      width: 55,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9EEF5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Container(
                      height: 14,
                      width: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9EEF5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton placeholder for Video Stories cards
class _VideoCardSkeleton extends StatelessWidget {
  const _VideoCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      height: 240,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFE9EEF5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.25),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(radius: 16, backgroundColor: Colors.white),
                const SizedBox(height: 10),
                Container(
                  height: 13,
                  width: 110,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  height: 10,
                  width: 75,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeReviewHorizontalSkeleton extends StatelessWidget {
  const _HomeReviewHorizontalSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 175,
      child: AppSkeletonizer(
        enabled: true,
        effect: _kHomeShimmerEffect,
        containersColor: Colors.white,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (_, _) => const _HomeReviewCardSkeleton(),
        ),
      ),
    );
  }
}

class _HomeReviewCardSkeleton extends StatelessWidget {
  const _HomeReviewCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AppSkeletonizer.bone(width: 90, height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSkeletonizer.bone(width: double.infinity, height: 12),
              const SizedBox(height: 6),
              AppSkeletonizer.bone(width: double.infinity, height: 12),
              const SizedBox(height: 6),
              AppSkeletonizer.bone(width: 150, height: 12),
            ],
          ),
          AppSkeletonizer.bone(width: 110, height: 13),
        ],
      ),
    );
  }
}
