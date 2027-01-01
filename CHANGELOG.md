# Changelog

## 0.4.0

- `quick` 與 `quick --compare` 分列 Ethernet 連線速率、USB 協商速率和選用的網際網路吞吐量。USB 較慢時，提示檢查 USB 線、連接埠與集線器。
- `quick --json` 保留 `wiredSpeed`，新增 `ethernetMbps` 與 `usb`。量測途中更換 USB 網卡或已知速率改變時，結果標為不可用。測速程式若回報另一個介面，不採用該筆吞吐量。
- `network-diagnose` 會分開解讀兩段連線與測速結果，無須額外執行測速。

## 0.3.0

- `check --json`：把 `check` 的量測值與判讀印成一份 JSON，給其他程式讀。
- 走 VPN 時，`quick` 不再把 VPN 的另一端當成這裡的路由器；它會說明分不出問題在哪一段。
- 外網完全不回 ping 時，不再說成掉包或上游問題，改看新連線有沒有通。
- DNS 不通時，`check` 不會再卡住。
- 公證紀錄還查不到時，啟動腳本會說明原因，並請你過幾分鐘再試；以前只說「沒有通過簽章或公證檢查」。
- `make release-notarize` 會等公證紀錄生效，不再一送完就判定失敗。

## 0.2.0

第一個可以當 Claude Code plugin 安裝的版本。

- 新增 plugin：skill `network-diagnose`。跟 Claude 說「網路很慢」「測一下網速」「有線比較快嗎」就會用到。第一次使用會下載已簽章、公證的量測程式，不必裝 Swift。
- 新增 `quick`：先說量的是有線、Wi-Fi 還是 VPN，約半分鐘量完 ping、新的 TCP 連線與這台 Mac 的流量。`--interface` 指定介面，`--compare` 把有線與 Wi-Fi 並排，`--speed` 測網速，`--json` 輸出給其他程式讀。
- 新增 `scan`：列出附近 Wi-Fi 的訊號，不連線、不顯示名稱。
- `NetworkDiagnosis` 可以當函式庫引用。

## 0.1.0

`check` 與 `throughput`，自己編譯使用，沒有發布。
