# Google sign-in setup (owner steps)

Google sign-in is the one social login in the first release. It needs a free
Firebase project that belongs to the app, and one fingerprint (SHA-1) of the
signing key. Nothing here is a secret: the file Firebase gives you is a public
app config, and the account passwords never leave your own machine.

Do this once, in this order.

## 1. Create the Firebase project

1. Open https://console.firebase.google.com and sign in with the Google account
   that should own the app.
2. **Add project** → name it (for example `hero-drama`) → continue. Google
   Analytics can be off; the app does not need it for sign-in.
3. Wait for the project to be created, then open it.

## 2. Add the Android app

1. On the project page press the Android icon (**Add app** → Android).
2. **Android package name**: `com.shortdrama.watch` (must match exactly).
3. App nickname: anything, for example `hero-drama-android`.
4. **Register app**, then **Download google-services.json**.
5. Skip the SDK steps that follow - the app already has the SDK wired in.

Send that file to whoever builds the app (or drop it in
`short-drama-mobile/android/app/google-services.json`). It is not a secret, but
it does not belong in the public mirror, so the build script swaps in a
placeholder there.

## 3. Turn on the Google sign-in method

1. In Firebase: **Build → Authentication → Get started**.
2. **Sign-in method** tab → **Google** → enable it → pick a support email →
   **Save**.

## 4. Add the app's SHA-1 (this is the step people forget)

Google only trusts the app if its signing certificate fingerprint is listed.

1. Get the SHA-1 of the key that signs the build:
   - If the build is signed with an upload key:
     `keytool -list -v -keystore <your-upload-key>.jks -alias <alias>`
   - If it is the debug key:
     `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`
2. Copy the **SHA1** line (20 pairs of hex digits, like `AB:CD:...`).
3. In Firebase: **Project settings** (gear) → **Your apps** → the Android app →
   **Add fingerprint** → paste the SHA-1 → **Save**.
4. If the app is also signed by Google Play (Play App Signing), add the SHA-1
   that Play shows under **Release → Setup → App signing** as well. Play
   re-signs the app, so Google sees Play's certificate, not yours.

After adding a fingerprint, download `google-services.json` again - it carries
the OAuth client that matches the fingerprint. Replacing the file means a new
build.

## 5. What the app does with it

- The Google button appears only when the dashboard switch
  **Hero settings → Sign-in options → Google** is on (on by default).
- If the file or the fingerprint is missing, the button is there but the
  sign-in comes back with an error message instead of a session. That is the
  honest failure, not a bug.
- Nothing else in the app needs changing. The keys stay on your side; we never
  ask for them in chat.
