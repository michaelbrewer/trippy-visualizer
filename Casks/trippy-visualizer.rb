cask "trippy-visualizer" do
  version "1.2.1"
  sha256 "9f1d5c6486e99418c792ec417fd1807d7de3643661e1be8fca6dc74f2b40c6f6"

  url "https://github.com/michaelbrewer/trippy-visualizer/releases/download/v#{version}/TrippyVisualizer-#{version}.dmg"
  name "Trippy Visualizer"
  desc "MilkDrop and GLSL music visualizer with zero-driver system audio"
  homepage "https://github.com/michaelbrewer/trippy-visualizer"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "TrippyVisualizer.app"

  zap trash: "~/Library/Preferences/com.trippyvisualizer.app.plist"

  caveats <<~EOS
    Ad-hoc signed releases are quarantined by macOS Gatekeeper. Clear the
    quarantine flag before opening the app:
      xattr -dr com.apple.quarantine /Applications/TrippyVisualizer.app

    On first launch, macOS will prompt for System Audio Recording permission
    so Trippy Visualizer can react to Spotify, Apple Music, or browser audio
    without BlackHole or virtual audio drivers.

    To load community MilkDrop (.milk) preset packs, press ⌘O in the app
    and choose any folder of .milk or .glsl files.
  EOS
end
