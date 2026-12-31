# Hexbound — iOS Release Guide

*Source of truth: this file + `Hexbound/fastlane/` + `Hexbound/Config/` + `Hexbound/Hexbound/App/AppConstants.swift`. Updated: 2026-04-19*

---

## Prerequisites

1. **Apple Developer Account** with App Store Connect access
2. **Xcode 15+** with iOS 17 SDK. On **Xcode 26** also the **Metal Toolchain** component: the app compiles a Metal shader
   (`Views/Minigames/DescentNightGrade.metal`) and Xcode 26 ships the Metal compiler separately — Xcode offers it on the
   first build ("Download Xcode support for Metal Toolchain?" → Download & Install), or install it ahead:
   Xcode → Settings → Components, or `xcodebuild -downloadComponent MetalToolchain`.
3. **Fastlane** installed: `brew install fastlane`
4. **Upload auth configured**: prefer App Store Connect API key env vars for CI, or use local ignored file `Hexbound/fastlane/Appfile.local`
5. **Signing**: valid provisioning profile "Hexbound AppStore" for `com.hexbound.app`

Current repo reality:

- `Fastfile` lanes exist and are usable as the release skeleton
- release identity is intentionally kept out of the tracked `Appfile`
- CI-friendly upload auth can come from App Store Connect API key env vars
- local team/account overrides belong in ignored local files or env vars
- treat Fastlane release as **validated setup-required**, not ad hoc manual editing

## Environment Config

Runtime config is injected at build time:

- `Hexbound/Config/Shared.xcconfig`
- `Hexbound/Config/Debug.xcconfig`
- `Hexbound/Config/Release.xcconfig`
- `Hexbound/Config/Local.secrets.xcconfig` (ignored, local-only)

Important clarification:

- Swift no longer owns backend/auth/google IDs directly
- `AppConstants.swift` now reads values from `Info.plist`, which is fed by the xcconfig layer
- local machines should copy `Local.secrets.example.xcconfig` → `Local.secrets.xcconfig`
- today the local staging host may still equal production until dedicated staging infra exists; the preflight now warns about that explicitly

## Release Preflight

Before `fastlane build` or `fastlane beta`:

```bash
cd Hexbound
python3 scripts/check_release_config.py
```

The same preflight now runs automatically from Fastlane and from `scripts/deploy_testflight.sh`.

Preferred auth model:

- CI / shared release machine: `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, and either `APP_STORE_CONNECT_API_KEY_PATH` or `APP_STORE_CONNECT_API_KEY_CONTENT(_BASE64)`
- local release from a developer Mac: ignored `Hexbound/fastlane/Appfile.local`

## Release Flow

### 1. Bump Version

```bash
cd Hexbound

# Patch: 1.0.0 → 1.0.1
fastlane bump_patch

# Minor: 1.0.x → 1.1.0
fastlane bump_minor

# Major: 1.x.x → 2.0.0
fastlane bump_major
```

### 2. Build + Upload to TestFlight

```bash
fastlane beta
```

This runs:
1. Increment build number
2. Archive with Release configuration
3. Upload to App Store Connect / TestFlight
4. Print success with version + build number

This step depends on:

- upload auth being present at runtime, either via App Store Connect API key env vars or Apple ID based Fastlane identity
- valid iOS runtime config in `Config/Local.secrets.xcconfig`

### 3. Test in TestFlight

1. Open TestFlight app on device
2. Install latest build
3. Test critical flows: login, PvP, shop, dungeons
4. Check for crashes in App Store Connect → TestFlight → Crashes

### 4. Submit to App Store

1. Go to App Store Connect → Hexbound → App Store tab
2. Create new version
3. Select TestFlight build
4. Fill in release notes
5. In the admin: Сезон и задания → Рубильники → «Тестовые покупки» must say «Гемы получают все». App Review buys in
   Apple's sandbox against the production server; with the switch closed its purchase is refused and the build comes back.
   The same goes for TestFlight testers. A change takes up to five minutes
6. Submit for review
7. Once the version is out, close the switch: test purchases then work for our own accounts only

### 5. Tag in Git

```bash
# After successful TestFlight upload
git tag ios-v1.0.1-build42
git push origin --tags
```

## Build Only (No Upload)

```bash
fastlane build
```

Useful for verifying compilation before committing.
This lane only needs valid iOS runtime config and signing; App Store Connect upload auth is required for `fastlane beta`, not for `fastlane build`.

For repo-local smoke verification, `xcodebuild -project Hexbound/Hexbound.xcodeproj -scheme Hexbound -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` is still the cleanest non-upload gate.

## Fastlane Files

| File | Purpose |
|------|---------|
| `Hexbound/fastlane/Fastfile` | Lane definitions + release preflight + upload auth selection |
| `Hexbound/fastlane/Appfile` | Bundle identifier + env/local identity loading |
| `Hexbound/fastlane/Appfile.local` | Ignored local Apple ID based release credentials |
| `Hexbound/Config/*.xcconfig` | Build-time runtime config by environment |

## Setup Checklist (First Time)

- [ ] Copy `Hexbound/Config/Local.secrets.example.xcconfig` → `Hexbound/Config/Local.secrets.xcconfig`
- [ ] Fill in API / Supabase / Google values
- [ ] For CI/shared machine: set `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, and key path/content env vars
- [ ] For local release: copy `Hexbound/fastlane/Appfile.local.example` → `Hexbound/fastlane/Appfile.local` or provide `FASTLANE_*` env vars
- [ ] Create App ID `com.hexbound.app` in Apple Developer Portal
- [ ] Create provisioning profile "Hexbound AppStore"
- [ ] Create app in App Store Connect (see `docs/10_operations/TESTFLIGHT_GUIDE.md` for details)
- [ ] Run `python3 scripts/check_release_config.py`
- [ ] Run the **Everything** workflow on the commit that ships (Actions → Everything → Run workflow) and read its summary: it compiles the app as **Release**, which `ci.yml` does not, and runs every other check the repo has (`scripts/check_everything.py --list`)
- [ ] Run `fastlane build` to verify everything works

## Common Mistakes

| Mistake | Fix |
|---------|-----|
| "No signing certificate" | Open Xcode → Signing & Capabilities → enable Automatic Signing |
| "Provisioning profile not found" | Create "Hexbound AppStore" profile in developer.apple.com |
| Missing upload auth | Set App Store Connect API key env vars, or create `fastlane/Appfile.local`, or provide `FASTLANE_*` env vars |
| Build number conflict | Fastlane auto-increments, but if stuck: manually set in Xcode |
| Thought Swift hardcoded the backend config | Config now comes from `Config/*.xcconfig` + `Info.plist`, not from Swift source |
| Build stops on "Download Xcode support for Metal Toolchain?" (Xcode 26) | Download & Install — the Metal compiler for `DescentNightGrade.metal`; "Continue without Downloading" fails the build |

## Rollback

- **TestFlight**: Remove build from test group in App Store Connect
- **App Store**: Submit previous version as new release (cannot truly rollback)
- **Emergency**: Enable maintenance mode via backend feature flag, push hotfix
