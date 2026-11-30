# Install NEXUS AI on macOS

The app targets macOS 14 or newer. The development DMG contains an ad-hoc-signed local build. A Developer ID–signed, notarized public installer has not been released.

## Build from source

Install Xcode and its command-line tools. In a checkout of the project run:

```sh
./scripts/swift.sh test
./scripts/build-app.sh release
open "dist/NEXUS AI.app"
```

To create a local installer, run `./scripts/package-dmg.sh`. Verify the adjacent checksum from inside `dist` using `shasum -a 256 -c *.dmg.sha256`. Open the DMG and drag NEXUS AI to Applications. If macOS declines to run a downloaded development build, build from the reviewed source locally or use a future notarized distribution.

## First session

1. Start Ollama with an installed chat model. In **Models**, refresh the inventory. NEXUS only queries the loopback service on port 11434.
2. Open **Live session**, type a question and choose **Generate answer**. Typed practice works with capture off.
3. For capture, obtain participant consent, enable the consent switch, then select the microphone or a window. Review the speech and screen context before including it. macOS manages permissions.
4. For coding, prepare the optional Linux verifier using the instructions in [VERIFICATION.md](VERIFICATION.md). Enter a problem, review the source and expected outputs, then choose **Run isolated tests**.
5. Enable encrypted history in **Privacy** if you want to keep answers between launches. Configure cloud access separately in **API configuration**.

## Distribution builds

Use a Developer ID Application identity in the login keychain. Set `NEXUS_DEVELOPER_ID` to the identity name and `NEXUS_NOTARY_PROFILE` to an existing notarytool keychain profile before running the DMG script. The script signs the final bundle and DMG, submits the DMG, staples the ticket and checks Gatekeeper. Apple credentials, agreements, trademark clearance, the owner's release authorization, and validation on a separate Mac remain distribution gates.
