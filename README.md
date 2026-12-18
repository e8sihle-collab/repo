# e8 Tweaks

Rootless iOS tweak distribution. Intended source after GitHub Pages is deployed:
https://e8sihle-collab.github.io/repo/

## Publish a tweak

1. Build and test the rootless Theos package (`THEOS_PACKAGE_SCHEME = rootless` and `make package FINALPACKAGE=1`).
2. Open the repository's `debs/` folder on GitHub, then choose **Add file → Upload files**. Upload the versioned `.deb` directly to `main`; do not upload a `.sh` installer here. Bump the package version for an update.
3. Open **Actions → Publish e8 Tweaks** and check that it finishes. Refresh Sileo after deployment. No manual index edits are required.
4. To pull a release, remove the affected `.deb` from `debs/` and verify the next deploy. This doesn't uninstall copies users already installed.

## Initial GitHub setup

1. Create the public repository `e8sihle-collab/repo` with default branch `main`.
2. Commit the contents of this folder, including the hidden `.github` folder. Do not upload the ZIP as a single file.
3. In **Settings → Pages**, set **Source** to **GitHub Actions**. From **Actions → Publish e8 Tweaks**, choose **Run workflow** if needed.
4. Check that the source URL, `Release`, and `Packages` load. Then add the source to Sileo on your phone and test a release from that device.

Only put files here that you intend to share publicly. Do not commit source projects, device logs, or secrets. This starter has no signing key and the package repository metadata is unsigned. GitHub Pages serves files over HTTPS. No tweak binaries are included.
