cask "veildesk" do
  version "0.1.0"
  sha256 :no_check # Updated automatically by release-kit on tagged releases

  url "https://github.com/fresnelworks/VeilDesk/releases/download/v#{version}/VeilDesk-#{version}-arm64.dmg"
  name "VeilDesk"
  desc "Zero-network reversible document, PDF & screenshot redaction workbench"
  homepage "https://veildesk.app"

  livecheck do
    url "https://veildesk.app/appcast.json"
    strategy :json do |json|
      json["version"]
    end
  end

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
