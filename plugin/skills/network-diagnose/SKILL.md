---
name: network-diagnose
description: Mac 的網路很慢或不穩時，量出問題在哪一段：這條連線（有線或 Wi-Fi）、閘道，還是閘道之後的線路；也比較有線與 Wi-Fi、測網速。使用者說「網路很慢」「網路怪怪的」「網路一直斷」「視訊會卡」「是 Wi-Fi 的問題嗎」「測一下網速」「量一下這個網路」「有線比較快嗎」「有線和 Wi-Fi 差多少」「飯店網路好慢」「USB 網卡跑不滿」「查 USB 網卡的協商速率」時使用。只量測，不改任何設定。不處理印表機、VPN 的登入與連線、路由器的設定。
---

# network-diagnose：網路慢，慢在哪一段

先量，再說結論。這個 skill 只量測，不改任何設定。

**實測範圍**：量測程式在 macOS 27.4 上跑過，有線（1000 Mbps 全雙工）與 Wi-Fi 同時連著（2026-12-31）。USB 協商速率、走 VPN、計費的連線、中途換網路，只有離線測試，還沒有實際跑過；遇到輸出與這裡寫的不同，把原文給使用者看，不要硬套。

## 指令

都用這支腳本執行，下文寫成 `network-test`：

```bash
/bin/bash "${CLAUDE_PLUGIN_ROOT}/scripts/network-test.sh" quick --json
```

第一次執行會下載量測程式（約 1.5 MB），確認簽章與公證後放在 `~/.local/libexec/mac-network-test/`。這個資料夾不存在就是第一次，先告訴使用者「第一次使用，會下載一支量測程式」，不必等回覆。下載失敗時把錯誤訊息給使用者看，不要改用別的方式下載，也不要跳過檢查。

`quick` 約半分鐘，`--compare` 約一分鐘，加 `--speed` 每條連線再多約半分鐘。Bash 的 timeout 設 600000：網路慢時，第一次下載可能要好幾分鐘。

## 界線

`network-test` 的用法分成下面三類。

**直接做**，只有這五種，不得依性質相似類推：

1. `network-test quick --json`
2. `network-test quick --compare --json`，而且先跑過的 `quick --json` 裡 `kind` 不是 `tunnel`
3. `network-test quick --interface <介面> --json`，介面是上一次結果裡列出的有線或 Wi-Fi，`kind` 同樣不是 `tunnel`
4. `network-test check --json`
5. `network-test scan`

**先問**，只有這三種。使用者已經開口要求的那一種（例如「測網速」），就是同意，不必再問：

1. 加 `--speed`：每條連線約用掉 1 GB，也會暫時佔滿網路。計費的連線會自動跳過。
2. `network-test throughput`：2 到 3 分鐘，用掉數百 MB。它不會避開計費的連線，`metered` 不是 `false` 時不要跑。
3. 走 VPN（`kind` 是 `tunnel`）時用 `--compare` 或 `--interface`：量測的封包會繞過 VPN。

**不做**：切換網路、開關 Wi-Fi 或 VPN、改 DNS 或其他設定、結束程式、把結果寫進檔案或傳出去。使用者另外要求時，那是另一件事，照一般的方式處理。

要做「先問」的那一種，把會用掉多少流量、要多久一起說清楚，問一次。

## 步驟

### 1. 選指令並量

| 使用者說的 | 指令 |
|---|---|
| 網路慢、不穩、會卡，或沒有說清楚 | `quick --json` |
| 查 USB 網卡的協商速率、為什麼網卡跑不滿 | 先用 `quick --json`，只讀連線速率時不加 `--speed`。若目前走 Wi-Fi，可依上面的界線用 `quick --compare --json` 找出已連線的網卡 |
| 測網速 | `quick --speed --json`，量現在上網用的那一條 |
| 有線和 Wi-Fi 比較、「是 Wi-Fi 的問題嗎」 | 先 `quick --json`；`kind` 不是 `tunnel` 再 `quick --compare --json` |
| 比較兩邊的網速 | 先 `quick --json`；`kind` 不是 `tunnel` 再 `quick --compare --speed --json` |

⚠️ **先看 `interfaceInUse`：這才是現在上網用的那一條。** 有線和 Wi-Fi 都連著時，上網通常走有線。使用者問「是 Wi-Fi 的問題嗎」而流量走有線時，答案的第一句就說「你現在用的是有線，不是 Wi-Fi」。

`--compare` 說只有一條連線時（`nothing to compare`），改跑 `quick --json`，並告訴使用者接上網路線或打開 Wi-Fi 之後才能比。

### 2. 先看能不能用

- 結束碼 1 而且沒有 JSON：把錯誤訊息的意思告訴使用者，例如沒有連上網路。停在這裡。
- `usable` 是 `false`：量的途中換了網路，或有一條斷了。說明這次不算，再跑一次；第二次還是這樣，就告訴使用者網路正在切換，停在這裡。

### 3. 分開看連線速率與網路品質

先看這次量的那一筆 `links[]`。只有 `kind` 是 `wired` 時才解讀下列兩段。即使 `trouble` 是 `none` 也要看。

- `wiredSpeed` 顯示 Ethernet 的速率和雙工，`ethernetMbps` 是同一速率的數值。USB 網卡和 Mac 之間的協商速率另看 `usb.negotiatedMbps`，單位也是 Mbps。
- `usb.slowerThanEthernet` 是 `true` 時，說明兩個數字，例如「網路線這端是 1000 Mbps，USB 這端只協商到 480 Mbps，這張網卡目前無法跑滿 1000 Mbps。」建議先確認 USB 線支援的資料速率、換連接埠或暫時繞過集線器（hub），每次只改一項，再用不含 `--speed` 的 `quick --json` 確認同一介面。這只能指出速率上限，不能指認線材故障或解釋某一次實測差異。先前沒讀到 USB 速率，即使換線後變快，也不能倒推原來的速率或確定原因。
- `false` 只代表 USB 協商速率沒有比較低。`usb.status` 是 `unknownSpeed` 表示找到裝置但速率未知，`unresolved` 表示無法確認對應。欄位缺漏、速率不明或使用 VPN 時，不猜速率、不指認 USB 瓶頸，也不為了查 USB 繞過 VPN。
- 只有 `speed.status` 是 `measured` 才報網際網路實測下載與上傳（`speed.downMbps`、`speed.upMbps`）。其他狀態說明未要求、已略過或失敗。`traffic` 是觀察期間的流量，不能拿來推估頻寬。確認 USB 速率不需要測網速。

#### 掉包、延遲與連線

每條連線的 `trouble` 已經把 ping 與 TCP 連線合起來判斷過。說明掉包或連線問題在哪一段時以它為準，不要自己另外推論。它看的是掉包、延遲，以及新連線有沒有通，所以沒有掉包也可能有問題；說明時指出是哪一種。由上往下看，第一個符合的就是：

| `trouble` | 意思 | 告訴使用者可以做什麼 |
|---|---|---|
| `none` | 沒有明顯的掉包或延遲，新連線也都通 | 見第 4 步 |
| `onLink` | 到閘道之前就有問題 | Wi-Fi：靠近一點、換 5 GHz，或接網路線比較看看。有線：換一條線、換一個孔 |
| `pastGateway` | 問題從閘道之後開始 | 這台 Mac 改不了。可以改用手機熱點，或告訴管網路的人 |
| `unplaced` | 有問題，但分不出在哪一段 | 照實說分不出來；有另一條連線時用 `--compare` 再看 |
| 沒有這一欄，`connectionVerdict` 是 `thisMac` | 連自己都連不上 | 這台 Mac 太忙，或有程式在過濾連線 |
| 沒有這一欄，而且 `kind` 是 `tunnel` 或沒有 `gatewayPing` | 走 VPN，或這條連線沒有閘道 | 只說外網的掉包、延遲與新連線有沒有通，並說明分不出在哪一段。都正常就看第 4 步；兩次都有問題，回報前先跑 `network-test check --json`，`wiFiSignal.strong` 是 `false` 就說「VPN 如果走這個 Wi-Fi，訊號太弱可能是原因」 |
| 沒有這一欄，其他情況 | 有一項沒讀到 | 再跑一次；還是這樣，就照實說判斷不了 |

`internetPing.received` 是 0 時，外網一個 ping 都沒有回，先看 `connectionVerdict`：

- 是 `healthy`：連線都通，所以是這個網路或 VPN 不讓人 ping（旅館、公司、要登入的 Wi-Fi 常見）。不要說成「掉包 100%」，改說「這個網路不讓人 ping，所以只看連線有沒有通」；其他都正常就算正常。
- 不是 `healthy`，而且外網的連線一次都沒成功（`connections` 裡 1.1.1.1、8.8.8.8、www.apple.com 的 `answered` 都是 0）：網路不通。照上表說在哪一段，不要說成「不讓人 ping」。
- 不是 `healthy`，但有一部分連線成功：照上表說在哪一段，數字用連線的成功率；ping 可能只是被擋掉，不要拿它當掉包率。

⚠️ **`trouble` 不是 `none` 時，先用同一個指令再跑一次才下結論。** 走 VPN 時沒有 `trouble`，外網掉包超過 2%（完全不回的不算）、`internetPing` 的平均比最短多 20 ms 以上，或 `connectionVerdict` 不是 `healthy`，都算有問題，也一樣先再跑一次。短暫的不穩很常見：實測三次對照裡有兩次，其中一邊掉了 12–14%，馬上重量就正常。兩次都有問題，才說「這條連線有問題」；只有一次，就說「剛才短暫不穩，現在正常」，再接著看第 4 步。

有問題的那一次如果 `traffic.busy` 是 `true`，這台 Mac 自己正在大量傳東西，量到的延遲可能是它造成的。說出 `programs` 最前面的程式，不要替使用者結束它。

### 4. 量起來正常，使用者還是覺得慢

依序看，前一項說得通就停：

1. `traffic.busy` 是 `true`：說出 `programs` 最前面的程式。`traffic` 只算這條連線，`programs` 是所有連線合計，兩個數字不會一樣。
2. 上網走 Wi-Fi 而且 `wiFiSignal.strong` 是 `false`：訊號太弱或干擾太大。
3. 跑 `network-test check --json`（約一分鐘），只看這幾項：`mtu.verdict` 是 `blackHole`，大的封包過不去，一般網頁多半沒事，VPN 與視訊可能卡住；`ipv6.status` 是 `broken` 而且 `ipv6.resolver` 是 `ipv6First`，每次連線可能先等 IPv6 失敗才改走 IPv4。`ipv6.status` 是 `none` 很常見，不算問題，不必提。`kind` 是 `tunnel` 時沒有 `mtu`；改看 `wiFiSignal.strong`，是 `false` 就說「VPN 如果走這個 Wi-Fi，訊號太弱可能是原因」。
4. 還是找不到：問使用者要不要測網速。

`kind` 是 `tunnel` 時，先說明「量到的是走 VPN 的路」。

### 5. 回報

用使用者聽得懂的話，照這個順序，不要貼 JSON：

1. **結論**：一句話，慢在哪一段，或沒有找到問題。
2. **數字**：只列用得到的。延遲與掉包看 `internetPing`，連線成功率把 1.1.1.1、8.8.8.8 與 www.apple.com 加起來。比較時用表格。
3. **可以做什麼**。
4. **沒量到的**：例如沒有測網速、判斷不了的部分。

例子：

> 慢在飯店的線路，不是你的 Wi-Fi。兩次都一樣：連到閘道很順（2 ms，沒掉包），再往外就掉了 18%，60 次連線只成功 41 次。
> 這台 Mac 改不了這一段。趕時間的話先用手機熱點，或告訴櫃台。
> 我沒有測網速，因為線路已經不穩，測出來的數字沒有意義。

速度的數字只說量到多少，以及夠不夠做使用者要做的事；使用者沒說要做什麼，就不要評論快或慢。兩條連線的閘道不同時（`conclusion` 會寫），說明它們可能是兩條不同的線路。

## 隱私

`--json` 的輸出沒有網路名稱與位址。不加 `--json` 時會印出 Wi-Fi 名稱，看得出使用者在哪裡，所以不要用；使用者想知道量的是哪個 Wi-Fi 時才用，而且名稱不寫進任何檔案、issue 或訊息。

## 回報之前檢查

- [ ] 跑過的指令都在「直接做」裡，或使用者同意過
- [ ] `usable` 是 `true`
- [ ] 說有問題的話，已經量過兩次
- [ ] 說清楚量的是有線、Wi-Fi 還是 VPN
- [ ] 已分清 Ethernet、USB 協商速率與網際網路實測吞吐量，沒有把換線前後的差異當成因果證據
- [ ] 說了哪些沒有量
