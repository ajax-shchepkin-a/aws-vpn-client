# Integration points with ics-openvpn

Base: ics-openvpn v0.7.69, core submodule at the upstream commit `c29ee42`; `tools/apply-aws-patch.sh` applies `patches/aws-2.8.patch` to it.
Every place where this project touches upstream files:

| File | Place | What it does |
|---|---|---|
| `main/.../core/AppHooks.java` | whole file | Interfaces `ExternalAuth` and `TextFilter`, with static setters |
| `main/.../core/OpenVpnManagementThread.java` (CRLF) | `processPWFailed`, log lines, `networkChange` | Hands `CRV1` failures to `AppHooks`, filters log text, sends `SIGUSR1` on a network change |
| `main/.../core/OpenVPNService.java` | `beginExternalAuth`, `externalAuthFinished`, `stopVPN`, delayed stop, route filter, graph intent | Keeps the service alive during sign-in, starts the second connection, ignores routes shorter than /8 |
| `main/.../core/VpnStatus.java` | `updateStateString`, `logMessageOpenVPN` | Ignores the stop states during sign-in, filters log text |
| `main/.../ICSOpenVPNApplication.java` | `onCreate` | Calls `AppIntegration.install()` |
| `main/src/main/AndroidManifest.xml` | whole file | Only the exported components listed in `SECURITY.md` |
| `main/build.gradle.kts`, `settings.gradle.kts`, `gradle/libs.versions.toml` | module and plugin entries | Adds `:aws-sso`, application id |
| `core` submodule | `patches/aws-2.8.patch` | Bigger buffers for the long SAML password |

## Scope of the fork
- Core: OpenVPN 2 only. Submodules: `openvpn`, `openssl`, `lz4`.
- One build variant, English texts, no upstream screens, remote control API, boot receiver or managed configuration.
- Release builds use R8 and resource shrinking; `main/proguard-rules.pro` keeps the serialized profile classes
  (`VpnProfile`, `Connection`), the JNI methods and the protobuf classes of the profile encryption.

`OpenVpnManagementThread.java` uses CRLF line endings; keep them when editing.

## Taking a new upstream version
1. Merge or rebase onto the new tag. Conflicts can only be in the files of the table above.
2. Apply the patch: `tools/apply-aws-patch.sh`. If it does not apply, port the buffer sizes by hand
   (the patch lists them) and regenerate it.
3. Run `tools/ci-check.sh`, then `tools/smoke-connect.sh` on a phone.
4. Update the table above when a place moved.
