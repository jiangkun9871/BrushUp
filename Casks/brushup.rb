cask "brushup" do
  version "1.7.1"
  sha256 "376ef81a735ce7294568144a3ef236e5beacc5f0a3eb0f5e088533817018a18c"

  url "https://github.com/jiangkun9871/BrushUp/releases/download/#{version}/BrushUp-#{version}.dmg"
  name "BrushUp"
  name "刷百遍"
  desc "Spaced-repetition vocabulary app"
  homepage "https://github.com/jiangkun9871/BrushUp"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "刷百遍.app"

  zap trash: [
    "~/Library/Application Support/io.github.jiangkun9871.brushup",
    "~/Library/Preferences/io.github.jiangkun9871.brushup.plist",
    "~/Library/Saved Application State/io.github.jiangkun9871.brushup~iosmac.savedState",
  ]
end
