cask "muxbench" do
  version "0.6.1"
  sha256 "03020692a252bb668f271772a14ad49170f477693418fdcf8508b1d403110b5d"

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
