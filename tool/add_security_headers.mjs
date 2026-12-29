// Adds security headers to the website's Firebase Hosting config (safe to run twice).
//   node tool/add_security_headers.mjs ../medi_connect_verify_site/firebase.json
// Then deploy the website:  bash tool/deploy_web.sh
import { readFileSync, writeFileSync } from 'node:fs';

const file = process.argv[2];
if (!file) {
  console.error('Usage: node tool/add_security_headers.mjs <path to website firebase.json>');
  process.exit(1);
}
const cfg = JSON.parse(readFileSync(file, 'utf8'));
const hosting = Array.isArray(cfg.hosting) ? cfg.hosting[0] : cfg.hosting;
if (!hosting) {
  console.error('No "hosting" section found in ' + file);
  process.exit(1);
}
const SECURITY = [
  // Browsers must not guess file types (stops uploaded files being run as scripts).
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  // Nobody can put the site inside a frame (clickjacking).
  { key: 'X-Frame-Options', value: 'DENY' },
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  // Microphone (dictation) and camera (report photos) only for this site; nothing else.
  { key: 'Permissions-Policy', value: 'camera=(self), microphone=(self), geolocation=(), payment=(), usb=()' },
  { key: 'Strict-Transport-Security', value: 'max-age=31536000; includeSubDomains' },
  // Safe CSP that does not break Flutter web: no framing, no plugins, no base-tag tricks.
  { key: 'Content-Security-Policy', value: "frame-ancestors 'none'; object-src 'none'; base-uri 'self'; form-action 'self'; upgrade-insecure-requests" },
];
hosting.headers = hosting.headers ?? [];
// Our block is the '**' entry that holds X-Frame-Options; create it the first time.
let block = hosting.headers.find((h) => h.source === '**' &&
  (h.headers ?? []).some((x) => x.key === 'X-Frame-Options'));
if (!block) {
  block = { source: '**', headers: [] };
  hosting.headers.push(block);
}
for (const h of SECURITY) {
  const existing = block.headers.find((x) => x.key === h.key);
  if (existing) existing.value = h.value; else block.headers.push(h);
}
writeFileSync(file, JSON.stringify(cfg, null, 2) + '\n');
console.log('Security headers added to ' + file);
