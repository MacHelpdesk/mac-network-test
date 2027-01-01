# Mac Network Test — Mac 網路瓶頸診斷

> 狀態：可以當 Claude Code plugin 安裝，也可以自己編譯。 `check` 涵蓋步驟 1、2、5、6、8，`throughput` 涵蓋步驟 3、4，`scan` 列出附近的 Wi-Fi 網路，`quick` 先說量的是有線還是 Wi-Fi 再快速檢查，也能把兩者並排比較。
> Status: install it as a Claude Code plugin or build it yourself; `check` covers steps 1, 2, 5, 6 and 8, `throughput` covers steps 3 and 4, `scan` lists nearby Wi-Fi networks, and `quick` says whether it measures a wired link or Wi-Fi before a fast check, and can compare the two side by side.

---

## 中文

有線與 Wi-Fi 都能量。在旅館、會場、共用空間連上網路，覺得「怪怪的慢」時，用這套方法回答三個問題：

1. 慢在哪一段：Wi-Fi 或網路線、本地閘道，還是上游線路？
2. 是被限速，還是被塞住？
3. 對要做的事（瀏覽、大檔下載、視訊、VPN）有什麼影響？

這個工具屬於 [MacHelpdesk](https://github.com/MacHelpdesk/mac-helpdesk) 系列。

### 在 Claude Code 裡使用

```bash
/plugin marketplace add MacHelpdesk/mac-helpdesk
/plugin install mac-network-test@mac-helpdesk
```

裝好之後直接說「網路很慢」「測一下網速」「有線比較快嗎」，Claude 就會去量，並說明慢在哪一段。它只量測，不改任何設定。測網速每次約用掉 1 GB，所以你沒有說要測時，它會先問。

第一次使用會從這個 repo 的 [Releases](https://github.com/MacHelpdesk/mac-network-test/releases) 下載量測程式，確認簽章與公證後放在 `~/.local/libexec/mac-network-test/`。不必裝 Swift。移除 plugin 之後，這個資料夾可以自己刪掉。

### 自己編譯

需要 macOS 14 以上與 Swift 6 工具鏈（Xcode 16 以上）。

```bash
git clone https://github.com/MacHelpdesk/mac-network-test.git
cd mac-network-test
swift build -c release
.build/release/mac-network-test check
.build/release/mac-network-test throughput
.build/release/mac-network-test scan
.build/release/mac-network-test quick
.build/release/mac-network-test quick --compare
```

`check` 約一分鐘（網路很差時探測重試會再久一點），依序跑步驟 1（Wi-Fi 連線）、6（本機背景流量）、2（分層 ping）、5（MTU）、8（IPv6），每一步印出量測值與判讀。輸出不含 SSID、BSSID、閘道 IP 與本機位址。

`check --json` 改印一份 JSON：`kind` 是量到的那條連線的種類，`trafficBeforePings` 與 `trafficDuringPings` 的 `busy` 是這台 Mac 自己的流量算不算大，`pingVerdict` 是第 2 步的判讀，`mtu.verdict` 是 `noBlackHole`、`blackHole`、`undetermined`，`ipv6.status` 是 `none`、`broken`、`working`。沒有量到的值不會出現；走 VPN 時沒有 `pingVerdict` 與 `mtu`，而 `gatewayPing`（以及 `quick` 裡名稱是 gateway 的連線）量到的是 VPN 的另一端，不是這裡的路由器。

`throughput` 約 2–3 分鐘，跑步驟 3 與 4。它會塞滿線路，在快的網路上會用掉數百 MB，不要在計費的連線（例如手機熱點）上跑。測速期間不 ping，也不印測速伺服器的名稱（名稱帶有地區代碼）。

`scan` 幾秒鐘，不連上任何網路，列出附近每個 Wi-Fi 網路的訊號、雜訊、通道與頻段，由強到弱。它不讀、也不顯示網路名稱與 BSSID，不寫任何檔案（原因見〈比較網路〉）。

`quick` 約半分鐘。先說量的是哪一個介面、哪一種：有線（附連線速率與雙工，例如 1000 Mbps 全雙工）、Wi-Fi（附名稱與訊號）、VPN 通道或其他。流量不走 Wi-Fi 時，連著的 Wi-Fi 另外列一行，註明不是這次量的。接著同時量閘道與外網的 ping（各 50 次）、對本機／閘道／外網的新 TCP 連線（各 20 次）、這個介面的流量與用量最多的程式。量完再確認一次介面、閘道與 Wi-Fi 名稱（量有線時不看名稱），換了網路就提醒這次結果不能用，結束碼 1。走 VPN 時，底下連著的有線或 Wi-Fi 有變動也算換了網路。

- `--interface en0`：改量指定的介面。閘道、ping、TCP 與測速都綁在那個介面上。不指定時由 macOS 決定，以實際連到 `1.1.1.1` 的那條為準；VPN 接管這條路時量到的就是 VPN。指定實體介面會繞過 VPN。
- `--compare`：連著的有線與 Wi-Fi 依序各量一次，最後並排列出（步驟 7），約一分鐘。結論同時看 ping 與 TCP，並說明兩邊的閘道是不是不同。兩邊是先後量的，只有一邊有問題時再跑一次，確認不是剛好那一刻。
- `--speed`：每個介面再單獨跑一次 `networkQuality -c -s`，多約半分鐘，在快的網路上每次用掉 1 GB 左右；計費的連線、macOS 沒說是不是計費，或中途換了網路時會跳過。

- `--json`：改印一份 JSON 給別的程式讀，可以和上面的選項一起用。不含網路名稱、閘道位址與本機位址；含用量最多的程式名稱。

JSON 的主要欄位：`interfaceInUse` 是現在上網走的介面，用 `--compare` 時靠它分辨哪一條才是正在用的；`usable` 是 `false` 時（例如中途換了網路，結束碼 1）不要採用；`links` 每條連線一筆，`kind` 是 `wired`、`wiFi`、`tunnel`、`other`；`trouble` 是 `none`、`onLink`（閘道之前）、`pastGateway`（閘道之後）、`unplaced`（分不清在哪），判斷不了時沒有這一欄；`speed.status` 是 `notAsked`、`measured`、`skipped`、`failed`。沒有量到的值不會出現，不會寫成 0。刪除或改名欄位時，`schema` 的數字會變。

有線介面的 `wiredSpeed` 保留速率和雙工，`ethernetMbps` 是 Ethernet 的數值。USB 網卡另列 `usb.negotiatedMbps`。只有兩者都讀到，才有 `usb.slowerThanEthernet`。若為 `true`，檢查 USB 線、連接埠與集線器。`usb.status` 可為 `negotiated`、`unknownSpeed`（找到裝置但速率不明）、`unresolved`（無法確認對應）。已確認的非 USB 網卡及 VPN、Wi-Fi 不帶 `usb`。網際網路實測吞吐量只看 `speed.status` 為 `measured` 時的 `speed.downMbps` 與 `speed.upMbps`。查看連線速率不需要加 `--speed`。詳見[低流量真機驗收](docs/usb-link-acceptance.md)。

**文字輸出會在終端機印出網路名稱、網路卡名稱與程式名稱**，不寫檔，貼給別人之前先拿掉。

TCP 的判準：外網連線失敗超過 2% 算異常，再看從哪裡開始失敗——連本機自己都失敗 → 這台 Mac 太忙或有過濾；閘道也失敗 → 這條連線（Wi-Fi 或網路線）或本地網路；閘道正常 → 閘道的轉送或之後。路由器常有不回應的埠，所以閘道以回應最多的那個埠為準；測的埠全都不回應時，分不出是哪一段。

### 診斷步驟

| 步驟 | 量什麼 | 怎麼判讀 |
|------|--------|----------|
| 1. Wi-Fi 連線 | 訊號、雜訊、連線速率 | 訊號強於 -67 dBm、連線速率遠高於實測頻寬 → 瓶頸不在 Wi-Fi |
| 2. 分層 ping | 閘道、外網各 30–50 次 | 掉包或排隊延遲從哪一跳開始，問題就在那一跳。排隊延遲是平均延遲減最低延遲，超過 20 ms 或掉包超過 2% 算異常。閘道與外網都異常 → 本地網路擁擠；只有閘道異常 → 路由器壓低回應 ping 的優先順序（見量測陷阱）；只有外網異常 → 問題在閘道之後；閘道完全不回 ping、外網異常 → 第一跳量不到，問題可能在本地連線、閘道或上游，單靠 ping 分不出來；外網完全不回 ping → 這個網路可能擋掉 ping，路徑量不到，不判斷問題在哪一跳；流量走 VPN 等通道（`utun`、`ipsec`、`ppp` 介面）→ 閘道是通道的另一端，不是本地路由器，不判斷問題在哪一跳，要診斷本地網路，先中斷 VPN 再跑 |
| 3. 上下行同時跑 vs 分開跑 | `networkQuality` 與 `networkQuality -s` | Wi-Fi 同一時間只能往一個方向傳：同時跑時兩個方向互相分掉頻寬 → Wi-Fi 是瓶頸；互不影響 → 瓶頸在後面的有線段。`throughput` 的判準：兩個方向各算「同時跑／分開跑」的速度比再相加，不超過 1.3 → 一次只能傳一個方向；至少 1.7 → 互不影響；介於兩者之間 → 分不出來，重量一次 |
| 4. 連線數對照 | 1、4、8 條連線的每秒下載速度 | 每條連線卡在同一個值、隨連線數成倍增加、曲線是平的 → 每條連線限速；單條連線忽高忽低、慢慢爬升 → 被掉包拖慢；連線數增加總速度也不變、曲線平、波動很小 → 整台裝置或整條線路有固定上限（被限速，或線路容量就這麼小）。`throughput` 的判準（cv 是每秒速度的標準差除以平均，第 1 秒是暖身、不計）：8 條對 1 條不超過 1.3 倍、8 條的 cv 不超過 0.15 → 固定上限；至少 3 倍、單條的 cv 不超過 0.15 → 每條連線限速；至少 1.5 倍、單條的 cv 超過 0.3 → 被掉包拖慢；其餘 → 分不出來，多半是壅塞，換時段重量 |
| 5. MTU | 不分段 ping，從 1472 bytes 往下找到第一個通的，再逐步縮小範圍到精確值 | 大封包無聲消失 → MTU 黑洞。TCP 通常不受影響，VPN 與視訊（UDP）會卡 |
| 6. 本機背景流量 | 網路介面的流量計數 | 排除是這台 Mac 自己在同步或備份 |
| 7. 有線對照 | 接上網路線，跑 `quick --compare`；要測連線數就把步驟 2–4 再跑一次 | 有線的掉包與延遲明顯改善 → 問題有一部分在 Wi-Fi 那一段；有線一樣慢 → 問題在閘道之後。先比對兩邊的閘道與上游路由：不同的話可能是兩條不同的線路，改善不一定來自避開了 Wi-Fi |
| 8. IPv6 | 所有介面有沒有 global IPv6 位址、連 IPv6 位址字面能不能完成握手、系統先解析出哪一種位址 | 沒有 IPv6 → 晚間 IPv4 壅塞時沒有替代路徑；有位址卻連不上 → 壞掉的 IPv6，系統先試 IPv4 時一般程式不受影響，先試 IPv6 時連線可能先卡住再退回 IPv4；連得上 → 多一條路徑可用 |

### 限速還是壅塞

單次量測常常分不出「每台裝置被限速」和「共用線路晚上塞住」，兩者都會讓速度卡在某個值。分辨方法：

- 換時段重量：清晨明顯變快、晚上變慢且波動大 → 壅塞；不論何時都是同一條平線 → 限速。
- 同一時間用手機熱點對照，確認問題不在這台 Mac。

### 量測陷阱

- ping 不能和測速同時跑：那樣量到的是滿載延遲，不是閒置延遲。
- `networkQuality` 預設上下行同時跑；要分開看，加 `-s`。
- Cloudflare 測速端點（`speed.cloudflare.com/__down`）單次超過 25 MB 會回 403。
- `networksetup -getMTU` 顯示的可能只是執行期的值，不代表有寫進設定。
- ping 閘道沒回或特別慢，不一定是問題：路由器常會壓低回應自己 ping 的優先順序。往外網的封包也要穿過閘道，若它們不掉包也不慢，閘道的轉送就沒有問題。
- 閘道一個 ping 都不回（多半是擋掉 ping，也可能是掉包或故障），第一跳就量不到；這時外網再有掉包或延遲，原因可能在本地連線、閘道或上游任何一處，不能直接歸給其中之一。
- 外網一個 ping 都不回，不代表路徑有問題：旅館、辦公室、要登入的網路常會擋掉 ping。這時不管閘道的量測值如何，都不能說問題在上游或在本地。
- `curl -6 <主機名>` 成功不代表 IPv6 通：沒有 IPv6 連線時，系統可能把位址映射成 IPv4（`::ffff:a.b.c.d`），連線其實走 IPv4。要測 IPv6，連 IPv6 位址字面，並確認對方位址不是 IPv4-mapped。
- IPv4 與 IPv6 可以走不同的介面（例如開著 VPN 時），只看 IPv4 預設路由那張介面，會漏看別張介面上的 IPv6。

### 比較網路（給其他工具用的函式庫）

`NetworkDiagnosis` 也是 library product，給切換 Wi-Fi 的工具（#7）呼叫，用來比較幾個網路哪個最順、哪個最快：

- `NetworkProbe.measure`：量目前在用的網路一次，ping `1.1.1.1` 20 次（掉包）＋ `networkQuality -c` 一次（閒置延遲、responsiveness、上下行速度、走哪張介面）。計費網路只 ping。介面是 `utun…` 時標成經過 VPN 通道：量到的是 VPN，不是 Wi-Fi。
- `MeteredWiFi.current`：讀限定 Wi-Fi 的路徑判斷是不是計費網路（手機熱點、低數據模式）；讀不到就當成計費。
- `NetworkRanking`：「最順」（掉包超過 2% 的排最後，其餘依 responsiveness）與「最快」（依下載速度）兩個排名，分開列。

這個 repo 不比較多個 Wi-Fi 網路（`quick --compare` 只量已經同時連著的有線與 Wi-Fi）、不切換 Wi-Fi，也不處理其他網路的名稱（`quick` 只讀目前連著的這一個），這些在 #7 的工具裡。

已實測（macOS 27.3，2026-12-06／07）：

- 網路名稱（CoreWLAN，也就是 `scan` 用的介面）：只有用 Developer ID 簽章、帶 `com.apple.security.personal-information.location` entitlement 的 `.app` 自己執行時，系統才會詢問並給出名稱。命令列執行檔（直接執行，或由已授權的 app 啟動）、沒有 entitlement 的 app，系統都不詢問、不登記，名稱一律讀不到。所以 `scan` 不顯示名稱。
- 目前連著的網路名稱（macOS 27.4，2026-12-29）：沒有位置授權的命令列執行檔，從 `system_profiler SPAirPortDataType -json` 讀得到，`ipconfig getsummary` 讀到的則是遮掉的。`quick` 用前者。
- `quick --speed`（macOS 27.4，一般 Wi-Fi）：55 秒跑完，前後名稱相同，結束碼 0。
- `quick` 量有線、`--interface` 與 `--compare`（macOS 27.4，2026-12-31，USB 網路卡 1000 Mbps 全雙工與 Wi-Fi 同時連著）：分得出兩者，各用自己的閘道；同一條有線指定與不指定介面，結果相同。`--compare` 跑三次（兩次加 `--speed`），其中兩次有一邊短暫掉包 12–14%，之後重量就恢復，所以只有一邊有問題時要再跑一次。
- `networkQuality` 有時不到一秒就以錯誤碼 1003 結束，緊接著重跑就正常（macOS 27.4，Wi-Fi，遇到兩次，原因沒有查出來）。`quick --speed` 會自動再試一次；重試的程式只有單元測試，之後實跑時沒有再遇到。
- 計費網路：手機熱點、流量走 VPN 時，預設路徑回報不是計費，限定 Wi-Fi 的路徑回報是計費；一般 Wi-Fi 的 Wi-Fi 路徑回報不是計費。
- `NetworkProbe` 量一個網路：在經 VPN 的手機熱點上量到 50 秒。
- `scan`：列出附近網路、結束碼 0、沒有寫檔。

未驗證：

- `MeteredWiFi.current` 本身在「手機熱點＋VPN」上回報計費（熱點那次是用同樣讀法的測試程式量的）。
- `scan` 在沒有 Wi-Fi 介面的 Mac 上的錯誤訊息與結束碼。
- `quick` 在這些情況的實跑：中途換網路、計費的連線跳過測速、流量走 VPN（包括只改部分路由的 VPN，與底下換線）、macOS 把名稱遮掉、有線不是 1000 Mbps 全雙工。前後比對、介面種類、速率與雙工的讀法、遮掉的判斷只有單元測試。
- 授權過的 app 重新編譯後又被詢問一次，是簽章雜湊還是 app 路徑造成的。

### 隱私

診斷輸出會透露位置：BSSID 在公開的 Wi-Fi 資料庫裡查得到接近確切的地點，SSID、路由器名稱、閘道 IP、ISP 路由也能拼出使用者在哪裡。工具的輸出預設會遮掉這些欄位，只有 `quick` 會在終端機印出目前網路的名稱；分享結果前請再看一次。

這個 repo 是公開的，只放診斷方法與工具。工具只把結果印在畫面上，不寫檔；要保存自己的量測紀錄，請自己存到 `~/.config/mac-network-test/`，不要放進這個 repo。

---

## English

When a hotel, venue, or co-working network feels slow, this method answers three questions:

1. Where is the bottleneck: Wi-Fi, the local gateway, or the upstream line?
2. Is the network throttled, or congested?
3. What does that mean for browsing, large downloads, video calls, and VPN?

This tool is part of the [MacHelpdesk](https://github.com/MacHelpdesk/mac-helpdesk) series.

### In Claude Code

```bash
/plugin marketplace add MacHelpdesk/mac-helpdesk
/plugin install mac-network-test@mac-helpdesk
```

Then say that the network is slow, ask for a speed test, or ask whether the cable is faster. Claude measures and says which part is slow. It only measures and changes no setting; a speed test uses about 1 GB, so it asks first unless you asked for one.

On first use it downloads the program from this repository's [Releases](https://github.com/MacHelpdesk/mac-network-test/releases), checks its signature and notarization, and keeps it in `~/.local/libexec/mac-network-test/`. No Swift toolchain is needed. After removing the plugin you can delete that folder.

### Building it yourself

Requires macOS 14 or later and a Swift 6 toolchain (Xcode 16 or later).

```bash
git clone https://github.com/MacHelpdesk/mac-network-test.git
cd mac-network-test
swift build -c release
.build/release/mac-network-test check
.build/release/mac-network-test throughput
.build/release/mac-network-test scan
.build/release/mac-network-test quick
.build/release/mac-network-test quick --compare
```

`check` takes about a minute (a little longer on a very lossy network, where probes are retried) and runs steps 1 (Wi-Fi link), 6 (this Mac's own traffic), 2 (hop-by-hop ping), 5 (MTU) and 8 (IPv6), printing each measurement with its reading. The output contains no SSID, BSSID, gateway IP or address of this Mac.

`check --json` prints one JSON document instead. `kind` is the kind of the link that was measured; `busy` in `trafficBeforePings` and `trafficDuringPings` says whether this Mac's own traffic was heavy; `pingVerdict` is the reading of step 2; `mtu.verdict` is `noBlackHole`, `blackHole` or `undetermined`; `ipv6.status` is `none`, `broken` or `working`. A value that was not measured is absent. Over a VPN `pingVerdict` and `mtu` are absent, and `gatewayPing` (like the gateway connections of `quick`) describes the far end of the VPN, not the local router.

`throughput` takes two to three minutes and runs steps 3 and 4. It fills the connection and can use several hundred MB on a fast network, so avoid metered links such as a phone hotspot. It sends no pings while measuring and does not print the test server's name, which carries a region code.

`scan` takes a few seconds and joins nothing: it lists each nearby Wi-Fi network's signal, noise, channel and band, strongest first. It does not read or show network names or BSSIDs and writes no file (see Comparing networks for why).

`quick` takes about half a minute. It first says which interface it measures and what kind it is: wired (with link speed and duplex, such as 1000 Mbps full duplex), Wi-Fi (with its name and signal), a VPN tunnel, or something else. When traffic does not use the Wi-Fi, a connected Wi-Fi gets a line of its own saying it is not what is measured. Then it measures side by side: pings to the gateway and the internet (50 each), new TCP connections to this Mac, the gateway and the internet (20 each), the traffic of that interface and the programs using most of it. At the end it checks the interface, the gateway and the Wi-Fi name again (no name for a wired link); if the network changed, it says not to use the results and exits 1. Through a VPN, a change among the wired and Wi-Fi links underneath counts too.

- `--interface en0` measures that interface instead. The gateway, pings, TCP connections and speed test are all bound to it. Without it macOS picks the way, and the link that really leads to `1.1.1.1` is the one reported, which is the VPN when it carries that traffic. Naming a physical interface goes around the VPN.
- `--compare` measures each connected wired and Wi-Fi link in turn and prints them side by side (step 7), in about a minute. Its conclusion uses both pings and TCP connections and says when the two links have different gateways. They are measured one after the other, so when only one has trouble, run it again to see whether it was a passing moment.
- `--speed` adds one `networkQuality -c -s` per link, run alone, for about half a minute more each; it can use around 1 GB per run on a fast network and is skipped on metered links, when macOS does not say, and when the network changed meanwhile.

- `--json` prints one JSON document for other programs instead; it combines with the options above. It holds no network name, no gateway address and no address of this Mac, but it does hold the names of the programs using most traffic.

Main fields of the JSON: `interfaceInUse` is the interface that internet traffic takes now, which tells the link in use from the other one with `--compare`. Do not use the results when `usable` is `false` (for example when the network changed; exit 1). `links` has one entry per link; `kind` is `wired`, `wiFi`, `tunnel` or `other`. `trouble` is `none`, `onLink` (before the gateway), `pastGateway` or `unplaced` (cannot be placed), and is absent when it could not be judged. `speed.status` is `notAsked`, `measured`, `skipped` or `failed`. A value that was not measured is absent, never 0. The number in `schema` changes when a field is removed or renamed.

For wired interfaces, `wiredSpeed` retains speed and duplex and `ethernetMbps` gives the numeric Ethernet rate. USB adapters also report `usb.negotiatedMbps`. When both rates are known, `usb.slowerThanEthernet` indicates whether to check the USB cable, port or hub. The USB status is `negotiated`, `unknownSpeed` (device found, rate unavailable) or `unresolved` (mapping uncertain). Confirmed non-USB adapters, Wi-Fi and tunnels omit `usb`. Only `speed.status == "measured"` supplies measured internet throughput in `speed.downMbps` and `speed.upMbps`. Reading the two link rates does not require `--speed`. See [low-traffic verification](docs/usb-link-acceptance.md).

**The text output prints the network's name, the adapter's name and program names in the terminal**; it writes no file, so remove them before sharing the output.

How TCP is read: more than 2% of internet connections failing counts as trouble, and the first place that fails locates it. Connections inside this Mac fail: the Mac is overloaded or filtering. The gateway fails too: this link (Wi-Fi or the cable) or the local network. The gateway is fine: its forwarding, or past it. Routers often leave ports silent, so the gateway is judged by the port that answers most; if no tested port answers, the parts cannot be told apart.

### Steps

| Step | Measures | How to read it |
|------|----------|----------------|
| 1. Wi-Fi link | Signal, noise, link rate | Signal stronger than -67 dBm and a link rate far above measured throughput → Wi-Fi is not the bottleneck |
| 2. Hop-by-hop ping | 30–50 pings each to the gateway and the internet | Loss or queueing delay starts at the hop where the problem is. Queueing delay is the average minus the minimum round trip; over 20 ms, or loss over 2%, counts as degraded. Both hops degraded → the local network is congested; only the gateway → the router deprioritizes pings to itself (see the traps below); only the internet hop → the problem is past the gateway; gateway answers no pings and the internet hop is degraded → the first hop is unmeasured, so the cause could be the local link, the gateway, or upstream, and ping alone cannot tell; internet host answers no pings → this network may be blocking them, so the path is unmeasured and no hop is blamed; traffic goes through a tunnel such as a VPN (a `utun`, `ipsec` or `ppp` interface) → the gateway is the far end of the tunnel, not the local router, so no hop is blamed: disconnect the VPN and rerun to judge the local network |
| 3. Concurrent vs sequential up/down | `networkQuality` and `networkQuality -s` | Wi-Fi transmits in one direction at a time: if the two directions split capacity when run together, Wi-Fi is the bottleneck; if they don't, the bottleneck is on the wired side. `throughput` sums each direction's together/apart speed ratio: at most 1.3 → one direction at a time; at least 1.7 → independent; in between → cannot tell, measure again |
| 4. Stream scaling | Per-second download rate with 1, 4, and 8 streams | Each stream pinned at the same rate, total scaling with stream count, flat curve → per-connection throttling; a single stream that ramps and collapses → loss-limited TCP; adding streams leaves the total unchanged, with a flat, steady curve → a fixed ceiling for the whole device or line (a configured cap, or the line's capacity). `throughput` uses these thresholds (cv is the per-second rate's standard deviation over its mean; the first second is warm-up and is dropped): 8 streams at most 1.3× one stream with an 8-stream cv of at most 0.15 → fixed ceiling; at least 3× with a single-stream cv of at most 0.15 → per-connection cap; at least 1.5× with a single-stream cv above 0.3 → loss-limited; anything else → no clear shape, usually congestion, so measure again at another hour |
| 5. MTU | Don't-fragment pings from 1472 bytes down to the first that passes, then narrowed to the exact size | Large packets silently dropped → MTU black hole. TCP usually survives; VPN and video (UDP) stall |
| 6. Local background traffic | Interface byte counters | Rules out this Mac syncing or backing up |
| 7. Wired comparison | Plug in Ethernet and run `quick --compare`; to test connection counts, rerun steps 2–4 | Loss and latency clearly improve on wired → part of the problem is the Wi-Fi hop; wired is just as slow → the problem is past the gateway. Compare the gateway and upstream route first: if they differ, the two may be separate lines, and the improvement need not come from leaving Wi-Fi |
| 8. IPv6 | Whether any interface has a global IPv6 address, whether a handshake to a literal IPv6 address completes, and which address family the system resolves first | No IPv6 → no alternative path when IPv4 is congested in the evening; an address that does not connect → broken IPv6: harmless to ordinary apps when the system tries IPv4 first, but connections may stall before falling back when it tries IPv6 first; connects → a second path is available |

### Throttled or congested

One measurement often cannot separate a per-device cap from a shared line congested in the evening; both pin throughput at some ceiling. To tell them apart:

- Re-measure at another time: much faster early in the morning, slower and noisier at night → congestion; the same flat line at any hour → a cap.
- Compare against a phone hotspot at the same moment to rule out this Mac.

### Measurement traps

- Never ping while a throughput test is running: you measure loaded latency, not idle latency.
- `networkQuality` runs uplink and downlink concurrently by default; use `-s` to separate them.
- Cloudflare's speed endpoint (`speed.cloudflare.com/__down`) returns 403 above 25 MB per request.
- `networksetup -getMTU` may show a runtime value that was never written to the configuration.
- Unanswered or slow pings to the gateway are not necessarily a problem: routers often deprioritize replies to pings addressed to themselves. Internet pings cross the gateway too; if they are neither lossy nor slow, its forwarding is fine.
- A gateway that answers no pings at all (usually blocking them, possibly losing them or failing) leaves the first hop unmeasured. If the internet hop is then lossy or slow, the cause could be anywhere from the local link to upstream; do not pin it on one of them.
- An internet host that answers no pings at all does not mean the path is bad: hotel, office and sign-in networks often block ping. Whatever the gateway readings are, do not blame upstream or the local network.
- `curl -6 <hostname>` succeeding does not mean IPv6 works: without IPv6 connectivity the system may map the address onto IPv4 (`::ffff:a.b.c.d`), and the connection actually uses IPv4. To test IPv6, connect to a literal IPv6 address and check that the peer address is not IPv4-mapped.
- IPv4 and IPv6 can leave through different interfaces (for example with a VPN on); looking only at the IPv4 default route's interface misses IPv6 on another one.

### Comparing networks (library)

`NetworkDiagnosis` is also a library product, for the tool that switches Wi-Fi (#7) to compare which network is smoothest and which is fastest:

- `NetworkProbe.measure` measures the network in use once: 20 pings to `1.1.1.1` (loss) and one `networkQuality -c` (idle latency, responsiveness, download and upload, and the interface used). A metered network gets pings only. A `utun…` interface is flagged as a VPN tunnel: the measurement describes the VPN, not the Wi-Fi.
- `MeteredWiFi.current` reads the Wi-Fi-restricted path to tell whether the network is metered (phone hotspot, Low Data Mode); if it cannot be read, it counts as metered.
- `NetworkRanking` gives two separate rankings: smoothest (networks losing more than 2% of pings last, the rest by responsiveness) and fastest (by download rate).

This repository does not compare several Wi-Fi networks (`quick --compare` only measures a wired link and Wi-Fi that are already connected together), switch Wi-Fi, or handle the names of other networks (`quick` reads only the current one); the tool from #7 does.

Tested (macOS 27.3, 2026-12-06/07):

- Network names through CoreWLAN, which `scan` uses: macOS asks for and grants them only to a `.app` signed with Developer ID and the `com.apple.security.personal-information.location` entitlement, running as its own process. A command-line executable (run directly, or launched by an authorized app) and an app without the entitlement are neither asked about nor listed, and never see names. So `scan` shows no names.
- The current network's name (macOS 27.4, 2026-12-29): a command-line executable without Location Services reads it from `system_profiler SPAirPortDataType -json`, while `ipconfig getsummary` returns it redacted. `quick` uses the former.
- `quick --speed` (macOS 27.4, ordinary Wi-Fi): finished in 55 seconds with the same name at both ends, exit 0.
- `quick` on a wired link, `--interface` and `--compare` (macOS 27.4, 2026-12-31, a USB adapter at 1000 Mbps full duplex and Wi-Fi connected together): it tells them apart and uses each link's own gateway; the wired link measured the same with and without `--interface`. In two of three `--compare` runs (two with `--speed`) one of the links briefly lost 12–14% of pings and was clean when measured again, which is why a one-sided result should be run again.
- `networkQuality` sometimes ends in under a second with error code 1003 and works when run again at once (macOS 27.4, Wi-Fi, seen twice; the cause is unknown). `quick --speed` tries once more by itself; that retry has unit tests only, since the error did not come back in later runs.
- Metered networks: on a phone hotspot with a VPN carrying the traffic, the default path reports not metered and the Wi-Fi-restricted path reports metered; on an ordinary Wi-Fi network the Wi-Fi path reports not metered.
- `NetworkProbe` took 50 seconds for one network, measured on a phone hotspot behind a VPN.
- `scan` lists nearby networks, exits 0 and writes no file.

Untested:

- `MeteredWiFi.current` itself reporting metered on a phone hotspot behind a VPN (that reading was taken by a test program using the same path).
- `scan`'s message and exit status on a Mac without a Wi-Fi interface.
- `quick` run for real when the network changes midway, when a metered link skips the speed test, when traffic goes through a VPN (including one that changes only some routes, and a link changing under it), when macOS withholds the name, and on a wired link that is not 1000 Mbps full duplex. Noticing a change, telling kinds of link apart, reading speed and duplex, and recognising a withheld name have unit tests only.
- Whether an authorized app is asked again after a rebuild because of its code hash or its path.

### Privacy

Diagnostic output reveals location: a BSSID can be looked up in public Wi-Fi databases to a near-exact position, and SSIDs, router names, gateway IPs, and ISP routes narrow it down further. The tool redacts these fields by default, except that `quick` prints the current network's name in the terminal; review results before sharing them.

This repository is public and holds only the method and the tool. The tool only prints its results and writes no files; to keep your own measurement records, save them yourself in `~/.config/mac-network-test/`, not in this repository.
