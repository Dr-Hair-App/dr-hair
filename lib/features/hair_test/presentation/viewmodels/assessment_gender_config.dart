/// Shared assessment choices aligned with the patient web assessment.
String? assessmentGender(String? value) {
  switch (value?.trim().toLowerCase()) {
    case 'male':
      return 'Male';
    case 'female':
      return 'Female';
    case 'other':
    case 'non-binary':
    case 'nonbinary':
      return 'Other';
    default:
      return null;
  }
}

List<(String, String)> assessmentPatterns(String? gender) {
  const base = 'assets/images/hair_assessment';
  if (gender == 'Male' || gender == 'Female') {
    final female = gender == 'Female';
    return [
      for (var i = 1; i <= 7; i++)
        (
          'Stage $i',
          female ? '$base/female_stage_$i.webp' : '$base/stage_$i.png',
        ),
      (
        'Patchy hair loss',
        female ? '$base/female_patchy_loss.webp' : '$base/patchy_loss.png',
      ),
      (
        'Hair shedding',
        female ? '$base/female_hair_fall.webp' : '$base/hair_fall.png',
      ),
    ];
  }
  return [
    for (final label in const [
      'Receding hairline',
      'Widening center part',
      'Crown thinning',
      'Diffuse thinning',
      'Patchy hair loss',
      'Hair shedding',
    ])
      (label, ''),
  ];
}

List<String> assessmentAreas(String? gender) => switch (gender) {
  'Female' => const [
    'Widening center part',
    'Crown thinning',
    'Hairline or temples',
    'Thinning all over',
    'Patchy areas',
    'Not sure',
  ],
  'Male' => const [
    'Receding hairline or temples',
    'Crown thinning',
    'Hairline and crown',
    'Thinning all over',
    'Patchy areas',
    'Not sure',
  ],
  _ => const [
    'Hairline or temples',
    'Center part',
    'Crown',
    'Thinning all over',
    'Patchy areas',
    'Not sure',
  ],
};

List<String> assessmentEvents(String? gender) => [
  'Illness or surgery',
  'Significant weight change',
  'Medication change',
  'Major stress',
  if (gender == 'Female') ...[
    'Pregnancy or childbirth',
    'Menstrual or menopause changes',
    'Hormonal contraception change',
  ],
  'Other change',
  'None',
  'Not sure',
  'Prefer not to say',
];
