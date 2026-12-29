cask "muxbench" do
  version "0.6.1"
  sha256 "1e459d6699efad32148d8387c9c9fc9f74636669a17bcdd3e1b06649378f70e4"

  url "https://downloads.fresnelworks.com/muxbench/MuxBench-#{version}-arm64.dmg"
  name "MuxBench"
  desc "Native macOS hardware telemetry workbench for UART, BLE, CAN/DBC, Modbus, and FFT"
  homepage "https://fresnelworks.com/muxbench"

  livecheck do
    url "https://fresnelworks.com/muxbench/appcast.json"
    strategy :json do |json|
      json["version"]
    end
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "MuxBench.app"

  zap trash: [
    "~/Library/Application Support/MuxBench",
    "~/Library/Caches/com.fresnelworks.muxbench",
    "~/Library/Preferences/com.fresnelworks.muxbench.plist",
    "~/Library/Saved Application State/com.fresnelworks.muxbench.savedState",
  ]
end
