# Homelens

Download page: <https://homelens.ipcam.dpdns.org/> (GitHub Pages custom domain;
the `homelensipcam-cmd.github.io/homelens/` URL redirects here)

- Android: [Google Play](https://play.google.com/store/apps/details?id=com.homelens.ipcam)
- Android APK + iOS (unsigned IPA, needs sideloading): [GitHub Release](https://github.com/homelensipcam-cmd/homelens/releases/latest) (one versioned release per Android versionName)

The site sources live in [`site/`](site/); push `site/**` and the Pages
workflow deploys it.

Releases are built locally (`~/ipcam/publish_release.sh`), staged into
`release/` (Git LFS), then published from here with
`cd site && TAG=v<versionName> ./publish.sh`: it commits the artifacts,
tags `v<versionName>` (the Android `BUILD_NUMBER`), and pushes; the
[`Release`](.github/workflows/release.yml) workflow then creates the
GitHub Release from the tagged tree.
