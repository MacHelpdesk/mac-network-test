# USB 網卡驗收（#37）

## 先跑離線回歸

在專案根目錄使用支援函式名稱含空白的 Swift 工具鏈，例如 Swift 6.2。首次建置可能需要下載 Package.resolved 鎖定的相依套件。已備妥相依套件時，以下 USB 測試只用合成資料，不執行 ping、TCP、networkQuality 或外部命令。

```bash
swift build
swift test --filter USB
.build/debug/mac-network-test version
```

版本應為 `0.4.0`。發布前用本機編譯的程式驗收，外掛啟動器會尋找同版的已簽章發行檔。

## 在 Mac 上核對同一個介面

先看路由，再查 Ethernet 與 USB。路由查詢只讀本機路由表。若是 VPN 或不確定是否能繞過 VPN，**只驗收預設路徑**，不要指定實體介面或用 `--compare`。以下沒有壓力測試。`quick` 仍會送出少量 ping 與 TCP 連線，結果留在終端機。

```bash
tool=.build/debug/mac-network-test
/sbin/route -n get 1.1.1.1 | awk '/interface:/{print $2}'
"$tool" quick --json
"$tool" quick
```

預設路徑是通道時，`kind` 應為 `tunnel`，沒有 `wiredSpeed`、`ethernetMbps`、`usb` 或 USB 建議。預設路徑是 Wi-Fi 時也沒有這些有線欄位。文字輸出可能有 Wi-Fi 名稱，JSON 可能有程式名稱，請勿直接分享原始結果。

以下範例只用於允許直接量實體介面的環境。把 `en15` 換成目標網卡的 BSD 名稱。以同一張網卡、同一個連接埠和同一段時間對照結果。

```bash
nic=en15
/sbin/ifconfig "$nic" | awk '/media:|status:/'
/usr/sbin/system_profiler SPUSBHostDataType
"$tool" quick --interface "$nic"
"$tool" quick --interface "$nic" --json
```

- 用 `ifconfig` 的作用中媒體（通常在括號內）核對 Ethernet。`1000baseT` 應顯示 `1000 Mbps`，保留有讀到的雙工資訊。
- 在系統資訊的 USB 樹查**網卡本身**的 Link Speed。若系統沒有 `SPUSBHostDataType`，改看「系統資訊 → USB」或用下方的本機 IORegistry 指令。不要採用父層集線器、連接埠標稱規格或同名的另一台裝置。這些系統輸出可能含序號與位址，僅在本機比對。
- 只有接了兩條可用線路、且可以直接走實體介面時，另跑 `"$tool" quick --compare` 與 `"$tool" quick --compare --json`。每一欄都要對到自己的介面，`interfaceInUse` 仍是系統選用的路徑。
- 遇到同型網卡，可在兩次量測**之間**一次只接一張，核對各自的 BSD 名稱及速率，再同時接上做對照。重新插拔後重新核對名稱。若無法獨立確認裝置，記為待驗，不以名稱猜測。

```bash
/usr/sbin/ioreg -p IOService -r -c IOUSBHostDevice -l -w 0 |
  grep -E '(<class (IOUSBHostDevice|IOEthernetInterface|IOUserNetworkEthernet)|"BSD Name" = |"UsbLinkSpeed" = |"bDeviceClass" = )'
```

從 `"BSD Name" = "en15"` 所在節點沿縮排回到最近的 USB 裝置，讀**該節點**的 `UsbLinkSpeed`（bit/s）。重複子樹只算一次。若過濾後看不出父子關係，請在本機用 IORegistryExplorer 的 IOService 樹確認。程式只讀直接屬性，不讀完整樹狀輸出。若驅動未公開唯一的裝置路徑或可辨識的速率，應回報未知。`USBSpeed`、`Device Speed` 和 `bcdUSB` 都不當作 bit/s 使用。

## 驗收表

下表的數字是合成範例。除刻意驗證連線變動外，先確認每筆的 `usable` 為 `true`，未要求測速時 `speed.status` 必須是 `notAsked`，不應有 `downMbps` 或 `upMbps`。網卡的流量計數不代表測速結果。

| 情境 | 驗收重點 |
|---|---|
| Ethernet 1000，網卡 USB 480，hub 5000 | `ethernetMbps=1000`，`usb.negotiatedMbps=480`，`slowerThanEthernet=true`，文字提醒檢查 USB 線、連接埠、hub |
| Ethernet 1000，USB 10000 | `slowerThanEthernet=false`，不警告，不保證實測能達到 1000 |
| 兩端相等 | `slowerThanEthernet=false` |
| 網卡速率缺少，hub 有值 | `usb.status=unknownSpeed`，不帶速率或比較結果 |
| 介面重複、路徑不明或讀取失敗 | `usb.status=unresolved`，不比較，不推定是 USB 網卡 |
| Ethernet 讀不到，USB 可讀 | 保留 USB 速率，省略 Ethernet 數值和比較結果 |
| 原生 PCIe 或 Thunderbolt 網卡 | 找到相應非 USB 路徑時省略 `usb`。若擴充座內是 USB 網卡，仍以該 USB 裝置為準 |
| 同一 BSD 名稱與閘道，量測前後的 USB 裝置 ID 或已知協商速率不同 | `sameNetworkAtEnd=changed`、`usable=false`、結束碼 1。比較模式停止，無結論 |

實測吞吐量的欄位由離線測試餵入固定的 networkQuality JSON 驗收。實際的負載測速不在本流程內。若有先前取得的報告，僅在 `speed.status=measured` 且報告可用時才引用 `speed.downMbps` 與 `speed.upMbps`。

## 解讀限制

USB 協商速率低於 Ethernet 時，USB 這段會限制能達到的上限。協定開銷、共享集線器、伺服器和時段也會影響實測。#37 的舊線沒有 USB 讀值，換線前後的時段也不同。無法由約 320 Mbps 推回舊線當時的 USB 速率，也無法由後續約 874 Mbps 的下載結果證明線材是原因。要比較線材，固定介面、連接埠、hub 與網路環境，交替更換單一變項，逐次記錄兩端的協商速率。
