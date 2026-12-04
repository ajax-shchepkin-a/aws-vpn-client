# Release

Releases are built and published by GitHub Actions (`.github/workflows/android-release.yml`) from the
`main` branch only.

## Publishing a version
1. Set `versionName` in `ics-openvpn/main/build.gradle.kts` (`versionCode` is the number of commits of this repository)
   and add a section `## <versionName>` with notes for users to `CHANGELOG.md`; merge the change into `main` through
   a pull request. The workflow stops when the section is missing.
2. Run the workflow "Android release" (Actions > Android release > Run workflow) and enter the version, or push
   the tag `android-v<versionName>` on a commit of `main`.
3. The workflow checks that the commit is on `main` and that the version matches `versionName`, runs the
   unit tests, the emulator smoke test and the build, then waits for the approval of the Environment `release`.
4. After the approval it signs the APK, verifies the signature and creates the GitHub Release with
   `aws-vpn-client.apk` and `version.json`. The notes from `CHANGELOG.md` are the text of the release and the
   notes in the update message of the app. The release is marked as the latest one.

The app reads `https://github.com/<owner>/aws-vpn-client/releases/latest/download/version.json`. This address and
the check period are in `update.properties` (`manifest_url`, `check_interval_hours`) and are read at build time.
Releases of other platforms must be created with `--latest=false`.

Users install the APK over the old one. The signature is the same, so profiles stay.

## Signing key
The key is never in the repository.
- GitHub: Environment `release` holds the secrets `ANDROID_KEYSTORE_BASE64` (the keystore, base64),
  `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`. The key password equals the store password.
- Local build: `~/.awsvpn-release/` holds `release.keystore` (RSA 4096, alias `awsvpn`) and `signing.properties` with
  `keystoreFile`, `keystorePassword`, `keystoreAliasPassword`, `keystoreAlias` (mode 600).

Back up the keystore and its passwords in a password manager or a private vault. Users cannot update an app that is
signed with another key: they must uninstall it first, which removes their profiles.

Create a key (only when none exists):
```
keytool -genkeypair -keystore ~/.awsvpn-release/release.keystore -alias awsvpn -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=AWS VPN Client"
```

## Building by hand
```
tools/build-release.sh
```
Builds all ABIs, verifies the signature and writes `dist/aws-vpn-client.apk`. Do not pass
`-Pandroid.injected.build.abi`: it marks the APK as test-only. Write the version file with
`tools/make-update-file.sh <version> <apk url> "notes" > version.json`.
