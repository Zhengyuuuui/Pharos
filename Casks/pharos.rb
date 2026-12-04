cask "pharos" do
  version "3.3.0"
  sha256 "539bb6f307a63f9029324fa165d899c74120ae9fee0f497855fce8c32f99e979"

  url "https://github.com/Zhengyuuuui/Pharos/releases/download/v#{version}/Pharos-#{version}.dmg"
  name "Pharos"
  desc "Native macOS menu bar monitor for ports, memory, thermals, fans, battery & AI IDE chats"
  homepage "https://github.com/Zhengyuuuui/Pharos"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :sonoma

  app "Pharos.app"
  binary "#{appdir}/Pharos.app/Contents/MacOS/Pharos", target: "pharos"

  uninstall quit: "local.pharos"

  zap trash: [
    "~/Library/Application Support/Pharos",
    "~/Library/Caches/local.pharos",
    "~/Library/Preferences/local.pharos.plist",
    "~/Library/Saved Application State/local.pharos.savedState",
  ]
end
