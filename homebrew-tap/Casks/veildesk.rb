cask "veildesk" do
  version "1.0.1"
  sha256 "ec6a457680fdc832c0cb473eb583ecd94436d0d6381f8f4f56c1d15319a0da0f"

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
