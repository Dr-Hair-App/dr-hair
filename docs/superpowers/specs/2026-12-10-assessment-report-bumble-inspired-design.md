# Assessment Report Screen: Bumble-Inspired Refresh

## Intent
Make the Dr. Hair assessment report feel warmer, more visual, and easier to scan, using Bumble's bright yellow and friendly, rounded presentation as inspiration. Keep the screen clearly clinical and specific to Dr. Hair.

## Goals
- Add a photo-led opening section using the patient's uploaded assessment photos when available.
- Improve the visual hierarchy for report status, diagnosis, and next steps.
- Retain current assessment content, loading/error states, photo zoom, PDF/share, doctor contact, and care actions.
- Keep the layout responsive and accessible.

## Non-goals
- No Bumble branding, dating concepts, or unrelated profile content.
- No fabricated patient photos, findings, medical notes, or recommendations.
- No API, model, or navigation changes.

## Approaches
1. **Restyle the existing report view (recommended).** Add the photo-led header and adjust spacing/surface hierarchy in the existing flow. This preserves the established report behavior with a small change.
2. **Replace the report with a new page structure.** This could change the flow more deeply, but risks hiding existing actions and needs broader state-by-state review.

## Proposed design
Use the existing uploaded scalp-photo gallery as the source of imagery. Add a warm yellow visual accent and a rounded, friendly opening area that identifies the assessment and surfaces its current status. Follow it with the existing diagnosis, AI analysis, doctor review, uploaded images, care plan, and next steps. Retain factual status wording and the current clinical safeguards. If the patient has not uploaded a photo, show a designed neutral placeholder rather than inventing a photo.

## Constraints and builder choices
Build in the existing Flutter `AssessmentReportView`, use current app colors/components and photo helpers, and preserve current state-dependent behavior. The exact decorative treatment, spacing, and typography remain implementation choices within the existing Dr. Hair design system.
