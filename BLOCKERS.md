# Blockers and workarounds

- **Apple build and device validation:** this environment is Linux and has no Xcode, Apple SDKs, simulators or connected iPhone/iPad/Mac. Workaround: build and test Foundation-only Swift on Linux and syntax-parse Apple source; those checks do not compile SwiftUI, SceneKit or the app. A Mac with Xcode and target devices/simulators is needed to close this blocker.
- **Real Bau-Scan interchange:** private repository schema was inspected via the connected account, but no real `.roomscan`/`.housescan` sample has been tested. Workaround: use a clearly labelled synthetic fixture and a conservative reviewed proposal; real scans and `.housescan` remain open.
- **DWG and That Open `.frag`:** no verified native writer is in the repository. Workaround: provide correctly labelled experimental DXF and IFC previews; independently test genuine formats before claiming support.
- **Push timing:** user requested a push at 10% remaining of the five-hour limit. The environment does not expose that percentage; the last user-reported value was 67%. Local commits are retained until the user-reported threshold or a later instruction authorizes an earlier push.
