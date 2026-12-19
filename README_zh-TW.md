# luci-app-meshsetup

**OpenWrt / ImmortalWrt 一鍵式 802.11s 無線與有線混合 Mesh 組網插件**

[English](README.md) | [繁體中文](README_zh-TW.md)

[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-23.05%20%7C%2024.10%20%7C%2025.12-00B5E2.svg)](https://openwrt.org/)
[![Zero Extra Kmods](https://img.shields.io/badge/Backhaul-原生%20802.11s%20%2B%20STP-1d8f4c.svg)](#功能特色)

`luci-app-meshsetup` 為原生 OpenWrt 帶來如同商業路由器（ASUS AiMesh / TP-Link Deco）般的 **一鍵自動搜尋握手 Mesh 體驗**——完全基於原生 **IEEE 802.11s（`wpad-mesh-openssl`）**、`ucode` 與 Linux Bridge STP 打造，**不需要額外核心模組（免 `batman-adv`）**，且**不開啟任何傳統 Wi-Fi WPS 協議（零 WPS 破解漏洞）**。

---

## 為什麼需要 `luci-app-meshsetup`？

原生 OpenWrt 雖然支援 802.11s，但手動組網需要在每台路由器上分別修改十多項 `network`、`dhcp`、`firewall`、`wireless` 設定，且極易踩坑（DFS 雷達頻道卡死、`HE160` 跨機型不相容、L2 迴路廣播風暴、WPA3 下 `802.11r` 漫遊參數錯誤、多台 `.local` 撞名等）。

| 比較項目 | 原生 OpenWrt 手動設定 | `luci-app-easymesh` (batman-adv) | **`luci-app-meshsetup`** |
|---|---|---|---|
| 原生 802.11s（免額外核心模組） | 是 | 否（需 `batman-adv`） | **是** |
| 副機零設定（長按 WPS 鍵 2 秒＋主機點允許） | 無 | 無 | **支援** |
| 網頁自動搜尋主機 ＋ 6 位數一次性短碼 | 無 | 無 | **支援** |
| 離線完整配對碼（`MESH1-…`） | 無 | 無 | **支援** |
| 主機改 Wi-Fi 自動同步給副機 | 無 | 部分支援 | **支援（Challenge Nonce ＋ 加密）** |
| 全網同步切換 5G 頻道與失聯自動掃頻 | 無 | 無 | **支援（提前 45 秒通知）** |
| 180 秒自動回滾與 10 分鐘救援入口 | 無 | 無 | **支援（非破壞 `192.168.1.1`）** |
| 配對新副機時 5G 主網路零中斷 | — | — | **是（獨立隔離 2.4G 通道）** |
| 自動避開 DFS 頻道與鎖定 80 MHz | 需手動 | 需手動 | **自動處理** |
| 有線優先 ＋ 無線自動備援（混合回程） | 需手動 | 部分支援 | **自動（主機 STP 根橋 `4096`）** |
| 即時顯示多跳（2 跳＋）節點與有線／無線回程 | 僅指令列 | 陽春 | **LuCI 即時介面** |
| 跨機型動態偵測 WAN 孔與一鍵還原 | 需手動 | 需手動 | **自動偵測（持久化閃存備份）** |
| 內建中英文雙語介面（一鍵切換） | — | 部分 | **支援（繁體中文 / EN）** |

---

## 功能特色

### 三種安全組網方式共存
1. **方式 1：機身 WPS 按鍵 ＋ 主機網頁點允許（副機完全免設定！）**
   - 在主機網頁點 **「開啟自動配對（120 秒）」**。
   - 新副機插電開機後，**長按機身 WPS / Mesh 按鍵 2 秒**（燈號快閃開始自動搜尋，副機完全免開網頁、免接線、免先設密碼）。
   - 主機網頁立刻跳出新副機型號與 MAC → 點一下 **「✓ 允許加入 Mesh」** 即可自動完成組網。
   - 支援「新副機若尚未設密碼，自動同步主機 `root` 管理密碼」（已有密碼的路由器絕不覆蓋）。
2. **方式 2：純網頁自動搜尋 ＋ 6 位數一次性短碼**
   - 適合無實體 WPS 按鍵或不便按按鍵的路由器。
   - 主機產生隨機 6 位數短碼（猜錯 5 次自動鎖定並關閉視窗）。
   - 副機網頁點「搜尋附近的 Mesh 主機」→ 輸入 6 碼即完成加密握手。
3. **方式 3：離線完整配對碼（`MESH1-…`）**
   - 適合離線環境或主機日後修改 Wi-Fi 名稱／密碼／頻道時，直接在副機點 **「更新配對碼」** 就地同步（保留原 IP，無需重置回 `192.168.1.1`）。

### 加密自動同步與斷線自癒保護
- **主機改 Wi-Fi 自動同步（每 30 秒，免額外套件）**：
  - 副機向主機 `/cgi-bin/mesh-sync` 取得一次性 24 碼 Challenge Nonce（不受兩台系統時鐘誤差影響、用完即作廢），並以 `sha256(mesh_key:nonce:mac:mesh_key)` 簽章驗證，主機以 SHA-256 串流加密回傳無線設定；未驗證請求直接回傳 HTTP `403 Forbidden`。
  - 套用前逐項比對目前 UCI，**設定完全一致時絕不重載無線**。
- **全網同步切換 5G 頻道 ＋ 自動掃頻找回**：
  - 在主機透過 **「全網同步切換 5G 頻道」** 提前 45 秒通知所有副機一起切換，避免副機掉隊；若某台漏接通知，失聯滿 3 分鐘會自動掃描 5G 非 DFS 頻道找回原本 Mesh ID。
- **180 秒自動回滾 ＋ 10 分鐘非破壞救援入口**：
  - 首次加入前的原始設定永久備份在 `/etc/meshsetup-backup/`（重開機不遺失）。
  - 加入或同步後啟動 180 秒回滾倒數（LuCI 頁面頂端顯示「**保留新設定 / 立即還原舊設定**」確認條）。
  - 若主機只是停電或離線超過 10 分鐘，副機**不清除設定**，而是自動在 `br-lan` 新增臨時救援網址 **`192.168.1.1`**（`br-lan:rescue`）讓您插線進後台，主機上線後自動移除。

### 多節點與有線／無線混合回程
- **有線優先 ＋ 無線自動備援（混合 Mesh）**：
  - 自動將主機設為 **STP 根橋（`priority=4096`）**，副機設為 `priority=32768`、`forward_delay=4`。
  - 隨時插上實體網路線（主機 LAN 接副機任意孔含原 WAN 孔）→ 約 8 秒自動切為 **1000 Mbps 有線回程**，5G 無線轉為待命備援；網路線拔除或鬆脫時自動切回 5G 無線 Mesh。
  - 狀態頁即時標示每個節點目前正在走 **`有線回程 (lanX · 1000M)`** 或 **`5G 無線回程`**。
- **完整支援 3 台以上組網**：
  - 同時解析 `iw station dump`（直連 1 跳訊號 dBm、TX/RX 速率）與 `iw mpath dump`（2 跳以上多跳轉發路徑與跳數）。
  - 副機自動命名為唯一主機名（`Mesh-Node-XXXX`），避免多台 `OpenWrt.local` / `ImmortalWrt.local` 撞名。
  - 跨機型動態偵測與橋接實體 WAN 孔（相容 `wan`、`eth1` 等不同命名），點 **「退出 Mesh」** 可完整還原為獨立路由器。
- **無線與漫遊自動最佳化**：
  - 自動避開會讓 `wpa_supplicant` 802.11s 卡死的 DFS 雷達頻道（52–144），並將 160 MHz 自動降為 80 MHz（`HE80`）以相容所有 AX1800／AX3000 機型。
  - 在台灣 / 美國 / 中國 / 澳洲等地區自動優先採用高功率非 DFS **頻道 149**（合法解鎖最高 27～29 dBm），歐洲／日本地區自動採用頻道 36。
  - 自動配置 **802.11r + 802.11k + 802.11v** 無縫漫遊：WPA2 自動使用 `ft_psk_generate_local=1`，WPA3 / `sae-mixed` 自動使用 `ft_psk_generate_local=0` 讓 OpenWrt 跨節點自動產生共用 `r0kh`/`r1kh` 金鑰。

---

## 安全性設計

```mermaid
flowchart LR
    S["新副機<br/>（長按 WPS 2 秒或網頁掃描）"] -->|"隔離 2.4G 臨時通道<br/>169.254.77.x（無法進 LAN/WAN）"| C["臨時專用 uhttpd<br/>169.254.77.1:18443<br/>（僅開啟 120 秒）"]
    C -->|"方式 1：主機網頁點允許<br/>方式 2：6 位數短碼（錯 5 次鎖定）"| M["Mesh 主機<br/>（需登入後台驗證）"]
    M -.->|"5G 網路零中斷"| B["5G 802.11s 加密骨幹<br/>（WPA3-SAE）"]
```

- **不啟用傳統 Wi-Fi WPS**：完全不開標準 WPS PIN / PBC，徹底免疫 Reaver / Pixie Dust 等 WPS 破解工具；機身 WPS 按鍵僅作為本機 GPIO 觸發開關。
- **平時完全隱形**：未開啟配對視窗時，不廣播配對訊號、不開放配對埠。
- **防火牆嚴格 L3 隔離**：120 秒配對通道獨立在 `meshpair` 區域（`input=REJECT`、`forward=REJECT`），僅放行 DHCP（UDP 67–68）與臨時配對 CGI（TCP 18443），**無法連網、無法碰 LAN、無法開 LuCI 或 SSH**。
- **斷電自動清理**：內建開機清理腳本（`S97meshpair-cleanup`），即使配對中途停電重開也不會殘留任何暫存設定。

---

## 系統需求

- **OpenWrt 23.05 / 24.10** 或 **ImmortalWrt 24.10 / 25.12**（同時相容 `opkg` 與 `apk`）
- 已安裝 **`wpad-mesh-openssl`**（或 `wpad-mesh-mbedtls` / `wpad-mesh-wolfssl`，取代 `wpad-basic` / `wpad-openssl`）
- 5 GHz 無線晶片支援 `mesh point`（可透過 `iw list | grep "mesh point"` 確認）
- 選配：`umdns`（用於 `.local` 網址自動解析）

---

## 安裝方式

### 方式一：直接在現有 OpenWrt 路由器安裝（主機與副機皆需安裝）

1. 先確認已安裝 `wpad-mesh-openssl`：
   ```sh
   # OpenWrt 24.10 (opkg)
   opkg update && opkg remove wpad-basic-mbedtls wpad-openssl 2>/dev/null
   opkg install wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload

   # OpenWrt / ImmortalWrt 25.12+ (apk)
   apk update && apk del wpad-basic-mbedtls wpad-openssl 2>/dev/null
   apk add wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload
   ```
2. 將本專案複製到路由器並執行安裝腳本：
   ```sh
   sh install.sh
   ```
3. 登出並重新登入 LuCI，即可在 **「網路 → 無線 Mesh」** 開啟介面（右上角支援一鍵切換 `繁體中文 / EN`）。

### 方式二：透過 OpenWrt SDK / Buildroot 編譯成套件

將本目錄放進 OpenWrt 編譯環境的 `package/luci-app-meshsetup`，在 `make menuconfig` 中勾選 `LuCI → Applications → luci-app-meshsetup` 即可打包。

### 移除方式
```sh
sh uninstall.sh
```

---

## 快速上手

1. **主機**：進入 **「網路 → 無線 Mesh」** → 點 **「啟用為 Mesh 主機」**。
2. **開啟配對**：點 **「開啟自動配對（120 秒）」**。
3. **副機加入（二選一）**：
   - **WPS 按鍵**：副機插電開機後長按機身 **WPS / Mesh 鍵 2 秒** → 主機網頁點 **「✓ 允許加入 Mesh」**。
   - **網頁 6 碼**：副機進入 **「網路 → 無線 Mesh」** → 點 **「搜尋附近的 Mesh 主機」** → 輸入主機上的 **6 位數短碼** → 點 **「驗證 6 碼並自動加入」**。
4. 等待約 **15～30 秒** 即自動上線（隨時插上網路線就會自動升級為 Gigabit 有線回程，拔線自動回退無線備援）。

---

## 相容性與實機驗證狀態

### 已實機完整驗證
- **CMCC RAX3000M**（MediaTek MT7981 / `mt76`，OpenWrt 24.10.7，WAN 裝置 `eth1`）— 主機
- **ASUS RT-AX1800S V2 / RT-AX57M**（MediaTek MT7981 / `mt76`，ImmortalWrt 25.12.2，WAN 裝置 `wan`）— 副機
- 實測 5G 802.11s 頻道 149 回程協商速率 **960～1200 Mbps**（`80 MHz HE-MCS 9–11`）、延遲 `< 1.2 ms`，2.4G 配對期間 5G 網路零掉包。

### 其他平台相容性說明（尚未實機測試，歡迎回報！）

| 平台／驅動 | 狀態 | 注意事項 |
|---|---|---|
| **MediaTek MT7986 / MT7621 / MT7622（`mt76`）** | 預期可直接相容（未實測） | 與 MT7981 同為 `mt76` + DSA 架構，安裝 `wpad-mesh-openssl` 即可。 |
| **Qualcomm IPQ / Atheros（`ath9k`、`ath10k`、`ath11k`、`ath12k`）** | 未實測 | 已自動相容不同機型的 `2g`/`5g` radio 編號順序。使用 **`ath10k`** 時，需將預設 `-ct` 韌體（`ath10k-firmware-*-ct`）換成主線非 `-ct` 韌體才支援 `mesh point + AP` 並存。 |
| **舊款非 DSA（`swconfig`）老機型** | 部分受限 | 自動 WAN 孔橋接與 STP 針對現代 OpenWrt DSA `config device`（`br-lan`）設計。 |
| **x86 / x86_64 軟路由** | 視無線網卡而定 | 多數 Intel Wi-Fi 卡不支援 5 GHz AP / 802.11s，需搭配支援 `mesh point` 的網卡（如 `mt7915`/`mt7916`/`ath11k`）。 |

歡迎在其他晶片平台或機型上實測後開 Issue 或 PR 回報測試結果！

---

## 授權條款

Apache-2.0 — 詳見 [LICENSE](LICENSE)。
