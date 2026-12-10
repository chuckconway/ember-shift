# Releasing

Source builds (`./build-app.sh`) are ad hoc signed and only run on the Mac that built them. A downloadable build has to be signed with a Developer ID and notarized by Apple, or Gatekeeper blocks it.

Every build already uses hardened runtime and `Ember.entitlements`, which notarization requires, so a release build differs from a source build only in its signing identity.

## One-time setup

1. Join the [Apple Developer Program](https://developer.apple.com/programs/).
2. Create a **Developer ID Application** certificate (Xcode → Settings → Accounts → Manage Certificates, or the developer portal) and install it in your login keychain. Confirm it's there:
   ```sh
   security find-identity -v -p codesigning
   # "Developer ID Application: Your Name (TEAMID)"
   ```
3. Create an app-specific password at [account.apple.com](https://account.apple.com) and store notary credentials in the keychain:
   ```sh
   xcrun notarytool store-credentials ember-notary \
     --apple-id you@example.com --team-id TEAMID --password <app-specific-password>
   ```

`notarytool` and `stapler` ship with Xcode, not the Command Line Tools alone.

## Each release

1. Bump `VERSION`.
2. Build, sign, notarize and staple:
   ```sh
   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
   NOTARY_PROFILE=ember-notary \
   ./release.sh
   ```
   It refuses uncommitted changes, so a release always matches a commit. It builds a universal binary (Apple silicon and Intel), produces `build/Ember-Shift-<version>.zip`, checks it with `spctl`, and prints its SHA-256.
3. Copy the zip to `docs/Ember-Shift.zip`, the site's download link, and commit it. The site serves `main`, so the download goes live when that commit reaches `main`.
4. Tag the release commit (`git tag v<version>`) and push the tag.

The build number is the commit count, so it increases with every release; macOS uses it to tell builds apart.

## If notarization fails

```sh
xcrun notarytool log <submission-id> --keychain-profile ember-notary
```

The log names the binary and the rule it broke, usually a missing hardened runtime flag or an unsigned nested binary.
