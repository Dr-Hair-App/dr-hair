import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../../../care/presentation/widgets/care_widgets.dart';
import '../../domain/models/ai_assessment_model.dart';
import '../localization/assessment_translations.dart';
import '../viewmodels/hair_test_state.dart';
import '../viewmodels/hair_test_cubit.dart';

class _UploadedPhoto {
  final String label;
  final String path;

  const _UploadedPhoto({required this.label, required this.path});
}

/// Prominently displays the patient's uploaded scalp photos using the unified
/// Hair Progress Journey card design, with full pinch-to-zoom interactive viewer,
/// AI scalp verification indicators, and multilingual support.
class ScalpPhotosGalleryCard extends StatelessWidget {
  final HairTestState state;
  final AiAssessmentModel? aiAssessment;
  final AssessmentLanguage language;

  const ScalpPhotosGalleryCard({
    super.key,
    required this.state,
    this.aiAssessment,
    this.language = AssessmentLanguage.english,
  });

  void _showPhotoHistory(BuildContext context) {
    HapticFeedback.selectionClick();
    final cubit = context.read<HairTestCubit>();
    showAppleBottomSheet<void>(
      context,
      heightFactor: 0.84,
      builder: (sheetContext) => _AssessmentPhotoHistorySheet(
        cubit: cubit,
        language: language,
        buildGrid: (ctx, photos) => _buildPhotosGrid(ctx, photos),
        formatLabel: _formatCustomLabel,
      ),
    );
  }

  void _showFullScreenPhoto(
    BuildContext context,
    String imagePath,
    String title,
  ) {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                color: Colors.black,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.5,
                      child: buildCarePhotoWidget(
                        imagePath,
                        height: 400,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      color: Colors.black.withValues(alpha: 0.88),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Row(
                              children: [
                                const Icon(
                                  LucideIcons.camera,
                                  color: Colors.white70,
                                  size: 15,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(
                              AssessmentTranslations.t('close', language),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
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
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.65),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.x, size: 20),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCustomLabel(String rawKey) {
    final lower = rawKey
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim();
    if (lower.contains('front')) {
      return AssessmentTranslations.t('photo_front', language);
    }
    if (lower.contains('crown') || lower.contains('top')) {
      return AssessmentTranslations.t('photo_top', language);
    }
    if (lower.contains('left')) {
      return AssessmentTranslations.t('photo_left', language);
    }
    if (lower.contains('right')) {
      return AssessmentTranslations.t('photo_right', language);
    }
    if (lower.contains('back') || lower.contains('vertex')) {
      return AssessmentTranslations.t('photo_back', language);
    }
    if (lower.contains('side') || lower.contains('temple')) {
      return AssessmentTranslations.t('photo_side', language);
    }
    return rawKey
        .split(RegExp(r'[\s_\-]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ')
        .trim();
  }

  List<_UploadedPhoto> _collectAllUploadedPhotos() {
    final photos = <_UploadedPhoto>[];
    final paths = <String>{};
    void add(String label, String? value) {
      final path = value?.trim() ?? '';
      if (path.isNotEmpty && paths.add(path)) {
        photos.add(
          _UploadedPhoto(label: _formatCustomLabel(label), path: path),
        );
      }
    }

    // These maps describe the same upload; use only one representation.
    final source = state.photos.isNotEmpty
        ? state.photos
        : state.optimizedPhotos;
    for (final entry in source.entries) {
      add(entry.key, entry.value);
    }
    if (photos.isEmpty) {
      for (final item in aiAssessment?.scalpPhotoVerification ?? const []) {
        add(
          (item['angle'] ?? item['file_name'] ?? 'Scalp View').toString(),
          (item['url'] ??
                  item['photo_url'] ??
                  item['path'] ??
                  item['image_url'])
              ?.toString(),
        );
      }
    }
    return photos;
  }

  Widget _buildPhotoThumbnail({
    required BuildContext context,
    required String label,
    required String imagePath,
  }) {
    return GestureDetector(
      onTap: () => _showFullScreenPhoto(context, imagePath, label),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                buildCarePhotoWidget(imagePath, height: 112),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      LucideIcons.maximize2,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.secondaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosGrid(BuildContext context, List<_UploadedPhoto> photos) {
    if (photos.isEmpty) return const SizedBox.shrink();

    if (photos.length == 1) {
      return Row(
        children: [
          SizedBox(
            width: 120,
            child: _buildPhotoThumbnail(
              context: context,
              label: photos[0].label,
              imagePath: photos[0].path,
            ),
          ),
        ],
      );
    }

    if (photos.length == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _buildPhotoThumbnail(
              context: context,
              label: photos[0].label,
              imagePath: photos[0].path,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildPhotoThumbnail(
              context: context,
              label: photos[1].label,
              imagePath: photos[1].path,
            ),
          ),
        ],
      );
    }

    if (photos.length == 4) {
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildPhotoThumbnail(
                  context: context,
                  label: photos[0].label,
                  imagePath: photos[0].path,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPhotoThumbnail(
                  context: context,
                  label: photos[1].label,
                  imagePath: photos[1].path,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildPhotoThumbnail(
                  context: context,
                  label: photos[2].label,
                  imagePath: photos[2].path,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPhotoThumbnail(
                  context: context,
                  label: photos[3].label,
                  imagePath: photos[3].path,
                ),
              ),
            ],
          ),
        ],
      );
    }

    // For 3, 5, 6, or more photos: rows of 3 columns
    final rows = <Widget>[];
    for (var i = 0; i < photos.length; i += 3) {
      final chunk = photos.sublist(
        i,
        (i + 3 > photos.length) ? photos.length : i + 3,
      );
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = 0; j < 3; j++) ...[
              if (j > 0) const SizedBox(width: 8),
              if (j < chunk.length)
                Expanded(
                  child: _buildPhotoThumbnail(
                    context: context,
                    label: chunk[j].label,
                    imagePath: chunk[j].path,
                  ),
                )
              else
                const Expanded(child: SizedBox()),
            ],
          ],
        ),
      );
      if (i + 3 < photos.length) {
        rows.add(const SizedBox(height: 10));
      }
    }

    return Column(children: rows);
  }

  @override
  Widget build(BuildContext context) {
    final uploadedPhotos = _collectAllUploadedPhotos();
    final hasAnyPhotos = uploadedPhotos.isNotEmpty;

    // AI Scalp Verification check
    final isVerified =
        aiAssessment != null &&
        aiAssessment!.isAvailable &&
        aiAssessment!.scalpPhotoVerification.any(
          (p) =>
              p['status'] == 'hairDetected' ||
              p['verification_status'] == 'hairDetected',
        );

    final rawStage = state.stage?.trim();
    final stageText = rawStage != null && rawStage.isNotEmpty
        ? (rawStage.toLowerCase().startsWith('stage')
              ? rawStage.split(RegExp(r'[-–—]')).first.trim()
              : 'Stage $rawStage')
        : 'Assessment';

    const dateFormatted = 'Latest assessment';

    // AI Observation or summary
    final summary = aiAssessment?.summary.trim();
    final nextStep = aiAssessment?.nextStepReason.trim();
    final observationText = summary != null && summary.isNotEmpty
        ? summary
        : (nextStep != null && nextStep.isNotEmpty ? nextStep : '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary5,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                LucideIcons.camera,
                color: AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AssessmentTranslations.t('clinical_scalp_photos', language),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  Text(
                    AssessmentTranslations.t('scalp_photos_notice', language),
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
        const SizedBox(height: 12),

        // Hair Progress Journey Style Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Date, Stage & AI Verification status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary5,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.primary100),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.calendar,
                                size: 11,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  dateFormatted,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.shieldCheck,
                                size: 11,
                                color: Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 5),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 110,
                                ),
                                child: Text(
                                  stageText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E40AF),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasAnyPhotos)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFBBF7D0),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LucideIcons.images,
                                  size: 11,
                                  color: Color(0xFF16A34A),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${uploadedPhotos.length} ${uploadedPhotos.length == 1 ? "Photo" : "Photos"}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isVerified
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isVerified
                            ? const Color(0xFFA7F3D0)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isVerified
                              ? LucideIcons.sparkles
                              : LucideIcons.camera,
                          size: 12,
                          color: isVerified
                              ? const Color(0xFF059669)
                              : AppColors.secondaryDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isVerified
                              ? AssessmentTranslations.t(
                                  'ai_verified_badge',
                                  language,
                                )
                              : AssessmentTranslations.t(
                                  'assessment_intake_badge',
                                  language,
                                ),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isVerified
                                ? const Color(0xFF059669)
                                : AppColors.secondaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (hasAnyPhotos) ...[
                _buildPhotosGrid(context, uploadedPhotos),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: OutlinedButton.icon(
                    onPressed: () => _showPhotoHistory(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryDark,
                      backgroundColor: const Color(0xFFF8FAFC),
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      LucideIcons.images,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      AssessmentTranslations.text('More photos', language),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // AI Status & Quality Indicators (Matching Progress Journey)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    // Hair Loss / Shedding Level Indicator
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.activity,
                            size: 12,
                            color: Color(0xFF059669),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Loss Stage: ${state.stage ?? "Evaluation"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF059669),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Scalp / Dandruff Indicator
                    if (state.dandruff != null &&
                        state.dandruff!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.shieldAlert,
                              size: 12,
                              color: Color(0xFFEA580C),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Dandruff: ${state.dandruff}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFEA580C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),

                // AI Clinical Observation Note (Matching Progress Journey Note container)
                if (observationText.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary5,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primary100),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.sparkles,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AssessmentTranslations.t(
                                  'ai_clinical_observation',
                                  language,
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                observationText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primaryDark,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ] else ...[
                // Empty placeholder when no photos are attached
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.imageOff,
                        size: 28,
                        color: AppColors.secondaryDark,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AssessmentTranslations.t(
                                'no_scalp_photos',
                                language,
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AssessmentTranslations.t(
                                'scalp_photos_benefit_desc',
                                language,
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.secondaryDark,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showPhotoHistory(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryDark,
                      backgroundColor: const Color(0xFFF8FAFC),
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      LucideIcons.images,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      AssessmentTranslations.text('More photos', language),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AssessmentPhotoHistorySheet extends StatefulWidget {
  final HairTestCubit cubit;
  final AssessmentLanguage language;
  final Widget Function(BuildContext context, List<_UploadedPhoto> photos)
  buildGrid;
  final String Function(String rawKey) formatLabel;

  const _AssessmentPhotoHistorySheet({
    required this.cubit,
    required this.language,
    required this.buildGrid,
    required this.formatLabel,
  });

  @override
  State<_AssessmentPhotoHistorySheet> createState() =>
      _AssessmentPhotoHistorySheetState();
}

class _AssessmentPhotoHistorySheetState
    extends State<_AssessmentPhotoHistorySheet> {
  Future<Map<String, dynamic>>? _request;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final token = widget.cubit.sessionToken;
    if (token != null && token.isNotEmpty) {
      _request = widget.cubit.clinicalApi.getClinicalRecord(token);
    } else {
      _request = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 5, 14, 10),
              child: Row(
                children: [
                  Text(
                    AssessmentTranslations.text(
                      'Assessment photo history',
                      widget.language,
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primaryDark,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_request == null) {
      return _buildMessageState(
        icon: LucideIcons.lock,
        iconBg: AppColors.primary5,
        iconColor: AppColors.primary,
        message: AssessmentTranslations.text(
          'Sign in to view photo history.',
          widget.language,
        ),
      );
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _request,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData &&
            !snapshot.hasError) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        if (snapshot.hasError) {
          return _buildMessageState(
            icon: LucideIcons.circleAlert,
            iconBg: const Color(0xFFFEF2F2),
            iconColor: const Color(0xFFDC2626),
            message: AssessmentTranslations.text(
              'Could not load photo history.',
              widget.language,
            ),
            actionLabel: AssessmentTranslations.text(
              'Try again',
              widget.language,
            ),
            onAction: () => setState(_load),
          );
        }

        final records = (snapshot.data?['assessments'] as List? ?? [])
            .whereType<Map>()
            .where(
              (record) =>
                  record['status'] != 'draft' &&
                  (record['scalp_photos'] as List? ?? []).whereType<Map>().any(
                    (p) => (p['url']?.toString().trim() ?? '').isNotEmpty,
                  ),
            )
            .toList();

        if (records.isEmpty) {
          return _buildMessageState(
            icon: LucideIcons.imageOff,
            iconBg: const Color(0xFFF1F5F9),
            iconColor: AppColors.secondaryDark,
            message: AssessmentTranslations.text(
              'No assessment photos found.',
              widget.language,
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          itemCount: records.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final record = records[index];
            final date = DateTime.tryParse(
              record['created_at']?.toString() ?? '',
            )?.toLocal();
            final rawStage =
                (record['stage'] ?? record['hair_loss_stage'] ?? '')
                    .toString()
                    .trim();
            final photos = (record['scalp_photos'] as List)
                .whereType<Map>()
                .where((p) => (p['url']?.toString().trim() ?? '').isNotEmpty)
                .map(
                  (p) => _UploadedPhoto(
                    label: widget.formatLabel(
                      (p['angle'] ?? p['file_name'] ?? 'Scalp').toString(),
                    ),
                    path: p['url'].toString().trim(),
                  ),
                )
                .toList();

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary5,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.primary100),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.calendar,
                                    size: 12,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    date == null
                                        ? 'Assessment'
                                        : '${date.day} ${careMonthName(date.month)} ${date.year} · ${TimeOfDay.fromDateTime(date).format(context)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (rawStage.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  rawStage,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E40AF),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Text(
                          '${photos.length} ${photos.length == 1 ? "Photo" : "Photos"}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  widget.buildGrid(context, photos),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMessageState({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 26, color: iconColor),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(LucideIcons.refreshCw, size: 15),
                  label: Text(actionLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
