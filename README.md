# DMP app

Daily Morning Program (DMP) phone app, built with Flutter.
Every push to `main` builds the Android file on GitHub (Actions tab > latest run > Artifacts > dmp-android).
`ci/debug.keystore` is a TEST signing key only. The Play Store release will use a separate private key.
