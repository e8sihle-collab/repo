# e8 Tweaks

Independent rootless iOS tweaks by [e8sihle](https://github.com/e8sihle-collab). Not affiliated with WhatsApp or Apple.

## Install the source

Add **https://e8sihle-collab.github.io/repo/** to Sileo, or visit the [public repository site](https://e8sihle-collab.github.io/repo/).

## e8Connect 1.3.1 · Free

See your Bluetooth earbuds’ battery when they connect. A compact card shows the charge each earbud reports, with an optional case reading and haptics that follow your swipe.

Open **Settings → e8Connect** to choose a layout. For real readings only, turn on **Show charging case**, choose **Leave blank**, open the lid and tap **Show connected device**. Case reporting varies by model and firmware.

Built for rootless iOS 15+ with PreferenceLoader and tweak injection. The package contains arm64 and arm64e builds. Hardware testing of the new case reader is still pending.

[Preview and setup](https://e8sihle-collab.github.io/repo/e8Connect.html) · [Download the DEB](https://github.com/e8sihle-collab/repo/releases/download/public-debs/com.e8.connect_1.3.1_iphoneos-arm64.deb) · [Report an issue](https://github.com/e8sihle-collab/repo/issues)

## e8WALiquid 10.0.0 RC9 • Free public release candidate

Adaptive glass for WhatsApp: native Chats, Calls and Updates layouts, adaptive header pills, menus and photo controls, responsive rim/sheen and spring motion. Optional developer tools are off by default.

- [Release details, compatibility, credits and privacy](https://e8sihle-collab.github.io/repo/e8WALiquid.html)
- [Universal rootless DEB](https://github.com/e8sihle-collab/repo/releases/download/public-debs/e8WALiquid-10.0.0-rc9-arm64e-universal.deb) (ARM64 + ARM64E; minimum compiled target iOS 15.5)
- [Raw universal dylib](https://e8sihle-collab.github.io/repo/e8WALiquid-10.0.0-rc9-universal.dylib) (for inspection only; use DEB to install)
- [Support / issue reports](https://github.com/e8sihle-collab/repo/issues). Please remove any private chat content or personal information from reports.

CI and package verification passed. Real-device compatibility across WhatsApp and iOS versions is not yet certified. Requires compatible LiquidAss, libSandy, PreferenceLoader and tweak injection. Keep a working backup and don't force an overwrite.

Credits: **e8sihle** (tweak); [dylv / winaviation and contributors](https://github.com/winaviation-tweaks/liquidass) (LiquidAss rendering dependency); [opa334](https://github.com/opa334/libSandy) (libSandy shared settings dependency). Neither dependency is bundled or redistributed by this repository.

## e8GPT Fix 0.4.0 beta 2 • Free and MIT open source

An unofficial experimental rootless tweak for legacy ChatGPT, with local HTTP status diagnostics, opt-in exact-build crash recovery and official website shortcuts. Requires a compatible rootless environment and tweak injection (iOS 15.0+ build target, intended for legacy iOS 16). ARM64 and ARM64e compiled and verified by CI; real-device testing pending.

**Caution:** Recovery is off by default and applies only to ChatGPT 1.2024.348, build 12643679358, with an exact runtime fingerprint. It may omit conversation entries or cause crashes. Server restrictions and required updates are not bypassed. No automatic uploads; redact logs before sharing.

- [Release details](https://e8sihle-collab.github.io/repo/e8GPTFix.html)
- [Universal rootless DEB](https://github.com/e8sihle-collab/repo/releases/download/public-debs/e8GPTFix-0.4.0-beta2-universal.deb)
- [MIT-licensed source](source/e8GPTFix)
- Developer: **e8sihle**. Independent, not affiliated with OpenAI.

## BTMic Router 2.1.1 • Free public release

**Keep your AirPods. Use your iPhone mic.** BTMic Router lets you keep Bluetooth earphones connected for audio output while selecting the iPhone's built-in microphone for input. If your AirPods microphone sounds muffled or compressed, this gives you another option for potentially clearer voice notes and calls. Results depend on the app, iPhone and Bluetooth route.

Rootless jailbreak; iOS 15.0+ declared minimum; ARM64 Mach-O verified. Requires tweak injection and PreferenceLoader; CCSupport recommended for the Control Center module. Developer reports the build works on their device; compatibility across apps and devices has not been independently tested. Siri and call behavior varies; cellular call routing is off by default.

**Security:** Security note: this build uses permissive (0777) permissions for its shared routing-settings and diagnostic-log directory. Other processes able to access that directory can read or modify these files. Disable diagnostic logging if you do not need it, do not share raw logs, and use on a trusted jailbreak setup only. Permission hardening is planned, not included in 2.1.1.

- [Release details and security notes](https://e8sihle-collab.github.io/repo/BTMicRouter.html)
- [Rootless ARM64 DEB](https://github.com/e8sihle-collab/repo/releases/download/public-debs/com.user.btmicrouter_2.1.1_iphoneos-arm64.deb)
- Developer: **e8sihle**. Independent, not affiliated with Apple.

## Development catalog

These are work-in-progress previews, not public releases. Versions indicate development snapshots; device compatibility is not certified. These development snapshots remain separate from the public releases above.

| Project | Development snapshot | Focus |
| --- | --- | --- |
| e8SpotifyGlass | 5.0.0 beta 10 | Glass-inspired Spotify styling for older iOS, with an emphasis on the mini-player, tab bar and motion. |
| e8WALiquid — next generation | Newer development builds | Continued work on glass coverage, native layouts and adaptive visuals. RC9 remains the public release. |
| E8 Glass Studio | 0.8.0 | A standalone experimental app for refining Metal-rendered glass, refraction, materials and interaction. |
| E8 GlassKit | 0.8.0 | Reusable glass rendering components for exploration across app interfaces. |
| E8 GlassLab | 0.3.1 | Visual test lab for lenses, moving surfaces and rendering experiments. |
| e8Weather27 | 0.5.0 | A visual refresh for stock Weather, exploring modern glass while retaining native functions. |
| e8ClockFonts | 1.1.0 | Custom Lock Screen typography, designed to work alongside compatible glass styling. |
| e8Lock27 | Prototype | Lock Screen visual experiments for older devices, with a focus on depth and glass. |
| e8GitHub | 1.0 beta 3 | Experimental compatibility work for the GitHub iOS app. |
| e8ClaudeFix | 0.7.0 installer | Experimental Claude compatibility and crash diagnostics; no public build or promised fix. |
| e8WABackup | 1.0.1 | Media backup experiments for WhatsApp and Google Drive; verify a backup before removing local files. |
| e8Infinity | 0.1.0 | A diagnostic prototype for memory and storage visibility. It does not create additional physical capacity. |
| e8Runtime | 0.6.1 script | Developer-focused runtime and UI inspection experiments with local diagnostic exports. |
| e8GlassInspector | 1.0.0 | A research tool for inspecting glass-related view hierarchies and rendering behavior. |
| e8Tempo | 0.2.1 | Spotify debugging and interface experimentation. |
| e8SpotifyDiagnostics | Diagnostic prototype | Local diagnostic tooling for investigating Spotify behavior on older iOS. |
| e8DevTools | Prototype | Early development tooling for local tweak investigation. |

[Explore the interactive project catalog](https://e8sihle-collab.github.io/repo/#projects) · [Shop e8](https://e8sihle-shop.fourthwall.com/)

## Download activity

[Live download-count dashboard](https://e8sihle-collab.github.io/repo/downloads.html) · [GitHub traffic (maintainers)](https://github.com/e8sihle-collab/repo/graphs/traffic). GitHub release-asset counts cover mirror downloads only, not direct Sileo/APT requests or confirmed installs. Existing direct package URLs and Sileo metadata remain unchanged. The mirror only adds copies of validated public DEBs; for a withdrawn package, remove its matching mirror asset too. Never overwrite an existing versioned asset; publish a newer version instead.

## Publish an update

1. Build and test a rootless Theos package. Keep editable source and device logs in private development storage.
2. Upload one versioned universal DEB per package/version to `debs/` on main. Bump the version for updates.
3. Check Actions → Publish e8 Tweaks; refresh Sileo once Pages deploys.
4. Remove an affected DEB from main to pull a release, then verify the next deployment. This does not uninstall existing copies.

Package indexes are generated automatically. Repository metadata is unsigned and served through HTTPS. Only explicitly approved open-source projects belong under source/; keep unreleased code, device logs and secrets private.

