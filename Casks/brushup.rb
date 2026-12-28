cask "brushup" do
  version "1.7"
  sha256 "9f08a871b255836bc1980cbfece6e08dba217604659ec19d81981c00fdc04a20"

  url "https://github.com/jiangkun9871/BrushUp/releases/download/#{version}/BrushUp-#{version}-mac.zip"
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

  caveats <<~EOS
    BrushUp isn't notarised by Apple, so macOS blocks it the first time.
    Try to open it once, then go to System Settings → Privacy & Security
    and click Open Anyway.

    刷百遍没有经过苹果公证，第一次打开会被系统拦下：先试着打开一次，
    再到「系统设置 → 隐私与安全性」点「仍要打开」。
  EOS
end
