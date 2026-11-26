/// Display-only translations. Stored answer values stay in their API format.
class AssessmentFormStrings {
  static String text(String value, String language) =>
      language == 'hi' ? (_hindi[value] ?? value) : value;

  static const _hindi = <String, String>{
    'This assessment could not be loaded.': 'यह जाँच लोड नहीं हो सकी।',
    'Try again': 'फिर से कोशिश करें',
    'An earlier assessment was sent. Your edited answers and photos were not sent. Open the report to keep them as a new draft.': 'पहली जाँच भेजी जा चुकी है। बदले हुए जवाब और फ़ोटो नहीं भेजे गए। रिपोर्ट खोलने पर वे नई जाँच के ड्राफ़्ट में सुरक्षित रहेंगे।',
    'View sent assessment': 'भेजी गई जाँच देखें',
    'View': 'देखें',
    'Could not load the sent assessment. Your edited draft is still saved.':
        'भेजी गई जाँच लोड नहीं हो सकी। आपके बदले हुए जवाब सुरक्षित हैं।',
    'Could not save your edited draft safely. Please try again.':
        'बदला हुआ ड्राफ़्ट सुरक्षित नहीं हो सका। कृपया फिर कोशिश करें।',
    'Assessment Result': 'जाँच का परिणाम',
    'No Assessment Result Yet': 'अभी कोई जाँच परिणाम नहीं है',
    'Complete your hair assessment to review your answers and explore care options.': 'अपने जवाब देखने और देखभाल के विकल्प जानने के लिए बालों की जाँच पूरी करें।',
    'Take Hair Assessment': 'बालों की जाँच शुरू करें',
    'Upload Photo': 'फ़ोटो जोड़ें',
    'Take Photo': 'फ़ोटो लें',
    'Choose from Gallery': 'गैलरी से चुनें',
    'Remove Photo': 'फ़ोटो हटाएँ',
    'Open camera to capture your scalp':
        'स्कैल्प की फ़ोटो लेने के लिए कैमरा खोलें',
    'Select an existing photo from library': 'गैलरी से फ़ोटो चुनें',
    'This clears the photo from your saved assessment draft. You can choose another photo before submitting.': 'यह फ़ोटो आपके जाँच ड्राफ़्ट से हट जाएगी। जमा करने से पहले दूसरी फ़ोटो चुन सकते हैं।',
    'Keep photo': 'फ़ोटो रखें',
    'Remove photo': 'फ़ोटो हटाएँ',
    'Hair & Scalp Assessment': 'बाल और स्कैल्प की जाँच',
    'Hair concern': 'बालों की समस्या',
    'Health questions': 'स्वास्थ्य के सवाल',
    'Safety': 'सुरक्षा',
    'Photos': 'फ़ोटो',
    'Save & exit': 'सहेजें और बाहर जाएँ',
    'Back': 'पीछे',
    'Continue': 'आगे बढ़ें',
    'Review assessment': 'जाँच देखें',
    'Submitting…': 'भेजा जा रहा है…',
    'Not sure': 'पता नहीं',
    'Yes': 'हाँ',
    'No': 'नहीं',
    'Sometimes': 'कभी-कभी',
    'Often': 'अक्सर',
    'How long have you noticed hair loss or thinning?':
        'बाल झड़ना या पतले होना कब से दिख रहा है?',
    'Choose the closest timeframe.': 'सबसे नज़दीकी समय चुनें।',
    'Less than 6 months': '6 महीने से कम',
    '6 - 12 months': '6 से 12 महीने',
    '1 - 3 years': '1 से 3 साल',
    'More than 3 years': '3 साल से अधिक',
    'How is your scalp feeling lately?':
        'हाल में आपके स्कैल्प की स्थिति कैसी है?',
    'Choose the closest description. You can discuss symptoms with a clinician.':
        'सबसे नज़दीकी विकल्प चुनें। लक्षणों पर डॉक्टर से बात कर सकते हैं।',
    'No noticeable flakes or itching': 'डैंड्रफ या खुजली नहीं',
    'Occasional flakes or itching': 'कभी-कभी डैंड्रफ या खुजली',
    'Frequent flakes or itching': 'अक्सर डैंड्रफ या खुजली',
    'Oily scalp': 'तैलीय स्कैल्प',
    'Dry scalp': 'सूखा स्कैल्प',
    'How would you describe your recent stress level?':
        'हाल में आपका तनाव कितना रहा है?',
    'There are no right or wrong answers.': 'इसका कोई सही या गलत जवाब नहीं है।',
    'Moderate': 'मध्यम',
    'Low / Manageable': 'कम / संभालने योग्य',
    'High Stress': 'अधिक तनाव',
    'Extreme': 'बहुत अधिक',
    'Any digestion or gut-health concerns?':
        'क्या पाचन या पेट से जुड़ी कोई समस्या है?',
    'Choose the option that best reflects your experience.':
        'अपनी स्थिति के अनुसार विकल्प चुनें।',
    'Is hair thinning common in your family?':
        'क्या आपके परिवार में बाल पतले होने की समस्या है?',
    'This is optional context for a future conversation with a clinician.':
        'यह जानकारी देना ज़रूरी नहीं है; डॉक्टर से बातचीत में मदद मिल सकती है।',
    'Has your hair loss changed quickly recently?':
        'क्या हाल में बाल झड़ना तेज़ी से बढ़ा है?',
    'This helps the clinician understand the timing and urgency.':
        'इससे डॉक्टर को समय और ज़रूरत समझने में मदद मिलेगी।',
    'No, it has been gradual or stable': 'नहीं, धीरे-धीरे हुआ है या स्थिर है',
    'Yes, it has increased quickly': 'हाँ, तेज़ी से बढ़ा है',
    'Do you have scalp pain, burning, sores, or bleeding?':
        'क्या स्कैल्प में दर्द, जलन, घाव या खून आना है?',
    'Choose the closest answer; a clinician can review any symptoms.':
        'सबसे नज़दीकी जवाब चुनें; डॉक्टर लक्षणों की समीक्षा कर सकते हैं।',
    'Scalp pain or burning': 'स्कैल्प में दर्द या जलन',
    'Sores or bleeding': 'घाव या खून आना',
    'Medication & allergy safety': 'दवा और एलर्जी की जानकारी',
    'This helps the clinic review future care suggestions. You can choose “Not sure” if you do not know.': 'इससे क्लिनिक को आपकी देखभाल के सुझावों की समीक्षा में मदद मिलेगी। जानकारी न हो तो “पता नहीं” चुनें।',
    'Do you have any known allergies?': 'क्या आपको किसी चीज़ से एलर्जी है?',
    'Include medicine, food, or product allergies if known.':
        'दवा, भोजन या उत्पाद की ज्ञात एलर्जी शामिल करें।',
    'No known allergies': 'कोई ज्ञात एलर्जी नहीं',
    'Yes, I have allergies': 'हाँ, मुझे एलर्जी है',
    'Are you taking any medicines or supplements?':
        'क्या आप कोई दवा या सप्लीमेंट ले रहे हैं?',
    'Include prescriptions and non-prescription products.':
        'डॉक्टर की लिखी और बिना पर्चे वाली दवाएँ शामिल करें।',
    'List known allergies': 'ज्ञात एलर्जी लिखें',
    'Name the medicine, ingredient, or product if known':
        'दवा, सामग्री या उत्पाद का नाम लिखें',
    'Current medicines and supplements': 'वर्तमान दवाएँ और सप्लीमेंट',
    'Add names and doses if you know them': 'पता हो तो नाम और मात्रा लिखें',
    'Known medical conditions (optional)':
        'ज्ञात स्वास्थ्य समस्याएँ (वैकल्पिक)',
    'For example, thyroid condition, PCOS, anemia, or diabetes':
        'जैसे थायरॉइड, PCOS, एनीमिया या मधुमेह',
    'Your answers are shared with the clinic team for care review.':
        'आपके जवाब देखभाल की समीक्षा के लिए क्लिनिक टीम से साझा किए जाते हैं।',
    'Which image looks closest to what you have noticed?':
        'आपको दिख रही समस्या इनमें से किस तस्वीर से सबसे ज़्यादा मिलती है?',
    'Choose the closest example. These illustrations are for guidance only and do not determine a diagnosis.': 'सबसे नज़दीकी उदाहरण चुनें। ये तस्वीरें केवल मार्गदर्शन के लिए हैं, निदान नहीं।',
    'Other concerns': 'अन्य समस्याएँ',
    'Patchy hair loss': 'जगह-जगह बाल झड़ना',
    'Hair shedding': 'बाल झड़ना',
    'Stage 1': 'स्टेज 1',
    'Stage 2': 'स्टेज 2',
    'Stage 3': 'स्टेज 3',
    'Stage 4': 'स्टेज 4',
    'Stage 5': 'स्टेज 5',
    'Scalp photos': 'स्कैल्प की फ़ोटो',
    'Front Hairline': 'सामने की हेयरलाइन',
    'Back Scalp': 'सिर का पिछला हिस्सा',
    'Left Side / Temple': 'बाईं कनपटी',
    'Right Side / Temple': 'दाईं कनपटी',
    'Crown / Top': 'सिर का ऊपरी हिस्सा',
    'Add five clear scalp views. AI checks each photo as you add it and reviews your assessment after submission; it does not diagnose.': 'स्कैल्प की पाँच साफ़ फ़ोटो जोड़ें। AI हर फ़ोटो जाँचता है और जमा करने के बाद जवाबों की समीक्षा करता है; यह निदान नहीं करता।',
    'Use good lighting and hold the camera close to your scalp. For the crown and back, ask someone to help or use a mirror.': 'अच्छी रोशनी में कैमरा स्कैल्प के पास रखें। ऊपर और पीछे की फ़ोटो के लिए किसी से मदद लें या आईना इस्तेमाल करें।',
    'Please check these photos and replace any incorrect or unclear view.':
        'फ़ोटो जाँचें और गलत या धुंधली फ़ोटो बदलें।',
    'One or more photos do not clearly show the scalp. Retake them for a better assessment.': 'एक या अधिक फ़ोटो में स्कैल्प साफ़ नहीं दिख रहा। बेहतर जाँच के लिए दोबारा फ़ोटो लें।',
    'All 5 photos added. AI checks continue in the background.':
        'पाँचों फ़ोटो जुड़ गई हैं। AI जाँच जारी है।',
    'Add all 5 scalp views. You can add the next photo while AI checks the others.':
        'पाँचों फ़ोटो जोड़ें। AI जाँच के दौरान अगली फ़ोटो जोड़ सकते हैं।',
    'Tap to add photo': 'फ़ोटो जोड़ने के लिए टैप करें',
    'Change': 'बदलें',
    'Checking': 'जाँच जारी है',
    'AI review on submit': 'जमा होने पर AI जाँच',
    'Scalp confirmed': 'स्कैल्प दिख रहा है',
    'Review photo': 'फ़ोटो जाँचें',
    'Try another photo': 'दूसरी फ़ोटो चुनें',
    'Retry AI check': 'AI जाँच दोबारा करें',
    'Retake: clearer photo': 'साफ़ फ़ोटो दोबारा लें',
    'Review your assessment': 'अपनी जाँच देखें',
    'Check your answers and photos before submitting.':
        'जमा करने से पहले जवाब और फ़ोटो जाँच लें।',
    'Duration': 'अवधि',
    'Scalp': 'स्कैल्प',
    'Stress': 'तनाव',
    'Digestion': 'पाचन',
    'Family history': 'परिवार का इतिहास',
    'Change in hair loss': 'बाल झड़ने में बदलाव',
    'Scalp symptoms': 'स्कैल्प के लक्षण',
    'Allergies': 'एलर्जी',
    'Medicines and supplements': 'दवाएँ और सप्लीमेंट',
    'Allergy details': 'एलर्जी की जानकारी',
    'Medicine details': 'दवा की जानकारी',
    'Medical conditions': 'स्वास्थ्य समस्याएँ',
    'Not provided': 'नहीं बताया',
    'Edit': 'बदलें',
    'Submit assessment': 'जाँच जमा करें',
    'Checked': 'जाँच हो गई',
    'Please review': 'कृपया जाँचें',
    'Check unavailable': 'जाँच उपलब्ध नहीं',
    'Choose an illustration, or select “Not sure.”':
        'कोई तस्वीर चुनें या “पता नहीं” चुनें।',
    'Choose how long you have noticed hair loss to continue.':
        'आगे बढ़ने के लिए समय चुनें।',
    'Choose a scalp condition to continue.':
        'आगे बढ़ने के लिए स्कैल्प की स्थिति चुनें।',
    'Choose a stress level to continue.':
        'आगे बढ़ने के लिए तनाव का स्तर चुनें।',
    'Choose a digestion and gut-health option to continue.':
        'आगे बढ़ने के लिए पाचन का विकल्प चुनें।',
    'Choose whether the hair loss is changing quickly to continue.':
        'बताएँ कि बाल झड़ना तेज़ी से बढ़ रहा है या नहीं।',
    'Choose whether scalp symptoms are present to continue.':
        'स्कैल्प के लक्षणों का विकल्प चुनें।',
    'Choose an allergy option to continue.': 'एलर्जी का विकल्प चुनें।',
    'List the known allergies, or choose “Not sure.”':
        'ज्ञात एलर्जी लिखें या “पता नहीं” चुनें।',
    'Choose a medicines and supplements option to continue.':
        'दवा और सप्लीमेंट का विकल्प चुनें।',
    'List current medicines or supplements, or choose “Not sure.”':
        'दवा या सप्लीमेंट लिखें या “पता नहीं” चुनें।',
    'Please add all 5 scalp views to submit.':
        'जमा करने के लिए पाँचों फ़ोटो जोड़ें।',
    'Please sign in to submit your assessment. Your answers are saved on this device.': 'जाँच जमा करने के लिए साइन इन करें। आपके जवाब इस डिवाइस पर सुरक्षित हैं।',
    'Your session has expired. Your answers and photos are saved on this device.': 'आपका सत्र समाप्त हो गया है। आपके जवाब और तस्वीरें इस डिवाइस पर सुरक्षित हैं।',
  };
}
