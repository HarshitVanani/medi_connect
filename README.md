# MediConnect

**A doctor–patient clinic app with a fair live queue, digital prescriptions pharmacists can verify, and on-device medical AI that helps the doctor (and never replaces them).**

Built with Flutter and Firebase · Android (iOS and web planned) · English, हिन्दी, ગુજરાતી

<p>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.38-02569B?logo=flutter">
  <img alt="Firebase" src="https://img.shields.io/badge/Firebase-Auth%20·%20Firestore%20·%20Hosting-FFCA28?logo=firebase&logoColor=black">
  <img alt="TFLite" src="https://img.shields.io/badge/On--device%20AI-TensorFlow%20Lite-FF6F00?logo=tensorflow&logoColor=white">
  <img alt="ML Kit" src="https://img.shields.io/badge/OCR-Google%20ML%20Kit-4285F4?logo=google&logoColor=white">
</p>

| Patient home & live queue | Care Plan | Doctor queue | X-ray AI (doctor) | Patient result |
|---|---|---|---|---|
| ![](docs/screenshots/01_patient_home.png) | ![](docs/screenshots/02_care_plan.png) | ![](docs/screenshots/03_doctor_queue.png) | ![](docs/screenshots/04_xray_ai_doctor.png) | ![](docs/screenshots/05_xray_patient_card.png) |

---

## Why

In many Indian clinics patients wait for hours without knowing their turn, prescriptions are hard to read, paper reports get lost, and doctors are too busy to explain results. MediConnect puts the whole visit on the phone: book, see your live place in the queue, get a clear prescription and keep every report, while the doctor gets tools that save time.

## Features

### For patients
- **Find a doctor and book** an in-person or **video** visit (video visits open WhatsApp video).
- **Live queue:** your token, how many people are ahead and an estimated wait, updated in real time.
- **Fair by design:** requests are accepted strictly in booking order; a patient can report urgent symptoms, and any emergency priority the doctor gives is logged with a reason.
- **Care Plan:** one card per visit with the consultation transcript, the prescription and the doctor-reviewed reports. Search, date filter and bookmarks.
- **Prescription explainer** in English, Hindi and Gujarati: what each medicine is for and when to take it.
- **Automatic re-checkups:** the doctor sets a follow-up date and time; the app books it one day before and shows a countdown.
- **Documents:** upload reports and X-rays (camera, gallery or PDF), keep them, and share any of them with a doctor later.
- **Lab results in plain words:** colour-coded values (high, low or normal), what each test means, and the doctor's note.

### For doctors
- **Queue control:** accept in order, start the next patient, a 2-minute no-show timer, emergency priority (with a reason), decline (with a reason).
- **Prescription pad** with medicine autocomplete, **dictation** (English/Hindi/Gujarati), clinic hours and digital signature.
- **Pharmacy-ready PDF prescriptions:** registration number, Rx / Schedule H1 tags, telemedicine rules (e.g. no Schedule X on video visits), and a **QR code** pharmacists scan to verify the prescription on a public page.
- **Finish consultation** saves the prescription and sends the patient a WhatsApp summary.
- **Reports tab:** review patients' reports, write notes, **read lab values with AI** and **analyse chest X-rays with AI**.

### For admins and pharmacists
- Admins approve doctor accounts (medical registration number) and see a **fairness report** of the queue.
- Pharmacists verify any prescription at the verify page by scanning its QR code. It shows the original medicines and whether the prescription has expired.

## On-device AI

All AI runs **on the phone, offline**: there is no server, no cost per scan, and nothing leaves the device. The doctor always decides; the patient only ever sees the doctor's decision.

### 1. Lab report reading
Google ML Kit reads each page; a rule-based parser rebuilds the table rows (even on tilted photos), compares every value with the range printed on the report (or a built-in adult range for about 50 common tests) and flags high, low and very abnormal values. The doctor checks and approves before the patient sees anything.

### 2. Chest X-ray AI (two models)

```mermaid
flowchart LR
  A[Upload / photo of X-ray] --> B[Doctor crops the film]
  B --> C{Gate model<br/>chest X-ray?}
  C -- no --> D[Rejected with a reason]
  C -- yes, ≥90% sure --> E[Findings model<br/>8 findings + heatmaps]
  E --> F[AI suggests:<br/>normal / discuss / needs attention]
  F --> G[Doctor decides]
  G --> H[Patient sees one coloured card<br/>+ doctor's note, in their language]
```

| Model | Architecture | Trained on | Size |
|---|---|---|---|
| **Gate**: chest X-ray / other X-ray / not an X-ray | MobileNetV3-Small (Keras) | NIH, paediatric pneumonia, MURA, bone-fracture X-rays, photos, brain MRI, generated documents | 1.9 MB |
| **Findings** | DenseNet-121 from TorchXRayVision (CheXpert start), fine-tuned in PyTorch, converted ONNX → TFLite | all 112,120 NIH X-rays + RSNA radiologist labels + Shenzhen TB set | 14 MB |

Every finding gets one of three answers: **Likely** (cut-off chosen so ≤5% of healthy X-rays are flagged), **Unlikely** (≤5% of real cases missed), or **AI unsure: doctor decides**. Each finding also has a heatmap that shows where the model looked.

### Results (test patients never seen in training; split by patient)

| Finding | AUROC | When it says "Unlikely", it's right |
|---|---|---|
| Pneumonia / consolidation *(vs radiologist labels)* | **0.858** | 95% |
| Enlarged heart | 0.891 | 99.7% |
| Fluid in the lungs | 0.893 | 99.9% |
| Fluid around the lung | 0.860 | 98.7% |
| Collapsed lung | 0.822 | 99.3% |
| Part of the lung not fully open | 0.776 | 98.3% |
| Nodule or mass | 0.750 | 98.2% |
| **Gate model** (3 classes, 3,324 images) | accuracy 100% | n/a |
| **External test:** children's pneumonia X-rays, another country (5,856 images) | **0.904** | n/a |

### What testing taught us (the honest part)
- **Pneumonia, version 1:** trained on NIH's automatically text-mined labels, AUROC 0.779, and a "Likely pneumonia" call was right only 20% of the time. A real pneumonia X-ray from Wikipedia scored 4%. **Version 2** used RSNA radiologist labels: AUROC 0.858, "Likely" right 82% of the time, and the same X-ray now ranks pneumonia as its top finding.
- **TB scored 0.997, which was too good to be true.** The TB database took TB images and normal images from different sources, so the model learned to recognise the *source*. Retrained on the Shenzhen hospital set and tested on **Montgomery County (USA)**, it scored **0.654**. **TB is therefore not shown in the app.**
- **Phone photos of a screen** caused a false "collapsed lung" and misplaced heatmaps, so we added a **crop step** before the AI reads the image.

These models are decision support for qualified doctors only. They are not a medical device and must not be used to diagnose anyone.

## Architecture

```mermaid
flowchart TB
  subgraph Phone [Flutter app]
    UI[Patient · Doctor · Admin screens]
    AI[TFLite X-ray models<br/>ML Kit OCR]
    PDF[PDF + QR prescriptions]
  end
  UI <--> FS[(Cloud Firestore<br/>security rules)]
  UI <--> AUTH[Firebase Auth]
  PDF --> WA[WhatsApp share / video]
  QR[Pharmacist scans QR] --> WEB[Firebase Hosting<br/>verify page] --> FS
```

- **Firestore security rules** do the server's job on the free plan: booking numbers come from a transactional counter (so nobody can jump the queue), the doctor can only change specific fields, patients only see their own records, and the prescription verify records are readable one at a time but can't be listed.
- **Free (Spark) plan by design:** there are no Cloud Functions and no Storage, so report pages are compressed to under 500 KB and stored in Firestore, and all AI runs on the device.

**Tech:**
- **App:** Flutter 3.38 / Dart 3.10, Firebase Auth, Cloud Firestore, Firebase Hosting.
- **On-device AI:** tflite_flutter, google_mlkit_text_recognition.
- **Prescriptions, voice and sharing:** pdf + printing, speech_to_text, url_launcher (WhatsApp).
- **Images:** image, image_picker, file_picker.
- **ML training:** TensorFlow/Keras, PyTorch, TorchXRayVision, onnx2tf, Google Colab (T4 GPU).

## Project structure

```
lib/
  core/            theme, utilities, medicine rules (Rx / H1 / tele-prohibited)
  features/
    auth/          sign-in, sign-up, roles, doctor approval
    appointments/  booking, live queue, fairness, doctor queue
    prescriptions/ prescription pad, PDF + QR, Care Plan
    reports/       documents, upload, viewer, lab value reading
    xray/          on-device X-ray AI, crop, heatmaps, patient card
    explainer/     medicine explanations (EN / HI / GU)
    recheck/       automatic re-checkup booking
    admin/         doctor approvals, fairness report
assets/models/     chest_gate.tflite, chest_findings.tflite (+ settings JSON)
firestore.rules    database security rules
ml/notebooks/      the three training notebooks (Colab)
```

## Run it yourself

1. Install Flutter 3.38+ and the Firebase CLI.
2. Create your own Firebase project, then run `flutterfire configure` (this creates `lib/firebase_options.dart` for **your** project).
3. Enable **Email/Password** sign-in and **Cloud Firestore**, then publish `firestore.rules`.
4. Run `flutter pub get`, then `flutter run`.
5. To retrain the AI, open the notebooks in `ml/notebooks/` in Google Colab with a T4 GPU (see `ml/README.md`).

## Roadmap
- [x] Booking, live queue, fairness, re-checkups, prescriptions with QR verification
- [x] Reports, lab reading, on-device chest X-ray AI
- [ ] Play Store release and privacy policy
- [ ] Push notifications, WhatsApp Cloud API (needs the paid Firebase plan)
- [ ] iOS and web versions

## Datasets and credits
- **NIH ChestX-ray14:** Wang et al., *ChestX-ray8*, CVPR 2017 (NIH Clinical Center).
- **RSNA Pneumonia Detection Challenge (2018)** annotations: Radiological Society of North America, Society of Thoracic Radiology and MD.ai; Shih et al., *Radiology: AI* 2019. Used under the RSNA terms of use and attribution.
- **Shenzhen and Montgomery County TB sets:** U.S. National Library of Medicine; Jaeger et al., 2014.
- **Paediatric chest X-rays:** Kermany et al., *Cell* 2018.
- **MURA:** Stanford ML Group (research use).
- **TorchXRayVision** (Cohen et al.), CheXpert-trained DenseNet weights.
- Intel Image Classification, Brain Tumor MRI and Bone Fracture Multi-Region datasets (Kaggle).

Check each dataset's licence before any commercial use.

## Author
**Harshit Chetanbhai Vanani**, B.Tech Computer Engineering, Indus University, Ahmedabad
