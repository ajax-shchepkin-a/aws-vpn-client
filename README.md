# AWS VPN Client

Open source clients for AWS Client VPN endpoints that use SAML single sign-on (SSO). Only the routes
pushed by the server go through the VPN (split tunneling); nothing else on the phone is changed.

| Platform | Folder | State |
|---|---|---|
| Android | [`android/`](android/README.md) | Available |
| iOS | [`ios/`](ios/README.md) | Planned |

## Install (Android)
1. Download `aws-vpn-client.apk` from the latest release under [Releases](../../releases) and install it.
2. Import the `.ovpn` file exported from your AWS Client VPN endpoint and connect.

The app looks for new versions by itself; this can be turned off in "Other actions".

## Build
Clone with `git clone --recurse-submodules`. Build instructions are in [`android/README.md`](android/README.md).

## License
GPL-2.0, see [`LICENSE`](LICENSE). The app contains parts of ics-openvpn, OpenVPN, OpenSSL and LZ4
under their own licenses.
