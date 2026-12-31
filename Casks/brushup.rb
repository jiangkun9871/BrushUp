cask "brushup" do
  version "1.9"
  sha256 "3c8458de8104fc7504247bd129eace7dfd8fd7ad0c6ce9111bf5c4f7a29c2b56"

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
