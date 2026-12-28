cask "trippy-visualizer" do
  version "1.3.0"
  sha256 "4d565751ef64f63c5042611990f3db81b0c6216167b99077cf91b0fc5fe07e89"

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
