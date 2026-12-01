import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_card.dart';

class AboutView extends StatelessWidget {
  const AboutView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('About Dr.Hair'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Brand Card
            AppCard(
              color: AppColors.primary,
              borderColor: AppColors.primary,
              padding: const EdgeInsets.all(24),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hair and scalp care with medical guidance',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Dr. Hair connects patients with dermatology consultations, hair and scalp assessments, personalized care plans, and follow-up support.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Our Medical Philosophy',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 12),
            _buildPhilosophyCard(
              title: 'Diagnosis Before Prescription',
              desc: 'A scalp and follicle evaluation helps guide your care plan and next steps.',
              icon: LucideIcons.microscope,
            ),
            _buildPhilosophyCard(
              title: 'Personalized Formulations',
              desc: 'Your plan is tailored to your assessment and clinician guidance.',
              icon: LucideIcons.flaskConical,
            ),
            _buildPhilosophyCard(
              title: 'Continuous Doctor Monitoring',
              desc: 'Follow-up appointments and progress photos help your care team review changes over time.',
              icon: LucideIcons.shieldPlus,
            ),

            const SizedBox(height: 28),

            // Lead Dermatologist Card
            AppCard(
              color: AppColors.primary5,
              borderColor: AppColors.primary100,
              padding: const EdgeInsets.all(20),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primary,
                    child: Icon(
                      LucideIcons.userRound,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dr. Jai Bansal',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          'Chief Dermatologist & Trichologist\nMBBS, MD Dermatology (30+ Years Exp)',
                          style: TextStyle(
                            fontSize: 12,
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
          ],
        ),
      ),
    );
  }

  Widget _buildPhilosophyCard({
    required String title,
    required String desc,
    required IconData icon,
  }) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary5,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryDark,
                    height: 1.4,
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
