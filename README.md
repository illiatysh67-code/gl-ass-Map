# gl(ass) map

A MapKit-based map app for iOS 16+ and macOS 15+, built with Xcode 26.
Liquid Glass UI on iOS 26 / macOS 26 and later, frosted material on older systems.
Light and dark follow the device, with an override in Settings.

## Features
- 3D map with pitch slider and rotation
- Map styles: Standard, Satellite, Hybrid, 3D Flyover, Hybrid 3D
- Place search, pins, and a details card
- Directions by drive, walk, or transit, with travel time and distance
- Traffic and 3D buildings toggles
- Locate-me button

## Setup
1. Install XcodeGen: `brew install xcodegen`
2. In this folder run `xcodegen generate`
3. Open `GlassMap.xcodeproj` in Xcode 26
4. Select your Team under Signing for each target, then run on iPhone or My Mac

Or create a new Multiplatform App in Xcode and drag the `GlassMap` folder in.
Set iOS deployment to 16.0 and macOS deployment to 15.0.

## Upload to GitHub
```
git init
git add .
git commit -m "gl(ass) map"
git branch -M main
git remote add origin https://github.com/<you>/glass-map.git
git push -u origin main
```

## Next steps
- Add an app icon in an Asset Catalog
- Long-press to drop a pin
- Google Maps SDK can be added later with an API key, but its data and
  look come from Google's terms, so this build uses Apple's MapKit
