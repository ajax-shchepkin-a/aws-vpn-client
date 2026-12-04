# Release

Releases are built and published by GitHub Actions (`.github/workflows/android-release.yml`) from the
`main` branch only.

## Publishing a version
The version is set in the app, in the fork `ics-openvpn`, and the release is built from the commit that this
repository's submodule `android/ics-openvpn` points to. A new version therefore takes two pull requests, then
the release run. The version in the run, in `versionName` and in `CHANGELOG.md` must be the same: the first step of
the workflow stops the release otherwise, before anything is signed.

1. **Fork (`ics-openvpn`, branch `aws-vpn`).** Open a pull request that sets `versionName` in
   `main/build.gradle.kts` (about line 64, in `defaultConfig`) to the new version, together with the change of the
   app if there is one. In the browser: open the file on GitHub, choose "Edit this file", change the value, choose
   "Create a new branch for this commit and start a pull request", then create the pull request and merge it
   (squash). `versionCode` is the number of commits of this repository and is not edited.
2. **This repository.** Open a pull request that
   - points the submodule to the merged commit of the fork:
     ```
     git checkout -b app-<version>
     cd android/ics-openvpn && git fetch origin && git checkout origin/aws-vpn && cd ../..
     git add android/ics-openvpn
     ```
   - adds the section `## <version>` with short notes for users to `android/CHANGELOG.md`.

   Merge it after the checks pass. Changes of the pipeline, the documents or the tools alone do not need a new version.
3. **Release run.** Actions > Android release > Run workflow, branch `main`, the version. Alternatively push the tag
   `android-v<version>` on a commit of `main`.
4. **Tests.** The workflow checks that the commit is on `main` and that the version matches, then runs the unit tests and
   the emulator smoke tests (the debug build and the minified release build).
5. **Approval.** After the tests the job "Build and sign" waits: open the run, choose "Review deployments", tick
   `release`, "Approve and deploy". Only this approval gives the job the signing key.
6. **Result.** The job signs the APK, verifies the signature and creates the GitHub Release with `aws-vpn-client.apk`
   and `version.json`. The notes from `CHANGELOG.md` are the text of the release and the notes in the update message of
   the app. The release is marked as the latest one.

The app reads `https://github.com/<owner>/aws-vpn-client/releases/latest/download/version.json`. This address and
the check period are in `update.properties` (`manifest_url`, `check_interval_hours`) and are read at build time.
Releases of other platforms must be created with `--latest=false`.

Users install the APK over the old one. The signature is the same, so profiles stay.

### Typical mistakes
| Message of the first step | Cause |
|---|---|
| `Version X does not match versionName Y` | The submodule still points to an older commit of the fork, or step 1 was skipped. |
| `CHANGELOG.md has no notes for version X` | The section `## X` is missing in `android/CHANGELOG.md`. |
| `Run this workflow from the main branch` | The run was started from another branch. |
| `The tag android-vX already exists` | The version was released before; use a new one. |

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
