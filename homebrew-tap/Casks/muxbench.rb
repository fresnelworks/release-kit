cask "muxbench" do
  version "0.6.0"
  sha256 :no_check # Updated automatically by release-kit on tagged releases

  url "https://releases.muxbench.app/v#{version}/MuxBench-#{version}-arm64.dmg"
  name "MuxBench"
  desc "Native macOS hardware telemetry workbench for UART, BLE, CAN/DBC, Modbus, and FFT"
  homepage "https://muxbench.app"

  livecheck do
    url "https://muxbench.app/appcast.json"
    strategy :json do |json|
      json["version"]
    end
  end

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
