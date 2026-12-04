# Decisions

## Core: OpenVPN 3 (openvpn3-core) in a Packet Tunnel
The tunnel runs in a Network Extension (`NEPacketTunnelProvider`) on the OpenVPN 3 core.

Why:
- OpenVPN 2 relies on `fork`/`exec`, its own tun and route handling and a process model that iOS does not offer.
  Running it in an extension needs a large rework. OpenVPN 3 is a library designed to be embedded.
- The core is dual licensed (AGPLv3 or MPLv2). The MPLv2 option can ship inside an app without extending the
  copyleft to the whole app. OpenVPN 2 is GPLv2 only and has no such option.
- The core already parses the `CRV1` dynamic challenge (`openvpn/auth/cr.hpp`).
- OpenVPNAdapter is archived and is not used as a dependency.

Open points, to be checked with a spike before the tunnel is built:
- Whether the core accepts an authentication response of about 20 KB without a patch. If it does not, the
  limit is raised in a patch that is kept in this repository, like `android/patches/aws-2.8.patch`.
- Memory use of the core inside the extension (the limit is about 50 MB on current iOS versions).

## Sign-in
AWS fixes the SAML redirect to `http://127.0.0.1:35001`. `ASWebAuthenticationSession` cannot intercept an
`http` loopback address, so the app runs a small HTTP listener on that address while it is in the foreground
and opens the identity provider in Safari. The listener hands the response to the tunnel for the second
connection. The protocol logic is a platform independent Swift Package with its own unit tests, ported from
`android/ics-openvpn/aws-sso`.

## Distribution
Network Extensions need the paid Apple Developer Program: a free Apple ID cannot sign a Packet Tunnel.
Until an account exists, only the protocol package and its tests are built. Builds for devices follow once
the account is available. Releases are tagged `ios-v*` and are created with `--latest=false`, because the
Android app reads `version.json` from the latest release.

## Platform
Swift and SwiftUI. The minimum iOS version is 16.
