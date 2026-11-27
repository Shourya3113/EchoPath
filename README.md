# EchoPath

EchoPath is a spatial-awareness prototype built for the 2026 Swift Student Challenge. On a LiDAR-equipped iPhone or iPad, it turns live scene depth into a directional tone and overlays a color-coded depth map on the camera view.

## Run on a device

1. Open `EchoPath.xcodeproj` in Xcode with the iOS 26.2 SDK or later.
2. Select the EchoPath target and choose your team under **Signing & Capabilities**.
3. Choose a LiDAR-equipped iPhone or iPad running iOS or iPadOS 26.2 or later and run the app.
4. Allow camera access and tap **Start Experience**. Headphones make the directional cue easier to explore.

## How it works

**Depth.** ARKit supplies a depth map for each supported camera frame. The app samples the middle half of the image vertically and averages positive readings across left, center, and right regions.

**Audio.** A looping tone stays ahead when the center region is clear. When the center averages under 0.6 m, the app directs the tone toward a side averaging at least 1.5 m, preferring the left if both qualify. If neither side qualifies, the tone fades. The audio engine smooths position and volume changes between updates.

**Display.** The camera overlay colors depth readings red below 0.6 m, yellow from 0.6 m to below 1.5 m, and blue from 1.5 m. A text label summarizes the scene. The region averages describe broad areas and can miss small obstacles.

## Project files

- [Xcode project](EchoPath.xcodeproj) and [app source](EchoPath/) — the iPhone and iPad app.
- [Swift package variant](Playground/EchoPath.swiftpm/) — Swift 6 source with an actor-isolated audio engine. Its manifest declares an iOS 16 library product.
