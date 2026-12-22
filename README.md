# Mess-Meter Agent — Team NOVEX

> **LightHouse Hackathon · Track 1: “Here, Together”**  
> Offline-first Flutter client + authoritative Serverpod backend + deterministic agent engine + server-side Gnani Hindi voice proxy.

> **Disclaimer:** Prototype figures are illustrative and explicitly labelled `DEMO DATA`, `DEMO PORTIONS`, or `DEMO LOGIC`. No live pilot or NGO claims are made without real data.

---

## Brand-New Redesigned UI (Warm Alabaster & Forest Emerald)
Instead of the legacy dark-grey/orange layout, this build ships a completely fresh editorial UI:
- **Canvas:** Warm Alabaster `#F6F3EC` · **Surface:** Porcelain `#FFFFFF`
- **Brand / Hero Slab:** Deep Forest Emerald `#0F3D34` with **68pt tabular-nums** kitchen headcount
- **Actions / Alerts:** Terracotta `#C84B1D` · **Saved / Confirmed:** Herb Green `#15803D` · **Safety Hold:** Ochre Amber `#B45309`
- All primary buttons ≥ `58dp`, responsive for `360×640` and text scale `1.3`.

---

## Repository Layout
```text
mess_meter_agent/
├── mess_meter_server/     # Serverpod endpoints, domain engine, Gnani proxy, .spy.yaml models, tests
├── mess_meter_client/     # Serverpod Dart client package (regenerate with `serverpod generate`)
├── mess_meter_flutter/    # Redesigned Flutter app (Student, Kitchen, Warden, Demo Director)
├── preview/index.html     # Self-contained interactive web preview of the exact redesigned UI
├── tool/                  # check_secrets.sh, check_layout.sh, seed_demo.dart
└── .github/workflows/     # CI pipeline (secret scan, tests, layout check, debug APK)
```

---

## Key Guarantees & Acceptance Values
- **Integer-gram math only:** No float kg stored in domain/DB.
  - `342` students: rice `42,408 g` (`42.4 kg`), dal `18,126 g` (`18.1 kg`), veg `24,966 g` (`25.0 kg`)
  - `341` students: rice `42,284 g` (`42.3 kg`)
  - What-if `200` / `450` students: rice `24.8 kg` / `55.8 kg`
  - Snacks (`210`): **Chai litres (`31.5 L`) & Pakode kg (`13.7 kg`)** — never rice/dal/veg!
- **Anomaly guard:** Opt-out spike `> 15%` vs 7-day baseline sets `guardStatus = review_required` and holds previous safe prep plan.
- **Leftover learning (deterministic):** `5 kg` rice leftover (`> 3,000 g`) suggests `124 g → 119 g/student` (floor `80 g`).
- **Two-stage recommendation:** `Pakka batch: 320 students`, `Top-up ready until: 360 students`.
- **Voice security:** Gnani API key exists ONLY in `mess_meter_server/config/passwords.yaml` (git-ignored) or Serverpod Cloud secrets. STT (`Bol Ke Sudhaaro`) creates a proposal card — never mutates directly until **Confirm**.

---

## Run Instructions

### 1. Instant Interactive Preview (No SDK Required)
Open `preview/index.html` in any browser to test the redesigned UI, Student → Kitchen live sync (`342 → 341`, `42.4 → 42.3 kg`), Hindi `Sunao` speech, `Bol Ke Sudhaaro` proposal/confirm, Anomaly Safety Hold, `5 kg` leftover → `119 g`, What-If simulator, offline mode, and `360×640` viewport mode.

### 2. Local Flutter + Serverpod
```bash
# 1. Server secrets (never commit passwords.yaml)
cp mess_meter_server/config/passwords.yaml.example mess_meter_server/config/passwords.yaml

# 2. Generate Serverpod client & models
cd mess_meter_server
serverpod generate
dart test test/

# 3. Run Flutter app (local offline-first repository)
cd ../mess_meter_flutter
flutter pub get
flutter analyze
flutter test
flutter run

# 4. Build against Serverpod Cloud
flutter build apk --release --dart-define=SERVERPOD_URL=https://api.<your-project>.serverpod.space/
```

---

## Two-Minute Hackathon Demo Runbook
Open the **Demo Director** button (wand icon in the top bar) to run steps 1–8 automatically:
1. Reset demo state (`342` students, `42.4 kg` rice)
2. Student opts out of dinner (`342 → 341`, `42.4 → 42.3 kg`)
3. Kitchen taps **Sunao** (deterministic Hindi sentence + TTS fallback)
4. Submit voice correction `"360 students honge"` → proposal card
5. Confirm proposal → plan recomputes for `360`
6. Trigger 15% anomaly spike → safety hold keeps previous plan
7. Record `5 kg` rice leftover → `119 g/student` recommendation
8. Open Warden summary → saved-food explanation, trend chart, and alerts

> *"Numbers deterministic hain. Agent sirf number tab badalta hai jab valid event, rule aur confirmation available ho. Voice phrasing ke liye hai, maths ke liye nahi."*
