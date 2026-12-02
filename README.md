# Roadmates (SwiftUI, iOS 17+)

## Build
1. On a Mac with Xcode 15+: `brew install xcodegen`
2. In this folder: `xcodegen` (creates Roadmates.xcodeproj)
3. Open it, select the Roadmates target > Signing & Capabilities, choose your Team and change the bundle ID.
4. Run on a real iPhone (the simulator has no Motion & Fitness). Allow Location > Always and Motion & Fitness.

## Make an .ipa
Product > Archive > Distribute App > Ad Hoc (or Development) > Export. The .ipa is saved to the folder you pick.
Distributing to other people needs a paid Apple Developer account (TestFlight or Ad Hoc with registered devices).

## How auto-detect works
Motion & Fitness reports "automotive": a drive starts. After 3 minutes of walking or stationary, it ends and is saved if over 300 m.
If Motion is denied, GPS speed over about 25 km/h starts the drive instead.

## Not done yet
- Convoy sharing between real phones needs a backend. See the TODOs in ConvoyService.swift (demo drivers only for now).
- CarPlay needs Apple's CarPlay entitlement (apply at developer.apple.com) plus a CPTemplate scene.
