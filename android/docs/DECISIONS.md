# Decisions

## Core: OpenVPN 2
The app uses the OpenVPN 2.8 core of ics-openvpn with a small patch (`patches/aws-2.8.patch`).

Why:
- AWS Client VPN speaks the OpenVPN protocol. The SAML sign-in is an extension on top of it (the `CRV1` challenge
  and an answer of about 20 KB). OpenVPN 2 needs one change for it: larger control channel buffers. That is the whole patch.
- The sign-in flow was checked against a real endpoint with this core, including the connection after the
  browser sign-in.
- It needs no C++ libraries beyond OpenSSL and LZ4, so the APK is about 5 MB, the build takes minutes
  and there are fewer third-party components to keep up to date.
- The OpenVPN 2 core is the long-standing, most used core of ics-openvpn.

The AWS desktop clients use OpenVPN 3 with Amazon's modifications. Both cores work with the same server.

## Scope of the app
Only what the sign-in and the connection need is part of the app.

| Not included | Reason |
|---|---|
| OpenVPN 3 core, its libraries (`openvpn3`, `asio`, `fmt`, `mbedtls`), SWIG | One core is enough (see above); about 13 MB of code and a longer build. |
| Speed test | Not needed. |
| Upstream screens and settings | The app has its own screens; every extra component is more to review. |
| Remote control API for other apps, external app permissions | No other app should start or stop the tunnel. |
| Start at boot, shortcut and quick tile launchers, file import, managed configuration | The sign-in needs the user every time; profiles are imported on the screen only. |
| Other build variants, translations, example modules | One variant with English texts is built and tested. |

The result is two exported components (the launcher screen and the VPN service); see `SECURITY.md`.
Everything above is in the history of upstream (`UPSTREAM.md` names the base commit) and can be taken back
for a single feature when it is needed.

## Conditions to move to OpenVPN 3
Stay on OpenVPN 2 until one of these is true:
1. The server requires behavior that the OpenVPN 2 core cannot provide (for example a change in the
   authentication exchange or in the size of the authentication data).
2. The OpenVPN 2 core of ics-openvpn stops receiving security fixes, or the patch cannot be applied to it any more.
3. A feature that the product needs exists only in OpenVPN 3.

What the move involves:
- take the sources of OpenVPN 3 that Amazon publishes with its client, and the submodules `openvpn3`, `asio`, `fmt`,
  `mbedtls`, plus SWIG for the build;
- connect the `CRV1` handling to the OpenVPN 3 event interface (`AppHooks` is the seam for the OpenVPN 2 management
  interface and needs an equivalent);
- expect about 13 MB more in the APK and a longer build;
- repeat the checks: `tools/smoke-connect.sh` on a phone against a real endpoint, `tools/security-check.sh`, the unit tests.

Do it first on a branch as a spike and compare with the current core before changing the release build.
