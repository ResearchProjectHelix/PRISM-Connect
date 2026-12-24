# PRISM Connect for iPhone

Native SwiftUI companion for the existing PRISM Connect mobile app. It signs in against the same Supabase project and provides the alerts and patient directory views.

## Open and configure

1. Install XcodeGen on a Mac (`brew install xcodegen`).
2. From this directory run `xcodegen generate` and open `PRISMConnect.xcodeproj`.
3. Edit `Config.xcconfig` and set `SUPABASE_URL` and `SUPABASE_ANON_KEY` to the same public values used by `artifacts/mobile-web/.env` (`VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`). Do not use a service-role key.
4. Select your iPhone or a simulator and build/run. Signing team selection is managed by Xcode.

The generated project is intentionally omitted from source control; `project.yml` is its source. The app currently includes sign-in, session restoration, alert generation, patient search, and account settings.

## Install and receive updates with AltStore Classic

The `Build iOS IPA` GitHub Actions workflow publishes each successful manual build as a GitHub Release. Each release includes an unsigned IPA for AltStore to sign and an AltStore source feed. The repository and its release assets must be publicly reachable by AltStore.

To add the source once, open AltStore, go to **Sources**, choose **Add Source**, and paste this URL:

`https://github.com/ResearchProjectHelix/PRISM-Connect/releases/latest/download/altstore-source.json`

After each GitHub build, refresh the source in AltStore; it will show the new PRISM Connect build as an update. AltStore still needs to sign and install the update, so iOS does not silently install it in the background.

The workflow assigns each run a unique `CFBundleVersion` so AltStore can detect every build. The release uses a stable `latest/download` IPA URL, while the source entry is refreshed with the build number and IPA size on each run.
