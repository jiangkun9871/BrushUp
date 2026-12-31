cask "brushup" do
  version "1.10"
  sha256 "65a7bb39297a680e4d3ec6757bd82ff50a6da9ee6882810e813cec133ddaf61f"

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
