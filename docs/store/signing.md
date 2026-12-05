# Google Play upload key and signed AAB

The bundle uploaded to Google Play must be signed with **Tarik's own upload key**.
The key that used to sit in the repo (`android/app/hero-release.jks` plus
`android/key.properties`) is not usable for that: it was committed to git, so it
is public and has to be treated as compromised. Both files are now untracked and
ignored. History still contains them, which is exactly why a new key is needed
rather than reusing that one.

## 1. Create the upload key (once, on your own machine)

    keytool -genkeypair -v \
      -keystore herodrama-upload.jks \
      -alias herodrama \
      -keyalg RSA -keysize 2048 -validity 10000

Keep the `.jks` file and both passwords:

- one copy in the vault (or an offline backup, e.g. a USB stick in a drawer),
- never in this repository, never in a chat, never in an issue.

Losing this key means you cannot ship an update to an app that is already live
under it (unless Play App Signing key reset is granted). Treat it like a bank card.

## 2. Put it in GitHub secrets

In the repo: **Settings > Secrets and variables > Actions**, add four repository secrets:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | the keystore file, base64 encoded as one line |
| `ANDROID_KEYSTORE_PASSWORD` | the store password you chose |
| `ANDROID_KEY_ALIAS` | the alias, `herodrama` in the command above |
| `ANDROID_KEY_PASSWORD` | the key password you chose |

Base64 of the keystore, on macOS or Linux:

    base64 -w0 herodrama-upload.jks     # Linux
    base64 herodrama-upload.jks         # macOS, then join the lines

Copy the whole single-line string into `ANDROID_KEYSTORE_BASE64`.

## 3. Build the bundle

Actions > **Signed AAB (Google Play)** > Run workflow (branch `app-1.1`).
Leave the version fields empty to use `pubspec.yaml` (`1.1.0+10`), or set
`version_name` / `version_code` for a specific release.

The workflow:

1. refuses to run if any of the four secrets is missing (no silent debug-signed bundle),
2. writes the keystore and `key.properties` on the build machine only,
3. builds `flutter build appbundle --release`,
4. prints the signing certificate SHA-256 so it can be matched against
   Play Console > Test and release > Setup > App integrity,
5. fails if the bundle turns out to be debug-signed,
6. uploads `app-release.aab` as the `play-aab` artifact (14 days).

## 4. First upload

Play Console > your app > Testing > Internal testing > Create new release >
upload the `.aab` from the artifact. Play App Signing then holds the real app
signing key; the upload key above is only for authenticating uploads.

## Local builds

For a local release build, create `short-drama-mobile/android/key.properties`
yourself (copy `key.properties.example`) and drop the `.jks` into
`short-drama-mobile/android/app/`. Both are git-ignored now. Without them a
release build falls back to the debug key, which is fine for a phone install
test and never for the store.

## What still needs Tarik

- Decide whether to use an existing upload key he already owns or the new one above.
- Create it and add the four secrets (the agent must never receive the keystore or its passwords).
- After the first AAB, keep the SHA-256 fingerprint recorded somewhere safe.
