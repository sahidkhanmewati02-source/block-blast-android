# SUPER BLOCK BLAST — Android + SK Studio content site

Flutter WebView wrapper for the self-contained `block-blast.html` game.

## Build APK

Push to `main` or `feature/firestore-legal-settings` to run **Build Block Blast APK** in GitHub Actions. The workflow generates Android scaffolding, adds INTERNET permission to the generated manifest, and builds a signed release APK using the existing repository secrets:

- `KEYSTORE_BASE64`
- `KEYSTORE_PASSWORD`
- `KEY_ALIAS`
- `KEY_PASSWORD`

Do not replace or rotate these signing secrets when updating game content.

## Admin & legal content setup

### 1. Firebase project

1. Create or select a Firebase project.
2. Add a Firebase Web App and copy its public web configuration.
3. Enable **Cloud Firestore** (production mode).
4. Enable **Authentication → Sign-in method → Email/Password**.
5. Create exactly one admin user using the email below. Verify that email address.
6. Replace `YOUR_FIREBASE_PROJECT_ID`, `YOUR_FIREBASE_WEB_API_KEY`, and the app ID placeholders in `block-blast.html`, `public/admin/index.html`, and `public/privacy.html`, `public/terms.html`, `public/about.html`.

The web API key is public Firebase client configuration. Never put the admin password or a service-account key in this repository.

### 2. Firestore security rules

Publish the exact rules from `firestore.rules` in Firebase Console → Firestore Database → Rules. They allow public reads only for the named public content documents and allow writes only to the single verified admin email `sahidkhanmewati02@gmail.com`. All other collections are denied. If you change the admin email, update the rule and admin page allow-list together before deployment.

### 3. Seed / edit content

The game includes offline defaults for Privacy Policy, Terms, About, Open Source Licenses, Contact, Share, Social and App Information. Its score, best score, saved board/pieces/score and sound setting remain in device localStorage; this game does not upload those player values. If ads are enabled, third-party ad providers such as Google AdMob may process device/advertising data under their own policies.

Open `/admin/` on the deployed site, sign in with the verified admin account, choose a tab, edit Markdown or the settings fields, preview, and save. Public documents are read by the game through the Firestore REST API and cached locally for offline display. Replace the clearly marked legal placeholders and have the policies reviewed before publication; this is not legal advice.

### 4. Firebase Hosting deploy

Install Firebase CLI on your computer, sign in, select the project, and deploy:

```bash
npm install -g firebase-tools
firebase login
firebase use --add
firebase deploy --only firestore:rules,hosting
```

Run these commands from the repository root. Select the Firebase project you configured above. The site files are in `public/`.

### 5. Permanent public URLs

After deployment, Firebase Hosting provides a project URL. Use:

- Privacy Policy: `https://YOUR_PROJECT_ID.web.app/privacy.html`
- Terms: `https://YOUR_PROJECT_ID.web.app/terms.html`
- About: `https://YOUR_PROJECT_ID.web.app/about.html`
- Admin: `https://YOUR_PROJECT_ID.web.app/admin/`

Use the Privacy Policy URL in Google Play Console / AdMob after you replace the placeholders and verify the deployed content.

### 6. Manual checklist

- [ ] Create/select Firebase project and register Web App.
- [ ] Enable Firestore and Email/Password Authentication.
- [ ] Create and verify the one admin account.
- [ ] Replace public Firebase config placeholders in game, admin and public pages.
- [ ] Deploy `firestore.rules` and verify a non-admin write is denied.
- [ ] Run Firebase Hosting deploy.
- [ ] Sign in to `/admin/`, save each document and confirm public pages update.
- [ ] Install the signed APK and verify settings, offline cache, share sheet, external links, score, Continue, save and sound.

## Privacy / player data boundary

The game stores gameplay state only on the device. The app's public-content reads are not player-data uploads. The only authentication account is the single content administrator. No analytics SDK is configured by this project. Optional advertising or externally configured audio/link providers are third parties and may make their own network requests.

`PostScoreAdChannel` remains the existing optional ad integration hook. The APK signing logic remains in `.github/workflows/build.yml`.
