# AWS VPN Client for Android

Connects to an existing AWS Client VPN endpoint with SAML single sign-on. Based on
[ics-openvpn](https://github.com/schwabe/ics-openvpn) with the AWS patch for the OpenVPN 2.8 core.

## Use
1. Install the APK, open the app, choose Other actions > Profiles > Add and pick the `.ovpn` file exported from AWS.
2. Connect. The sign-in page opens in the phone browser; after signing in the app connects.
3. Turn Private DNS off (or Automatic): with a fixed Private DNS server name internal sites do not open.
4. Other actions > Share logs sends a log with the sign-in data hidden.

The profile must contain `verify-x509-name`: the app finds the server address through DNS, so it checks the certificate name.
Up to five profiles can be saved.

## Layout
| Path | Content |
|---|---|
| `ics-openvpn/` | The app (submodule). App code: `main/src/main/java/app/awsvpn/client/`; sign-in logic: `aws-sso/`; update check: `updates/` |
| `patches/aws-2.8.patch` | Patch for the OpenVPN core (larger buffers for the sign-in answer) |
| `update.properties` | Address of the version file and check period in hours |
| `tools/` | Build, check and test scripts |
| `docs/` | `ARCHITECTURE.md`, `DECISIONS.md`, `UPSTREAM.md`, `RELEASE.md`, `RUNBOOK_AWS_CHANGE.md` |
| `SECURITY.md` | Data handling and permissions |

## Build
Needs JDK 17, Android SDK 37.0, NDK 30.0.14904198 and cmake 3.22.1.
```
tools/apply-aws-patch.sh     # applies the patch to the core submodule (safe to repeat)
tools/ci-check.sh            # unit tests, debug build, manifest and text checks
tools/build-release.sh       # signed release APK in dist/ (needs the release key, see docs/RELEASE.md)
```

## Tests
`tools/ci-check.sh` needs no phone. `tools/smoke-emulator.sh <debug|release> <apk>` checks start-up, profile import and
read-back on an emulator or a phone (the pipeline runs it on an emulator). On a phone, `tools/smoke-connect.sh` runs the full
sign-in and connection and `tools/security-check.sh` looks for sign-in data in logs and app storage; both read the profile
file and the endpoint name from `AWSVPN_PROFILE` and `AWSVPN_HOST`.

## License
GNU General Public License v2 with the additional terms of ics-openvpn (`ics-openvpn/doc/LICENSE.txt`).
