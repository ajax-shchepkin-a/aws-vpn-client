# Security overview: AWS VPN Client for Android

## Purpose and network access
A client for an existing AWS Client VPN endpoint with SAML single sign-on. The app contains no analytics,
crash reporting or advertising libraries. It connects to:
- the VPN endpoint (UDP or TCP 443) and resolves its DNS name;
- the address configured in `update.properties` for a small version file (HTTPS, no identifiers sent), when the
  user taps "Check for updates" and, unless "Auto-check updates" is turned off, in the background every
  `check_interval_hours`. The background job only shows a notification;
- the system browser, which shows the sign-in page of the identity provider.

Only the routes pushed by the server are tunneled. Routes shorter than /8 are ignored, so general internet
traffic stays outside the VPN.

## Sign-in data
- The app does not ask for or store a user name or password. The first connection uses the fixed values that
  AWS defines for SSO.
- The sign-in address, the session state and the SAML response are held in memory for the sign-in and are
  filtered out of logs. The response is received on `127.0.0.1` only, for a limited time, from the loopback
  interface. Each connection requires a new sign-in.

## Data on the device
Private app storage only: up to five profiles (public CA certificate, server name, profile name), encrypted
with a key from the Android Keystore, and the last saved log files (created when the user shares logs).
Android backup is disabled (`allowBackup=false`).

## Permissions
`INTERNET`, `ACCESS_NETWORK_STATE`, `FOREGROUND_SERVICE` (VPN), `POST_NOTIFICATIONS` (sign-in and update
notices), `RECEIVE_BOOT_COMPLETED` (re-registers the update check after a restart). No access to storage,
contacts or location.

## Exported components
The launcher screen and the VPN service (protected by the system permission `BIND_VPN_SERVICE`). Log files
are shared through a private `FileProvider` with one-time read grants. `tools/ci-check.sh` fails when the
merged manifest has more exported components.

## Supply chain
- Releases are built by GitHub Actions from the `main` branch only. Changes reach `main` through reviewed pull requests.
- The signing key is stored as an Environment secret; signing requires a manual approval by the owner.
- Android accepts an update only when it is signed with the same key as the installed app.
- Third-party code: ics-openvpn, OpenVPN, OpenSSL, LZ4 (see `docs/UPSTREAM.md`).

## Known limits
1. The SAML response is handed to the VPN core as a Java string, so it cannot be erased from memory
   immediately. The core runs in the app's own process; reading it requires root access to the device.
2. The response is a short-lived token. The app opens its port before the browser, and reports an error
   when another app already holds the port.
3. A fixed Private DNS server name breaks internal names; the app shows a hint.
