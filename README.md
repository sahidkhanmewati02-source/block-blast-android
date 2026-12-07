# Block Blast Android

Flutter WebView wrapper for `assets/block-blast.html`.

## Build
Push to `main` (or `master`) to run GitHub Actions. Open **Actions → Build Block Blast APK → Artifacts** and download `block-blast-release-apk`.

The workflow generates Android platform scaffolding with `flutter create`, resolves `webview_flutter`, and builds a release APK. This is an unsigned-for-store / locally installable release APK; configure Android signing secrets later for Play Store publishing.

`PostScoreAdChannel` is registered in `lib/main.dart` as a placeholder for a future AdMob interstitial integration.
