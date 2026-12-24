cask "aria2flow" do
  version "0.1.0"
  sha256 :no_check # Updated automatically by release-kit on tagged releases

  url "https://github.com/fresnelworks/Aria2Flow/releases/download/v#{version}/Aria2Flow-#{version}-universal.dmg"
  name "Aria2Flow"
  desc "Modern native macOS client for local and remote HTTPS/WSS aria2 servers"
  homepage "https://fresnelworks.com/aria2flow"

  livecheck do
    url "https://fresnelworks.com/aria2flow/appcast.json"
    strategy :json do |json|
      json["version"]
    end
  end

  depends_on macos: ">= :sonoma"

  app "Aria2Flow.app"

  zap trash: [
    "~/Library/Application Support/Aria2Flow",
    "~/Library/Caches/com.fresnelworks.aria2flow",
    "~/Library/Preferences/com.fresnelworks.aria2flow.plist",
    "~/Library/Saved Application State/com.fresnelworks.aria2flow.savedState",
  ]
end
