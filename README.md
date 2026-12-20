# DMP app

Daily Morning Program (DMP) phone app, built with Flutter. See `docs/ARCHITECTURE.md` for the folder map and rules.
Every push to `main` builds the Android file on GitHub (Actions tab > latest run > Artifacts > dmp-android).
`ci/debug.keystore` is a TEST signing key only. The Play Store release will use a separate private key.
