# MediConnect security

How MediConnect is protected, what is checked automatically, and what to do if something goes wrong.

**Architecture in one line:** Flutter app (Android + web) → Firebase Authentication + Cloud Firestore (+ Hosting). There is no custom backend server; **the Firestore security rules (`firestore.rules`) are the backend's access control**, and they are tested by `test/firestore_rules/` (76 tests: real attacks must fail, real app flows must succeed).

## Report a problem
Found a security issue? Do not open a public GitHub issue. Message the maintainer (Harshit Vanani) directly on LinkedIn or GitHub.

---

## Checklist status

✅ done in code · 🔧 done, plus a one-time console step below · ➖ not applicable to this architecture (reason given)

### A. Security
| # | Item | Status | How |
|---|---|---|---|
| 1 | Authentication | 🔧 | Firebase Auth (passwords hashed with scrypt by Google; short-lived ID tokens refreshed automatically). Sign-up asks for 8+ characters with letters and a number, and sends a verification e-mail. Console: password policy + e-mail enumeration protection (steps 1–2). |
| 2 | Authorization (RBAC + BOLA/IDOR) | ✅ | Roles only from `users/{uid}.role`; a user can never make themselves doctor/admin. Every rule checks that the record belongs to the caller (appointment, prescription, report, transcript, queue). Tested by swapping ids. |
| 3 | Input validation | ✅ | Rules check types and lengths of every field users write (names, complaints, notes, lists). Firestore has no SQL, so SQL/NoSQL injection does not apply; Flutter renders text, not HTML, and the pharmacist page inserts data with `textContent` (no XSS). |
| 4 | Rate limiting & abuse | 🔧 | Firebase Auth throttles sign-in/sign-up (`too-many-requests`). The app allows one active request per doctor per day; booking numbers come from a server-checked counter. Console: App Check + budget alert (steps 4–5). |
| 5 | Secret management | ✅ | Signing key (`*.jks`, `key.properties`), service accounts and `.env` are git-ignored; gitleaks finds no secrets in the code or its history. The Firebase API keys in `firebase_options.dart` are public identifiers by design (step 3 restricts them). |
| 6 | Excessive data exposure | ✅ | Public doctor profile no longer holds the doctor's signature (moved to a private doc only the doctor can read; copied into each prescription for that patient only). Pharmacist page shows initials only, no diagnosis. Users can read only their own user record. |
| 7 | Mass assignment | ✅ | Every create/update lists exactly which fields may be set (`keys().hasOnly`, `affectedKeys().hasOnly`): patients cannot set token, priority, status "reviewed", lab values, AI results, role, approval or registration number. |
| 8 | CORS, CSRF, security headers | 🔧 | No custom API, so CORS/CSRF do not apply (Firestore uses bearer tokens, not cookies). Website headers: `tool/add_security_headers.mjs` adds nosniff, X-Frame-Options DENY, HSTS, Referrer-Policy, Permissions-Policy and a safe CSP (step 6). |
| 9 | Database & storage isolation | ✅ | Rules deny by default (explicit catch-all). Report images are stored per report and readable only by that patient and that report's doctor. No public storage buckets. |
| 10 | Mobile local storage | ✅ | The app stores no tokens itself; Firebase keeps its session in app-private storage. Android backups and device-to-device transfer of app data are switched off, so it can't be copied off the phone. |
| 11 | Binary & traffic hardening | ✅ | Release: R8 shrinking/obfuscation, not debuggable, HTTPS only (`usesCleartextTraffic=false`, network security config trusts only system CAs). Flutter web release has no source maps. TLS pinning: ➖ not recommended for Google/Firebase endpoints (Google rotates certificates). |
| 12 | Webhooks & SSRF | ➖ | No webhooks or payment callbacks; the app never fetches user-supplied URLs (news links are a fixed list). |
| 13 | Dependency scanning | ✅ | Dependabot (`.github/dependabot.yml`) for pub, npm, Gradle and Actions; CI runs `npm audit` and `flutter pub outdated`. |
| 14 | Secret & code scanning | ✅ | CI runs gitleaks on the full history and `flutter analyze` on every push. |
| 15 | DAST & APK audit | 🔧 | Manual, before each Play Store release (step 8: MobSF / JADX on the release APK). |
| 16 | Debug lockdown | ✅ | Release builds print no logs (`debugPrint` disabled), show no stack traces or red error screens, and show generic error messages instead of raw server errors. No Swagger/GraphQL exists. |

### B. Data integrity & reliability
| # | Item | Status | How |
|---|---|---|---|
| 17 | Transactions & race conditions | ✅ | Booking numbers, OPD tokens and queue moves use Firestore transactions; rules force the booking number to equal the counter written in the same transaction and the time to be the server's clock. |
| 18 | Migrations | ✅ | Schema rules live in git (`firestore.rules`) and are deployed with `firebase deploy --only firestore:rules`; data migrations run in the app (e.g. moving old public signatures, see `DoctorRepository.migrateSignature`). |
| 19 | Backup & recovery | 🔧 | Managed export/PITR need the Blaze plan (step 7). Until then: Firestore export from the console after upgrading, or keep the free plan with low risk (demo data). |
| 20 | Rollback | ✅ | Hosting: Firebase console → Hosting → release history → Rollback. Rules: console → Firestore → Rules → history. App: keep the previous AAB/APK. |
| 21 | Error handling | ✅ | `AuthService.friendlyError` turns every error into a plain message; global Flutter error handlers in `main.dart`. |

### C. Testing & QA
| # | Item | Status | How |
|---|---|---|---|
| 22 | Automated testing | ✅ | `.github/workflows/ci.yml`: analyze → unit tests → rules tests → secret scan → dependency audit on every push and PR. |
| 23 | TDD / red-team | ✅ | Every rule fix comes with an attack test (`test/firestore_rules/rules.test.js`: 76 tests, 46 of them attacks and the rest real app flows that must keep working). |
| 24 | Unit tests | ✅ | Voice-Rx parser, English and Hindi/Gujarati medical correction (`test/*.dart`). |
| 25 | Integration tests | ✅ | Rules tests run real reads/writes against the Firestore emulator for signed-out, patient, other-patient, doctor, other-doctor and admin. |
| 26 | E2E | 🔧 | Manual demo flow (book → accept → Rx → Care Plan → X-ray). Automated Flutter integration tests: future work. |
| 27 | Performance | 🔧 | Lighthouse on the website; Firestore queries are per-user and indexed by single fields. |
| 28 | Accessibility | 🔧 | Material widgets with labels; check with Lighthouse/axe on the website and TalkBack on Android. |
| 29 | Responsiveness | ✅ | Phone, tablet and desktop layouts (`responsive.dart`, sidebar on wide screens). |

### D. DevOps & hygiene
| # | Item | Status | How |
|---|---|---|---|
| 30 | CI/CD | ✅ | GitHub Actions (above). Deploy stays manual: `bash tool/deploy_web.sh`. |
| 31 | Code review | ✅ | Every change goes through a diff review; CI must pass. |
| 32 | Monitoring & uptime | 🔧 | Firebase console usage dashboards; UptimeRobot (free) on `https://mediconnect-4d773.web.app` (step 9). Crashlytics: future work. |
| 33 | Log scrubbing | ✅ | No logs in release builds; Cloud Functions log only ids, never names, tokens or medical data. |
| 34 | Environment separation | 🔧 | Tests use the emulator with project `demo-mediconnect`, never real data. A separate dev Firebase project is recommended before real patients (step 10). |
| 35 | Caching & CDN safety | ✅ | Website served with `Cache-Control: no-cache`; Firestore data never passes through a CDN. |
| 36 | File upload hardening | ✅ | Photos are decoded and re-encoded as JPEG (EXIF/GPS removed); PDFs checked by content (`%PDF`), 25 MB limit, max 5 pages; rules accept only JPEG data (checked by its first bytes), under 1 MB per page. |
| 37 | Data minimization & deletion | ✅ | Optional details only; in-app Delete account removes the user's documents, reports, transcripts, templates, signature, profile and login. |
| 38 | DNS & subdomains | ✅ | Only Firebase-managed `mediconnect-4d773.web.app` / `.firebaseapp.com`; no custom domain or staging sites. |
| 39 | SDK & permission audit | ✅ | Permissions: microphone (dictation), internet, notifications. No ad or tracking SDKs. |
| 40 | Incident response | ✅ | Playbook below. |

---

## One-time console steps

1. **Password policy:** Firebase console → Authentication → Settings → Password policy → Require: minimum 8 characters, lowercase, numeric → Enforce.
2. **E-mail enumeration protection:** Authentication → Settings → User actions → turn on *Email enumeration protection*.
3. **Restrict the API keys:** Google Cloud console → APIs & Services → Credentials:
   - *Android key*: Application restrictions → Android apps → package `com.harshit.mediconnect` + your release SHA-1 (and debug SHA-1 for testing).
   - *Browser key*: Website restrictions → `https://mediconnect-4d773.web.app/*`, `https://mediconnect-4d773.firebaseapp.com/*`, `http://localhost/*`.
   - Both: API restrictions → only Identity Toolkit, Token Service, Cloud Firestore, Firebase Installations, FCM.
   Also Authentication → Settings → Authorized domains: keep only the two Firebase domains and `localhost`.
4. **App Check (abuse protection):** Firebase console → App Check → register Android (Play Integrity) and web (reCAPTCHA v3). Watch the metrics for a week in *unenforced* mode, then enforce for Firestore.
5. **Budget alert** (if you move to Blaze): Google Cloud → Billing → Budgets → ₹100 with e-mail alerts.
6. **Website headers:** `node tool/add_security_headers.mjs ../medi_connect_verify_site/firebase.json`, then `bash tool/deploy_web.sh`. Check at https://securityheaders.com.
7. **Backups** (Blaze only): Firestore → Disaster recovery → enable point-in-time recovery, or schedule exports to a private bucket.
8. **APK audit before each release:** run MobSF (free, Docker) on the release APK; confirm no secrets, `debuggable=false`, cleartext disabled.
9. **Uptime:** UptimeRobot → new HTTP monitor → `https://mediconnect-4d773.web.app/` every 5 minutes.
10. **Separate dev project** before real patients: create `mediconnect-dev`, run `flutterfire configure` for it, and use it for testing.

## Publishing the rules (order matters)
1. Install the new app version on every test phone first (`flutter run` / new APK). Old app versions save the doctor signature on the public profile, which the new rules refuse.
2. Then: `firebase deploy --only firestore:rules` (or paste `firestore.rules` into Firebase console → Firestore → Rules → Publish).
3. Run the rules tests any time: `cd test/firestore_rules && npm install && npm test` (needs Node 20 and Java 21).

## Incident response (1 page)
1. **Contain:** Firestore → Rules → publish a temporary lock-down (`allow read, write: if false;`) if data is being taken; Hosting → Disable site if the website is abused.
2. **Rotate keys:** Google Cloud → Credentials → regenerate the leaked API key, update `firebase_options.dart` with `flutterfire configure`, release a new build. Signing key leaked: Play Console → App integrity → request upload key reset.
3. **Revoke sessions:** Authentication → Users → disable affected accounts; for everyone, revoke refresh tokens with the Admin SDK (`admin.auth().revokeRefreshTokens(uid)`) from a trusted machine.
4. **Find out what happened:** Cloud Logging / Firestore usage graphs; note the time window and which collections were read or changed.
5. **Fix and test:** write a failing test in `test/firestore_rules/` that reproduces it, fix the rules, run all tests, publish.
6. **Tell people:** tell affected users without delay and report the breach to the Data Protection Board of India (the DPDP Act and Rules require both, with a detailed report to the Board within 72 hours; check the current rules). Say what happened, which data, what you did and what they should do.
7. **Write it down:** date, cause, fix, and what will stop it next time, in this file's history.
