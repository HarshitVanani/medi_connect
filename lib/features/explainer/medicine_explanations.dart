import '../../core/data/medicine_catalog.dart';
import 'explain_lang.dart';

/// Offline, plain-language explanations of what common medicines are for.
///
/// Written for patients: what the medicine does and one or two safety tips.
/// It never changes the dose or timing — those always come from the doctor's
/// prescription. Covers every medicine in kMedicineCatalog; anything else
/// shows "Ask your doctor or pharmacist".

class MedicineExplanation {
  final Tr use;
  final List<Tr> tips;

  const MedicineExplanation(this.use, [this.tips = const <Tr>[]]);
}

// ── What it is for ───────────────────────────────────────────────────────────
class _U {
  static const Tr painFever = Tr(
      'Relieves pain and brings down fever.',
      'दर्द कम करती है और बुखार उतारती है।',
      'દુખાવો ઓછો કરે છે અને તાવ ઉતારે છે.');
  static const Tr painInflammation = Tr(
      'Reduces pain, swelling and inflammation (for example in joints, muscles or teeth).',
      'दर्द और सूजन कम करती है (जैसे जोड़ों, मांसपेशियों या दांत में)।',
      'દુખાવો અને સોજો ઓછો કરે છે (જેમ કે સાંધા, સ્નાયુ કે દાંતમાં).');
  static const Tr muscleRelaxant = Tr(
      'Relaxes tight or cramped muscles and eases muscle pain.',
      'जकड़ी हुई मांसपेशियों को ढीला करती है और मांसपेशियों का दर्द कम करती है।',
      'જકડાયેલા સ્નાયુઓને ઢીલા કરે છે અને સ્નાયુનો દુખાવો ઓછો કરે છે.');
  static const Tr antibiotic = Tr(
      'An antibiotic: kills the bacteria causing your infection.',
      'एंटीबायोटिक: आपके संक्रमण (इन्फेक्शन) के बैक्टीरिया को खत्म करती है।',
      'એન્ટિબાયોટિક: તમારા ચેપ (ઇન્ફેક્શન) ના બેક્ટેરિયાને નષ્ટ કરે છે.');
  static const Tr antifungal = Tr(
      'Treats fungal infections of the skin, nails or body.',
      'त्वचा, नाखून या शरीर के फंगल संक्रमण का इलाज करती है।',
      'ચામડી, નખ કે શરીરના ફૂગના ચેપની સારવાર કરે છે.');
  static const Tr deworming = Tr(
      'Removes worms and parasites from the body.',
      'शरीर से कीड़े (कृमि) और परजीवी निकालती है।',
      'શરીરમાંથી કૃમિ અને પરોપજીવી દૂર કરે છે.');
  static const Tr acidity = Tr(
      'Reduces stomach acid: helps acidity, heartburn and gastric pain.',
      'पेट का एसिड कम करती है: एसिडिटी, सीने में जलन और गैस के दर्द में मदद करती है।',
      'પેટનો એસિડ ઓછો કરે છે: એસિડિટી, છાતીમાં બળતરા અને ગેસના દુખાવામાં રાહત આપે છે.');
  static const Tr acidityNausea = Tr(
      'Reduces stomach acid and stops nausea, bloating and vomiting.',
      'पेट का एसिड कम करती है और जी मिचलाना, पेट फूलना व उल्टी रोकती है।',
      'પેટનો એસિડ ઓછો કરે છે અને ઉબકા, પેટ ફૂલવું અને ઉલટી અટકાવે છે.');
  static const Tr nausea = Tr(
      'Stops nausea and vomiting.',
      'जी मिचलाना और उल्टी रोकती है।',
      'ઉબકા અને ઉલટી બંધ કરે છે.');
  static const Tr ulcerCoat = Tr(
      'Coats and protects the stomach lining so ulcers can heal.',
      'पेट की अंदरूनी परत पर सुरक्षा परत बनाती है ताकि छाले (अल्सर) ठीक हो सकें।',
      'પેટની અંદરની દીવાલ પર રક્ષણાત્મક પડ બનાવે છે જેથી ચાંદા (અલ્સર) રૂઝાઈ શકે.');
  static const Tr antacid = Tr(
      'Neutralises stomach acid for quick relief from acidity.',
      'पेट के एसिड को बेअसर करके एसिडिटी में जल्दी आराम देती है।',
      'પેટના એસિડને નિષ્ક્રિય કરીને એસિડિટીમાં ઝડપી રાહત આપે છે.');
  static const Tr diarrhoea = Tr(
      'Controls loose motions (diarrhoea).',
      'दस्त (लूज़ मोशन) को रोकती है।',
      'ઝાડા (લૂઝ મોશન) ને નિયંત્રિત કરે છે.');
  static const Tr ors = Tr(
      'Replaces water and salts lost in diarrhoea or vomiting; prevents dehydration.',
      'दस्त या उल्टी में शरीर से निकला पानी और नमक वापस देती है; पानी की कमी से बचाती है।',
      'ઝાડા કે ઉલટીમાં ગુમાવેલું પાણી અને ક્ષાર પાછા આપે છે; શરીરમાં પાણીની ઉણપ અટકાવે છે.');
  static const Tr constipation = Tr(
      'Softens stool and relieves constipation.',
      'मल को नरम करती है और कब्ज़ से राहत देती है।',
      'મળને નરમ કરે છે અને કબજિયાતમાં રાહત આપે છે.');
  static const Tr cramps = Tr(
      'Relieves stomach cramps and colicky abdominal pain.',
      'पेट की ऐंठन और मरोड़ वाले दर्द से राहत देती है।',
      'પેટમાં ચૂંક અને આંકડીના દુખાવામાં રાહત આપે છે.');
  static const Tr probiotic = Tr(
      'Good bacteria that restore healthy digestion; often given with antibiotics or for loose motions.',
      'अच्छे बैक्टीरिया जो पाचन को ठीक करते हैं; अक्सर एंटीबायोटिक के साथ या दस्त में दिए जाते हैं।',
      'સારા બેક્ટેરિયા જે પાચનને સ્વસ્થ બનાવે છે; ઘણી વાર એન્ટિબાયોટિક સાથે કે ઝાડામાં અપાય છે.');
  static const Tr allergy = Tr(
      'Anti-allergy: relieves sneezing, runny nose, itching and rashes.',
      'एलर्जी की दवा: छींक, नाक बहना, खुजली और चकत्तों से राहत देती है।',
      'એલર્જીની દવા: છીંક, વહેતું નાક, ખંજવાળ અને ચાંઠામાં રાહત આપે છે.');
  static const Tr asthmaAllergy = Tr(
      'Keeps the airways calm to prevent asthma attacks and allergy symptoms.',
      'सांस की नलियों को शांत रखकर अस्थमा के दौरे और एलर्जी के लक्षणों को रोकती है।',
      'શ્વાસનળીઓને શાંત રાખીને અસ્થમાના હુમલા અને એલર્જીના લક્ષણો અટકાવે છે.');
  static const Tr bronchodilator = Tr(
      'Opens up the airways to ease breathlessness and wheezing.',
      'सांस की नलियों को खोलती है जिससे सांस फूलना और घरघराहट कम होती है।',
      'શ્વાસનળીઓ ખોલે છે જેથી હાંફ અને સીસોટી જેવો અવાજ ઓછો થાય.');
  static const Tr inhaledSteroid = Tr(
      'Reduces swelling inside the airways to control asthma or breathing problems.',
      'सांस की नलियों के अंदर की सूजन कम करके अस्थमा या सांस की तकलीफ को नियंत्रित करती है।',
      'શ્વાસનળીની અંદરનો સોજો ઘટાડીને અસ્થમા કે શ્વાસની તકલીફને નિયંત્રિત કરે છે.');
  static const Tr mucus = Tr(
      'Loosens thick mucus (phlegm) so it is easier to cough out.',
      'गाढ़े बलगम को पतला करती है ताकि वह आसानी से बाहर निकले।',
      'જાડા કફને પાતળો કરે છે જેથી તે સરળતાથી બહાર નીકળે.');
  static const Tr dryCough = Tr(
      'Calms a dry, irritating cough.',
      'सूखी, परेशान करने वाली खांसी को शांत करती है।',
      'સૂકી, હેરાન કરતી ઉધરસને શાંત કરે છે.');
  static const Tr coughCombo = Tr(
      'Loosens phlegm and opens the airways to relieve cough and chest congestion.',
      'बलगम को ढीला करती है और सांस की नलियां खोलकर खांसी व छाती की जकड़न में राहत देती है।',
      'કફ ઢીલો કરે છે અને શ્વાસનળીઓ ખોલીને ઉધરસ અને છાતીની જકડનમાં રાહત આપે છે.');
  static const Tr steroid = Tr(
      'A steroid: strongly reduces inflammation, swelling and severe allergy.',
      'स्टेरॉयड: सूजन और गंभीर एलर्जी को तेज़ी से कम करती है।',
      'સ્ટીરોઇડ: સોજો અને ગંભીર એલર્જીને ઝડપથી ઘટાડે છે.');
  static const Tr blockedNose = Tr(
      'Opens a blocked nose.',
      'बंद नाक खोलती है।',
      'બંધ નાક ખોલે છે.');
  static const Tr salineNose = Tr(
      'Salt-water drops or spray that clean and moisten the nose.',
      'नमक-पानी की बूंदें या स्प्रे जो नाक को साफ और नम रखती हैं।',
      'મીઠાના પાણીના ટીપાં કે સ્પ્રે જે નાકને સાફ અને ભીનું રાખે છે.');
  static const Tr vitD = Tr(
      'Vitamin D: keeps bones and muscles strong.',
      'विटामिन D: हड्डियों और मांसपेशियों को मज़बूत रखता है।',
      'વિટામિન D: હાડકાં અને સ્નાયુઓને મજબૂત રાખે છે.');
  static const Tr vitB12 = Tr(
      'Vitamin B12: supports nerves and blood; helps with tingling, numbness and weakness.',
      'विटामिन B12: नसों और खून के लिए ज़रूरी; झुनझुनी, सुन्नपन और कमज़ोरी में मदद करता है।',
      'વિટામિન B12: નસો અને લોહી માટે જરૂરી; ઝણઝણાટી, ખાલી ચડવી અને નબળાઈમાં મદદ કરે છે.');
  static const Tr multivitamin = Tr(
      'Supplies vitamins and minerals to support general health and recovery.',
      'सेहत और जल्दी ठीक होने के लिए विटामिन और खनिज देती है।',
      'સારા સ્વાસ્થ્ય અને ઝડપી સુધારા માટે વિટામિન અને ખનીજ આપે છે.');
  static const Tr calcium = Tr(
      'Calcium with vitamin D for strong bones.',
      'मज़बूत हड्डियों के लिए कैल्शियम और विटामिन D।',
      'મજબૂત હાડકાં માટે કેલ્શિયમ અને વિટામિન D.');
  static const Tr iron = Tr(
      'Iron and folic acid: builds blood and treats anaemia (low haemoglobin).',
      'आयरन और फोलिक एसिड: खून बढ़ाता है और खून की कमी (एनीमिया) का इलाज करता है।',
      'આયર્ન અને ફોલિક એસિડ: લોહી વધારે છે અને લોહીની ઉણપ (એનિમિયા) ની સારવાર કરે છે.');
  static const Tr folic = Tr(
      'Folic acid: helps the body make healthy blood cells; important in pregnancy.',
      'फोलिक एसिड: स्वस्थ खून की कोशिकाएं बनाने में मदद करता है; गर्भावस्था में ज़रूरी।',
      'ફોલિક એસિડ: તંદુરસ્ત લોહીના કોષો બનાવવામાં મદદ કરે છે; ગર્ભાવસ્થામાં જરૂરી.');
  static const Tr vitC = Tr(
      'Vitamin C: supports immunity and healing.',
      'विटामिन C: रोग-प्रतिरोधक क्षमता और घाव भरने में मदद करता है।',
      'વિટામિન C: રોગપ્રતિકારક શક્તિ અને ઘા રૂઝાવામાં મદદ કરે છે.');
  static const Tr zinc = Tr(
      'Zinc: supports immunity and recovery; often given in diarrhoea.',
      'ज़िंक: रोग-प्रतिरोधक क्षमता और रिकवरी में मदद करता है; अक्सर दस्त में दिया जाता है।',
      'ઝિંક: રોગપ્રતિકારક શક્તિ અને સુધારામાં મદદ કરે છે; ઘણી વાર ઝાડામાં અપાય છે.');
  static const Tr omega3 = Tr(
      'Omega-3 fats: support heart health and lower triglycerides (blood fats).',
      'ओमेगा-3: दिल की सेहत में मदद करता है और ट्राइग्लिसराइड (खून की चर्बी) कम करता है।',
      'ઓમેગા-3: હૃદયના સ્વાસ્થ્યમાં મદદ કરે છે અને ટ્રાઇગ્લિસરાઇડ (લોહીની ચરબી) ઘટાડે છે.');
  static const Tr diabetes = Tr(
      'Controls blood sugar in diabetes.',
      'डायबिटीज़ (शुगर) में खून की शुगर को नियंत्रित करती है।',
      'ડાયાબિટીસ (સુગર) માં લોહીની સુગરને નિયંત્રિત કરે છે.');
  static const Tr bp = Tr(
      'Lowers high blood pressure and protects the heart and kidneys.',
      'हाई ब्लड प्रेशर कम करती है और दिल व किडनी की रक्षा करती है।',
      'હાઈ બ્લડ પ્રેશર ઘટાડે છે અને હૃદય તથા કિડનીનું રક્ષણ કરે છે.');
  static const Tr betaBlocker = Tr(
      'Slows the heart rate and lowers blood pressure.',
      'दिल की धड़कन को धीमा करती है और ब्लड प्रेशर कम करती है।',
      'હૃદયના ધબકારા ધીમા કરે છે અને બ્લડ પ્રેશર ઘટાડે છે.');
  static const Tr diuretic = Tr(
      'A water pill: removes extra water and salt through urine; lowers blood pressure and swelling.',
      'पेशाब की दवा: पेशाब के ज़रिए अतिरिक्त पानी और नमक निकालती है; ब्लड प्रेशर और सूजन कम करती है।',
      'પેશાબની દવા: પેશાબ દ્વારા વધારાનું પાણી અને મીઠું કાઢે છે; બ્લડ પ્રેશર અને સોજો ઘટાડે છે.');
  static const Tr cholesterol = Tr(
      'Lowers cholesterol to protect against heart attack and stroke.',
      'कोलेस्ट्रॉल कम करती है ताकि हार्ट अटैक और लकवे से बचाव हो।',
      'કોલેસ્ટ્રોલ ઘટાડે છે જેથી હાર્ટ એટેક અને લકવાથી બચાવ થાય.');
  static const Tr bloodThinner = Tr(
      'Thins the blood to prevent clots, heart attack and stroke.',
      'खून को पतला करती है ताकि थक्के, हार्ट अटैक और लकवे से बचाव हो।',
      'લોહીને પાતળું કરે છે જેથી ગાંઠ, હાર્ટ એટેક અને લકવાથી બચાવ થાય.');
  static const Tr thyroid = Tr(
      "Thyroid hormone: replaces what an underactive thyroid can't make.",
      'थायरॉइड हार्मोन: कम काम करने वाली थायरॉइड ग्रंथि की कमी पूरी करता है।',
      'થાઇરોઇડ હોર્મોન: ઓછું કામ કરતી થાઇરોઇડ ગ્રંથિની ઉણપ પૂરી કરે છે.');
  static const Tr nervePain = Tr(
      'Calms nerve pain such as burning, tingling or shooting pain.',
      'नसों के दर्द जैसे जलन, झुनझुनी या चुभने वाले दर्द को शांत करती है।',
      'નસોના દુખાવા જેમ કે બળતરા, ઝણઝણાટી કે સણકા મારતા દુખાવાને શાંત કરે છે.');
  static const Tr amitriptyline = Tr(
      'Helps with long-term nerve pain, headache prevention, sleep or low mood; your doctor will tell you which.',
      'लंबे समय के नसों के दर्द, सिरदर्द की रोकथाम, नींद या उदास मन में मदद करती है; आपके लिए किस वजह से है, डॉक्टर बताएंगे।',
      'લાંબા ગાળાના નસોના દુખાવા, માથાના દુખાવાની રોકથામ, ઊંઘ કે ઉદાસ મનમાં મદદ કરે છે; તમારા માટે શા માટે છે તે ડૉક્ટર જણાવશે.');
  static const Tr mood = Tr(
      'Improves mood and reduces anxiety; the full effect takes 2–4 weeks.',
      'मूड को बेहतर करती है और घबराहट कम करती है; पूरा असर 2–4 हफ्तों में दिखता है।',
      'મૂડ સુધારે છે અને ગભરામણ ઘટાડે છે; પૂરી અસર 2–4 અઠવાડિયામાં દેખાય છે.');
  static const Tr migrainePrevent = Tr(
      'Prevents migraine headaches and dizziness (vertigo).',
      'माइग्रेन के सिरदर्द और चक्कर (वर्टिगो) को रोकती है।',
      'માઇગ્રેનના માથાના દુખાવા અને ચક્કર (વર્ટિગો) ને અટકાવે છે.');
  static const Tr migraineAttack = Tr(
      'Stops a migraine attack once it has started.',
      'शुरू हो चुके माइग्रेन के दौरे को रोकती है।',
      'શરૂ થઈ ગયેલા માઇગ્રેનના હુમલાને રોકે છે.');
  static const Tr vertigo = Tr(
      'Reduces dizziness (vertigo) and ringing in the ears.',
      'चक्कर (वर्टिगो) और कानों में बजने की आवाज़ कम करती है।',
      'ચક્કર (વર્ટિગો) અને કાનમાં અવાજ આવવાનું ઘટાડે છે.');
  static const Tr goutPrevent = Tr(
      'Lowers uric acid to prevent gout attacks.',
      'यूरिक एसिड कम करके गाउट (गठिया) के दौरों को रोकती है।',
      'યુરિક એસિડ ઘટાડીને ગાઉટ (સંધિવા) ના હુમલા અટકાવે છે.');
  static const Tr goutAttack = Tr(
      'Relieves a gout attack (a painful, swollen joint).',
      'गाउट के दौरे में जोड़ के दर्द और सूजन से राहत देती है।',
      'ગાઉટના હુમલામાં સાંધાના દુખાવા અને સોજામાં રાહત આપે છે.');
  static const Tr prostate = Tr(
      'Relaxes the prostate and bladder neck so passing urine is easier.',
      'प्रोस्टेट और मूत्राशय के मुंह को ढीला करती है ताकि पेशाब आसानी से हो।',
      'પ્રોસ્ટેટ અને મૂત્રાશયના મુખને ઢીલું કરે છે જેથી પેશાબ સરળતાથી થાય.');
  static const Tr skinFungal = Tr(
      'Antifungal cream or lotion for skin fungal infections such as ringworm or itching in skin folds.',
      'दाद (रिंगवर्म) या त्वचा की सिलवटों में खुजली जैसे फंगल संक्रमण के लिए क्रीम या लोशन।',
      'દાદર (રિંગવર્મ) કે ચામડીની ગડીઓમાં ખંજવાળ જેવા ફૂગના ચેપ માટે ક્રીમ કે લોશન.');
  static const Tr skinAntibiotic = Tr(
      'Antibiotic ointment for infected cuts, boils and skin infections.',
      'संक्रमित घाव, फोड़े और त्वचा के संक्रमण के लिए एंटीबायोटिक मलहम।',
      'ચેપવાળા ઘા, ગૂમડાં અને ચામડીના ચેપ માટે એન્ટિબાયોટિક મલમ.');
  static const Tr skinSteroid = Tr(
      'Steroid cream that calms itchy, red, inflamed skin (eczema, rashes).',
      'स्टेरॉयड क्रीम जो खुजली, लाली और सूजन वाली त्वचा (एक्ज़िमा, चकत्ते) को शांत करती है।',
      'સ્ટીરોઇડ ક્રીમ જે ખંજવાળ, લાલાશ અને સોજાવાળી ચામડી (ખરજવું, ચાંઠા) ને શાંત કરે છે.');
  static const Tr scabies = Tr(
      'Kills scabies mites and lice.',
      'खुजली (स्केबीज़) के कीड़े और जूँ को मारती है।',
      'ખસ (સ્કેબીઝ) ના જીવાત અને જૂ ને મારે છે.');
  static const Tr calamine = Tr(
      'Soothes itching, rashes and sunburn.',
      'खुजली, चकत्ते और धूप से जली त्वचा को आराम देती है।',
      'ખંજવાળ, ચાંઠા અને તડકાથી બળેલી ચામડીને ઠંડક આપે છે.');
  static const Tr antiseptic = Tr(
      'Antiseptic: cleans wounds or the mouth and prevents infection.',
      'एंटीसेप्टिक: घाव या मुंह को साफ करती है और संक्रमण से बचाती है।',
      'એન્ટિસેપ્ટિક: ઘા કે મોઢું સાફ કરે છે અને ચેપથી બચાવે છે.');
  static const Tr eyeAntibiotic = Tr(
      'Antibiotic eye drops for eye infections (red, sticky eyes).',
      'आंखों के संक्रमण (लाल, चिपचिपी आंखें) के लिए एंटीबायोटिक आई ड्रॉप।',
      'આંખના ચેપ (લાલ, ચીકણી આંખો) માટે એન્ટિબાયોટિક આંખના ટીપાં.');
  static const Tr eyeLubricant = Tr(
      'Lubricating eye drops for dry, tired or irritated eyes.',
      'सूखी, थकी या जलन वाली आंखों के लिए नमी देने वाली आई ड्रॉप।',
      'સૂકી, થાકેલી કે બળતી આંખો માટે ભેજ આપતા આંખના ટીપાં.');
}

// ── Safety tips (never about dose or timing) ────────────────────────────────
class _T {
  static const Tr fullCourse = Tr(
      'Finish the full course, even if you feel better early.',
      'पूरा कोर्स खत्म करें, भले ही आप जल्दी ठीक महसूस करें।',
      'પૂરો કોર્સ પૂરો કરો, ભલે તમને વહેલું સારું લાગે.');
  static const Tr drowsy = Tr(
      'May cause sleepiness; avoid driving if you feel drowsy.',
      'नींद आ सकती है; नींद महसूस हो तो गाड़ी न चलाएं।',
      'ઊંઘ આવી શકે; ઘેન લાગે તો વાહન ન ચલાવો.');
  static const Tr noAlcohol = Tr(
      'Do not drink alcohol during this course and for at least 2 days after it.',
      'इस कोर्स के दौरान और उसके बाद कम से कम 2 दिन तक शराब न पिएं।',
      'આ કોર્સ દરમિયાન અને પછી ઓછામાં ઓછા 2 દિવસ સુધી દારૂ ન પીવો.');
  static const Tr dontStop = Tr(
      "Don't stop this medicine on your own; talk to your doctor first.",
      'यह दवा अपने आप बंद न करें; पहले डॉक्टर से बात करें।',
      'આ દવા જાતે બંધ ન કરો; પહેલાં ડૉક્ટર સાથે વાત કરો.');
  static const Tr lowSugar = Tr(
      'Eat meals on time. If you feel shaky, sweaty or dizzy, take some sugar and tell your doctor.',
      'खाना समय पर खाएं। कांपना, पसीना या चक्कर आए तो थोड़ी चीनी लें और डॉक्टर को बताएं।',
      'સમયસર જમો. ધ્રુજારી, પરસેવો કે ચક્કર આવે તો થોડી ખાંડ લો અને ડૉક્ટરને જણાવો.');
  static const Tr externalOnly = Tr(
      'For external use only; do not swallow.',
      'केवल बाहरी उपयोग के लिए; निगलें नहीं।',
      'ફક્ત બહારના ઉપયોગ માટે; ગળશો નહીં.');
  static const Tr noExtraParacetamol = Tr(
      "Don't take any other medicine that also contains paracetamol at the same time.",
      'साथ में पैरासिटामॉल वाली कोई और दवा न लें।',
      'સાથે પેરાસિટામોલવાળી બીજી કોઈ દવા ન લો.');
  static const Tr darkStool = Tr(
      'Your stool may turn dark; this is normal.',
      'मल काला हो सकता है; यह सामान्य है।',
      'મળ કાળો થઈ શકે; આ સામાન્ય છે.');
  static const Tr moreUrine = Tr(
      'You may pass urine more often for a few hours after taking it.',
      'लेने के बाद कुछ घंटों तक बार-बार पेशाब आ सकता है।',
      'લીધા પછી થોડા કલાકો સુધી વારંવાર પેશાબ આવી શકે.');
  static const Tr tellDentist = Tr(
      'Tell any doctor or dentist that you take a blood thinner before any procedure.',
      'किसी भी इलाज या दांत के काम से पहले डॉक्टर को बताएं कि आप खून पतला करने की दवा लेते हैं।',
      'કોઈ પણ સારવાર કે દાંતના કામ પહેલાં ડૉક્ટરને જણાવો કે તમે લોહી પાતળું કરવાની દવા લો છો.');
  static const Tr drinkWater = Tr(
      'Drink plenty of water while taking it.',
      'इसे लेते समय खूब पानी पिएं।',
      'આ લેતી વખતે પુષ્કળ પાણી પીવો.');
  static const Tr dizzyStand = Tr(
      'Stand up slowly; it can make you feel dizzy at first.',
      'धीरे से खड़े हों; शुरुआत में चक्कर आ सकते हैं।',
      'ધીમેથી ઊભા થાઓ; શરૂઆતમાં ચક્કર આવી શકે.');
}

const List<Tr> _anti = <Tr>[_T.fullCourse];

/// Generic name (lower case) → explanation.
const Map<String, MedicineExplanation> _byName = <String, MedicineExplanation>{
  // Pain and fever
  'paracetamol': MedicineExplanation(_U.painFever, [_T.noExtraParacetamol]),
  'ibuprofen': MedicineExplanation(_U.painInflammation),
  'ibuprofen + paracetamol': MedicineExplanation(_U.painInflammation, [_T.noExtraParacetamol]),
  'diclofenac': MedicineExplanation(_U.painInflammation),
  'aceclofenac': MedicineExplanation(_U.painInflammation),
  'aceclofenac + paracetamol': MedicineExplanation(_U.painInflammation, [_T.noExtraParacetamol]),
  'nimesulide': MedicineExplanation(_U.painInflammation),
  'naproxen': MedicineExplanation(_U.painInflammation),
  'etoricoxib': MedicineExplanation(_U.painInflammation),
  'thiocolchicoside': MedicineExplanation(_U.muscleRelaxant),
  'tizanidine': MedicineExplanation(_U.muscleRelaxant, [_T.drowsy]),
  // Antibiotics, antifungals, antiparasitics
  'amoxicillin': MedicineExplanation(_U.antibiotic, _anti),
  'amoxicillin + clavulanic acid': MedicineExplanation(_U.antibiotic, _anti),
  'azithromycin': MedicineExplanation(_U.antibiotic, _anti),
  'cefixime': MedicineExplanation(_U.antibiotic, _anti),
  'cefpodoxime': MedicineExplanation(_U.antibiotic, _anti),
  'cefuroxime': MedicineExplanation(_U.antibiotic, _anti),
  'cephalexin': MedicineExplanation(_U.antibiotic, _anti),
  'ciprofloxacin': MedicineExplanation(_U.antibiotic, _anti),
  'levofloxacin': MedicineExplanation(_U.antibiotic, _anti),
  'ofloxacin': MedicineExplanation(_U.antibiotic, _anti),
  'doxycycline': MedicineExplanation(_U.antibiotic, [_T.fullCourse, _T.drinkWater]),
  'metronidazole': MedicineExplanation(_U.antibiotic, [_T.fullCourse, _T.noAlcohol]),
  'co-trimoxazole': MedicineExplanation(_U.antibiotic, [_T.fullCourse, _T.drinkWater]),
  'nitrofurantoin': MedicineExplanation(_U.antibiotic, _anti),
  'clarithromycin': MedicineExplanation(_U.antibiotic, _anti),
  'fluconazole': MedicineExplanation(_U.antifungal),
  'terbinafine': MedicineExplanation(_U.antifungal, _anti),
  'itraconazole': MedicineExplanation(_U.antifungal, _anti),
  'albendazole': MedicineExplanation(_U.deworming),
  'ivermectin': MedicineExplanation(_U.deworming),
  // Stomach and digestion
  'pantoprazole': MedicineExplanation(_U.acidity),
  'pantoprazole + domperidone': MedicineExplanation(_U.acidityNausea),
  'omeprazole': MedicineExplanation(_U.acidity),
  'rabeprazole': MedicineExplanation(_U.acidity),
  'esomeprazole': MedicineExplanation(_U.acidity),
  'famotidine': MedicineExplanation(_U.acidity),
  'domperidone': MedicineExplanation(_U.nausea),
  'ondansetron': MedicineExplanation(_U.nausea),
  'sucralfate': MedicineExplanation(_U.ulcerCoat),
  'antacid (aluminium + magnesium hydroxide)': MedicineExplanation(_U.antacid),
  'loperamide': MedicineExplanation(_U.diarrhoea, [_T.drinkWater]),
  'racecadotril': MedicineExplanation(_U.diarrhoea, [_T.drinkWater]),
  'oral rehydration salts (ors)': MedicineExplanation(_U.ors),
  'lactulose': MedicineExplanation(_U.constipation, [_T.drinkWater]),
  'bisacodyl': MedicineExplanation(_U.constipation),
  'dicyclomine': MedicineExplanation(_U.cramps),
  'drotaverine': MedicineExplanation(_U.cramps),
  'isabgol (psyllium husk)': MedicineExplanation(_U.constipation, [_T.drinkWater]),
  'probiotic (lactobacillus)': MedicineExplanation(_U.probiotic),
  // Allergy, cough, cold, asthma
  'cetirizine': MedicineExplanation(_U.allergy, [_T.drowsy]),
  'levocetirizine': MedicineExplanation(_U.allergy, [_T.drowsy]),
  'fexofenadine': MedicineExplanation(_U.allergy),
  'chlorpheniramine': MedicineExplanation(_U.allergy, [_T.drowsy]),
  'montelukast': MedicineExplanation(_U.asthmaAllergy),
  'montelukast + levocetirizine': MedicineExplanation(_U.asthmaAllergy, [_T.drowsy]),
  'salbutamol': MedicineExplanation(_U.bronchodilator),
  'budesonide': MedicineExplanation(_U.inhaledSteroid),
  'doxofylline': MedicineExplanation(_U.bronchodilator),
  'ambroxol': MedicineExplanation(_U.mucus, [_T.drinkWater]),
  'bromhexine': MedicineExplanation(_U.mucus, [_T.drinkWater]),
  'dextromethorphan': MedicineExplanation(_U.dryCough, [_T.drowsy]),
  'ambroxol + levosalbutamol + guaifenesin': MedicineExplanation(_U.coughCombo, [_T.drinkWater]),
  'prednisolone': MedicineExplanation(_U.steroid, [_T.dontStop]),
  'methylprednisolone': MedicineExplanation(_U.steroid, [_T.dontStop]),
  'deflazacort': MedicineExplanation(_U.steroid, [_T.dontStop]),
  'xylometazoline': MedicineExplanation(_U.blockedNose),
  'saline nasal': MedicineExplanation(_U.salineNose),
  // Vitamins and supplements
  'vitamin d3 (cholecalciferol)': MedicineExplanation(_U.vitD),
  'vitamin b12 (methylcobalamin)': MedicineExplanation(_U.vitB12),
  'multivitamin': MedicineExplanation(_U.multivitamin),
  'calcium + vitamin d3': MedicineExplanation(_U.calcium),
  'ferrous ascorbate + folic acid': MedicineExplanation(_U.iron, [_T.darkStool]),
  'folic acid': MedicineExplanation(_U.folic),
  'vitamin c': MedicineExplanation(_U.vitC),
  'zinc': MedicineExplanation(_U.zinc),
  'omega-3 fatty acids': MedicineExplanation(_U.omega3),
  // Diabetes
  'metformin': MedicineExplanation(_U.diabetes, [_T.dontStop]),
  'glimepiride': MedicineExplanation(_U.diabetes, [_T.lowSugar, _T.dontStop]),
  'metformin + glimepiride': MedicineExplanation(_U.diabetes, [_T.lowSugar, _T.dontStop]),
  'gliclazide': MedicineExplanation(_U.diabetes, [_T.lowSugar, _T.dontStop]),
  'sitagliptin': MedicineExplanation(_U.diabetes, [_T.dontStop]),
  'vildagliptin': MedicineExplanation(_U.diabetes, [_T.dontStop]),
  'teneligliptin': MedicineExplanation(_U.diabetes, [_T.dontStop]),
  'pioglitazone': MedicineExplanation(_U.diabetes, [_T.dontStop]),
  'dapagliflozin': MedicineExplanation(_U.diabetes, [_T.drinkWater, _T.dontStop]),
  'empagliflozin': MedicineExplanation(_U.diabetes, [_T.drinkWater, _T.dontStop]),
  // Heart, blood pressure, cholesterol
  'amlodipine': MedicineExplanation(_U.bp, [_T.dontStop]),
  'telmisartan': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'telmisartan + amlodipine': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'losartan': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'olmesartan': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'ramipril': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'enalapril': MedicineExplanation(_U.bp, [_T.dizzyStand, _T.dontStop]),
  'atenolol': MedicineExplanation(_U.betaBlocker, [_T.dontStop]),
  'metoprolol': MedicineExplanation(_U.betaBlocker, [_T.dontStop]),
  'bisoprolol': MedicineExplanation(_U.betaBlocker, [_T.dontStop]),
  'hydrochlorothiazide': MedicineExplanation(_U.diuretic, [_T.moreUrine]),
  'chlorthalidone': MedicineExplanation(_U.diuretic, [_T.moreUrine]),
  'furosemide': MedicineExplanation(_U.diuretic, [_T.moreUrine]),
  'atorvastatin': MedicineExplanation(_U.cholesterol, [_T.dontStop]),
  'rosuvastatin': MedicineExplanation(_U.cholesterol, [_T.dontStop]),
  'clopidogrel': MedicineExplanation(_U.bloodThinner, [_T.tellDentist, _T.dontStop]),
  'aspirin': MedicineExplanation(_U.bloodThinner, [_T.tellDentist, _T.dontStop]),
  // Other common medicines
  'levothyroxine': MedicineExplanation(_U.thyroid, [_T.dontStop]),
  'gabapentin': MedicineExplanation(_U.nervePain, [_T.drowsy, _T.dontStop]),
  'pregabalin': MedicineExplanation(_U.nervePain, [_T.drowsy, _T.dontStop]),
  'amitriptyline': MedicineExplanation(_U.amitriptyline, [_T.drowsy, _T.dontStop]),
  'escitalopram': MedicineExplanation(_U.mood, [_T.dontStop]),
  'flunarizine': MedicineExplanation(_U.migrainePrevent, [_T.drowsy]),
  'sumatriptan': MedicineExplanation(_U.migraineAttack),
  'betahistine': MedicineExplanation(_U.vertigo),
  'allopurinol': MedicineExplanation(_U.goutPrevent, [_T.drinkWater]),
  'colchicine': MedicineExplanation(_U.goutAttack),
  'tamsulosin': MedicineExplanation(_U.prostate, [_T.dizzyStand]),
  // Skin, eye, ear, mouth
  'clotrimazole': MedicineExplanation(_U.skinFungal, [_T.externalOnly]),
  'mupirocin': MedicineExplanation(_U.skinAntibiotic, [_T.externalOnly]),
  'betamethasone': MedicineExplanation(_U.skinSteroid, [_T.externalOnly]),
  'hydrocortisone': MedicineExplanation(_U.skinSteroid, [_T.externalOnly]),
  'ketoconazole': MedicineExplanation(_U.skinFungal, [_T.externalOnly]),
  'permethrin': MedicineExplanation(_U.scabies, [_T.externalOnly]),
  'calamine': MedicineExplanation(_U.calamine, [_T.externalOnly]),
  'povidone iodine': MedicineExplanation(_U.antiseptic, [_T.externalOnly]),
  'ciprofloxacin (eye)': MedicineExplanation(_U.eyeAntibiotic, _anti),
  'moxifloxacin (eye)': MedicineExplanation(_U.eyeAntibiotic, _anti),
  'carboxymethylcellulose (eye)': MedicineExplanation(_U.eyeLubricant),
  'chlorhexidine': MedicineExplanation(_U.antiseptic, [_T.externalOnly]),
};

/// Brand name (lower case) → generic name, built from the catalog.
final Map<String, String> _brandToGeneric = () {
  final Map<String, String> m = <String, String>{};
  for (final MedicineEntry e in kMedicineCatalog) {
    for (final String b in e.brands) {
      m.putIfAbsent(b.toLowerCase(), () => e.name.toLowerCase());
    }
  }
  return m;
}();

/// Keys sorted longest first, so "Pantoprazole + Domperidone" wins over
/// "Pantoprazole" when both appear in a typed name.
final List<String> _keysLongestFirst = _byName.keys.toList()
  ..sort((String a, String b) => b.length.compareTo(a.length));

/// Finds the explanation for a prescribed medicine, or null if unknown.
/// Accepts generic names, catalog brand names, and names with extra words.
MedicineExplanation? explainMedicine(String name, String form) {
  final String n = name.trim().toLowerCase();
  if (n.isEmpty) return null;
  final bool eyeForm = form == 'Drops' &&
      _byName.containsKey('$n (eye)');
  if (eyeForm) return _byName['$n (eye)'];
  final MedicineExplanation? exact = _byName[n];
  if (exact != null) return exact;

  // Brand typed instead of generic (e.g. "Dolo", "Augmentin").
  for (final MapEntry<String, String> b in _brandToGeneric.entries) {
    if (n == b.key || n.startsWith('${b.key} ')) {
      final MedicineExplanation? viaBrand = _byName[b.value];
      if (viaBrand != null) return viaBrand;
    }
  }

  // Longer name containing a known generic (e.g. "Paracetamol IP").
  for (final String k in _keysLongestFirst) {
    final String bare = k.replaceAll(RegExp(r'\s*\(.*\)'), '');
    if (bare.length >= 4 && n.contains(bare)) return _byName[k];
  }
  return null;
}
