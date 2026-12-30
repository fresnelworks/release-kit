cask "veildesk" do
  version "1.0.2"
  sha256 "564caba36db6591af572f6e18843795392b82b5d028547906cf842fc06f81aa8"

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
