# SimpleSign

An on-device iOS IPA signer. Add a certificate, upload an IPA, change its name, bundle ID, version or icon, sign it, and export the signed IPA.

## Build with GitHub Actions

1. Push this repo to GitHub (branch `main`).
2. The **IPA** workflow runs automatically, or start it from the Actions tab.
3. Download `SimpleSign.ipa` from the Releases page (tag `latest`) or from the run's artifacts.

The IPA is unsigned. Sign it once with any certificate you have, install it, and from then on use SimpleSign itself.

## Layout

```
Sources/
  Entry/     app entry point
  Domain/    certificate, package, build and signing-plan models
  Storage/   on-disk records and the observable workspace
  Engine/    IPA reading, Info.plist editing, re-signing (Zsign)
  Screens/   SwiftUI screens
  Shared/    small reusable views and helpers
Assets/      app icon
project.yml  XcodeGen project description
```

## Signing

Signing is done by [Zsign-Package](https://github.com/khcrysalis/Zsign-Package), fetched at build time. Check its license before distributing the app or choosing a license for this repo.

## Exporting

Signed apps are listed on the main screen. **Export** opens the iOS share sheet so you can save the IPA to Files or open it in an installer.

## Settings

Change `PRODUCT_BUNDLE_IDENTIFIER` and `CFBundleDisplayName` in `project.yml`.
