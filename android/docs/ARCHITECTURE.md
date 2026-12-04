# Architecture

## Modules
```
aws-sso/ (JVM, no Android)             main/ (Android app, package app.awsvpn.client)
  AwsProtocol   AWS constants            MainScreen + ui/*   the screens
  Crv1Challenge server message parser    data/               ProfileStore, LogFiles
  SsoFlow       sign-in steps            sso/                SsoSession and the Android adapters
  SamlListener  loopback receiver        update/             version file download, background job
  ServerResolver, OvpnImporter,          AppIntegration      registers the adapters at start
  LogRedactor                            core/AppHooks.java  the one seam into ics-openvpn
updates/ (JVM, no Android)
  UpdateManifest, UpdateCheck
```
`aws-sso` and `updates` have unit tests that run in seconds on the JVM. `aws-sso` talks to the platform
through three interfaces: `ResponseReceiver`, `BrowserOpener` and `FlowLog`.

The address of the version file and the check period come from `android/update.properties` through `BuildConfig`.
`update/UpdateScheduler` plans the background job `update/UpdateJob` when the app starts.

## Sign-in
1. The first connection uses `AwsProtocol.FIRST_USER` and `FIRST_PASSWORD`; the server refuses it with `CRV1:...`.
2. `OpenVpnManagementThread` passes the message to `AppHooks`, which calls `SsoSession`.
3. `SsoSession` runs `SsoFlow`: it opens the loopback listener, then the browser, and waits for the SAML
   response (`AwsProtocol.SIGN_IN_TIMEOUT_MILLIS`).
4. The answer built by `AwsProtocol.answer` goes into the password cache, and `OpenVPNService.externalAuthFinished`
   starts the second connection to the same server address.
5. While the sign-in runs the service stays alive (`AppHooks.externalAuthActive`) and shows "Waiting for identity".

## Rules
- Constants and formats of AWS are only in `AwsProtocol` and `Crv1Challenge`.
- Secrets stay in memory and logs pass through `LogRedactor` (`AppHooks.filterText`).
- Texts for users are in `res/values/app_strings.xml`.
- Test hooks for adb exist only in `src/debug` (`DebugHooks`).
- Changes in ics-openvpn files are small calls into `AppHooks`; see `UPSTREAM.md`.
