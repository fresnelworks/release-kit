cask "veildesk" do
  version "1.0.0"
  sha256 "8e7f4c65537dcddac6d6e2c276f0aef65fb6801ba9621b466f1d4b5523d0830e"

  url "https://downloads.fresnelworks.com/veildesk/VeilDesk-#{version}-arm64.dmg"
  name "VeilDesk"
  desc "Zero-network reversible document, PDF & screenshot redaction workbench"
  homepage "https://fresnelworks.com/veildesk"

  livecheck do
    url "https://fresnelworks.com/veildesk/appcast.json"
    strategy :json do |json|
      json["version"]
    end
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "VeilDesk.app"

  zap trash: [
    "~/Library/Application Support/VeilDesk",
    "~/Library/Caches/com.fresnelworks.veildesk",
    "~/Library/Preferences/com.fresnelworks.veildesk.plist",
    "~/Library/Saved Application State/com.fresnelworks.veildesk.savedState",
  ]
end
