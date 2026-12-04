# When AWS changes the sign-in

| Symptom | Likely cause | Where to fix | Test |
|---|---|---|---|
| "Could not open port 35001" | AWS or the identity provider uses another port | `AwsProtocol.LISTEN_PORT` | `ProtocolTest` |
| Sign-in page does not open, log says the message is not a challenge | Format of `CRV1` changed (fields, flags) | `Crv1Challenge.parse` | `SsoTest`, add the new line to `fixtures/server-messages.txt` |
| Browser sign-in works, server rejects the second connection | Format of the password changed | `AwsProtocol.answer` | `ProtocolTest` |
| "Could not find the server" | Naming of the endpoint changed | `ServerResolver`, `AwsProtocol.DNS_PREFIX_BYTES` | `SsoTest` |
| `PUSH_REPLY` never comes, core log shows a buffer error | Data got bigger than the buffers | `patches/aws-2.8.patch` | `tools/smoke-core.sh` |
| Sign-in times out although the user signed in | Timeout too short | `AwsProtocol.SIGN_IN_TIMEOUT_MILLIS` | `SsoFlowTest` |

Steps: reproduce with `Share logs` (its first line states the protocol values in use), fix the one
place from the table, add a fixture line or a test, run `tools/ci-check.sh`, then
`tools/smoke-connect.sh` on a phone.
