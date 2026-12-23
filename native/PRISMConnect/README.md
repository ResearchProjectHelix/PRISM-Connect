# PRISM Connect for iPhone

Native SwiftUI companion for the existing PRISM Connect mobile app. It signs in against the same Supabase project and provides the alerts and patient directory views.

## Open and configure

1. Install XcodeGen on a Mac (`brew install xcodegen`).
2. From this directory run `xcodegen generate` and open `PRISMConnect.xcodeproj`.
3. Edit `Config.xcconfig` and set `SUPABASE_URL` and `SUPABASE_ANON_KEY` to the same public values used by `artifacts/mobile-web/.env` (`VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`). Do not use a service-role key.
4. Select your iPhone or a simulator and build/run. Signing team selection is managed by Xcode.

The generated project is intentionally omitted from source control; `project.yml` is its source. The app currently includes sign-in, session restoration, alert generation, patient search, and account settings. No Mac/Xcode toolchain is available in this Windows workspace, so signing and device builds must happen on a Mac after xtool/Xcode is available.
