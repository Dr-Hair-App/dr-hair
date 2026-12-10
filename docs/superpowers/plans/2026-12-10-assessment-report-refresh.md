# Assessment Report Screen Refresh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the assessment report a warm, photo-led Bumble-inspired opening while preserving its clinical information and actions.

**Architecture:** Add a feature-owned hero card and place it at the top of the existing report view. Read the first real uploaded scalp image from `HairTestState`, render through the existing `buildCarePhotoWidget` helper, and use a neutral designed placeholder when no photo exists.

**Tech Stack:** Flutter, Material UI, Lucide icons, existing Dr. Hair colors and photo helper.

**Spec:** `docs/superpowers/specs/2026-12-10-assessment-report-bumble-inspired-design.md`

## Global Constraints

- Keep the report clearly clinical and specific to Dr. Hair.
- Use uploaded assessment photos only; do not add fabricated patient imagery or medical content.
- Preserve report content, state-dependent behavior, photo zoom, PDF/share, doctor contact, and care actions.
- Make no API, model, or navigation changes.

## Review Focus

- No uploaded photo: the hero displays a neutral placeholder without layout collapse.
- Only optimized or AI-returned photo available: use the existing state fallbacks and avoid requiring a new network/image dependency.
- Long patient name or stage copy on a narrow phone: keep text readable without overflow.
- AI pending or clinician review required: keep the existing status wording and actions intact.
- Screen reader and image loading/error behavior: preserve an accessible label and stable image dimensions.

---

### Task 1: Add the report hero and place it in the existing screen

**Files:**
- Create: `lib/features/hair_test/presentation/widgets/assessment_report_hero_card.dart`
- Modify: `lib/features/hair_test/presentation/views/assessment_report_view.dart`
- Reference: `lib/features/care/presentation/widgets/care_widgets.dart` (`buildCarePhotoWidget`)

**Interfaces:**
- Consumes: `HairTestState`, `AssessmentLanguage`, and `buildCarePhotoWidget(String, {double? height, BoxFit fit})`.
- Produces: `AssessmentReportHeroCard({required HairTestState state, required AssessmentLanguage language})`.

- [ ] Add a card with a warm yellow accent, rounded photo treatment, patient/assessment heading, and factual report status. For its photo source, prefer the first entry in `state.photos`, then `state.optimizedPhotos`, then the first available URL/path from `state.aiAssessment?.scalpPhotoVerification`; otherwise show a neutral placeholder. Give the image explicit dimensions and an accessibility label.
- [ ] Insert `AssessmentReportHeroCard` above `ExpertReviewNoticeCard` in `AssessmentReportView`; retain all existing sections and actions in their current order after the hero.
- [ ] Format changed Dart files and run `flutter analyze`; report the result and any verification not performed.
