# e8 Tweaks

Independent rootless iOS tweaks by [e8sihle](https://github.com/e8sihle-collab). Not affiliated with WhatsApp or Apple.

## Install the source

Add **https://e8sihle-collab.github.io/repo/** to Sileo, or visit the [public repository site](https://e8sihle-collab.github.io/repo/).

## e8WALiquid 10.0.0 RC9 • Free public release candidate

Adaptive glass for WhatsApp: native Chats, Calls and Updates layouts, adaptive header pills, menus and photo controls, responsive rim/sheen and spring motion. Optional developer tools are off by default.

- [Release details, compatibility, credits and privacy](https://e8sihle-collab.github.io/repo/e8WALiquid.html)
- [Universal rootless DEB](https://e8sihle-collab.github.io/repo/debs/e8WALiquid-10.0.0-rc9-arm64e-universal.deb) (ARM64 + ARM64E; minimum compiled target iOS 15.5)
- [Raw universal dylib](https://e8sihle-collab.github.io/repo/e8WALiquid-10.0.0-rc9-universal.dylib) (for inspection only; use DEB to install)
- [Support / issue reports](https://github.com/e8sihle-collab/repo/issues). Please remove any private chat content or personal information from reports.

CI and package verification passed. Real-device compatibility across WhatsApp and iOS versions is not yet certified. Requires compatible LiquidAss, libSandy, PreferenceLoader and tweak injection. Keep a working backup and don't force an overwrite.

Credits: **e8sihle** (tweak); [dylv / winaviation and contributors](https://github.com/winaviation-tweaks/liquidass) (LiquidAss rendering dependency); [opa334](https://github.com/opa334/libSandy) (libSandy shared settings dependency). Neither dependency is bundled or redistributed by this repository.

## Publish an update

1. Build and test a rootless Theos package. Keep editable source and device logs in private development storage.
2. Upload one versioned universal DEB per package/version to `debs/` on main. Bump the version for updates.
3. Check Actions → Publish e8 Tweaks; refresh Sileo once Pages deploys.
4. Remove an affected DEB from main to pull a release, then verify the next deployment. This does not uninstall existing copies.

Package indexes are generated automatically. Repository metadata is unsigned and served through HTTPS. No source projects, device logs or secrets belong here.
