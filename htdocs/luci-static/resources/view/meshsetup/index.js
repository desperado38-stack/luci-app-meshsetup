'use strict';
'require view';
'require rpc';
'require dom';
'require poll';

var callStatus = rpc.declare({ object: 'meshsetup', method: 'status', expect: {} });
var callEnableMaster = rpc.declare({
	object: 'meshsetup',
	method: 'enable_master',
	params: ['regenerate', 'mesh_id'],
	expect: {}
});
var callJoinNode = rpc.declare({
	object: 'meshsetup',
	method: 'join_node',
	params: ['code', 'ip_mode', 'static_ip', 'static_mask', 'static_gw'],
	expect: {}
});
var callLeave = rpc.declare({ object: 'meshsetup', method: 'leave', expect: {} });
var callStartPair = rpc.declare({ object: 'meshsetup', method: 'start_pair', params: ['sync_pw'], expect: {} });
var callStopPair = rpc.declare({ object: 'meshsetup', method: 'stop_pair', expect: {} });
var callApprovePair = rpc.declare({ object: 'meshsetup', method: 'approve_pair', params: ['mac'], expect: {} });
var callRejectPair = rpc.declare({ object: 'meshsetup', method: 'reject_pair', params: ['mac'], expect: {} });
var callScanMasters = rpc.declare({ object: 'meshsetup', method: 'scan_masters', expect: {} });
var callAutoJoin = rpc.declare({
	object: 'meshsetup',
	method: 'auto_join',
	params: ['mode', 'ssid', 'freq', 'pin', 'ip_mode', 'static_ip', 'static_mask', 'static_gw'],
	expect: {}
});
var callConfirmRollback = rpc.declare({ object: 'meshsetup', method: 'confirm_rollback', expect: {} });
var callTriggerRollback = rpc.declare({ object: 'meshsetup', method: 'trigger_rollback', expect: {} });
var callScheduleChannel = rpc.declare({ object: 'meshsetup', method: 'schedule_channel', params: ['channel'], expect: {} });

var I18N = {
	zh: {
		title: '802.11s 無線 Mesh 一鍵組網',
		subtitle: '支援「副機長按 WPS 鍵 2 秒＋主機允許」、「網頁搜尋＋6 位數短碼」與「離線配對碼」三種安全組網方式，並自動支援有線優先＋無線備援。',
		roleMaster: 'Mesh 主機',
		roleNode: 'Mesh 副機',
		roleOff: '未啟用 Mesh',
		noMeshPkg: '此路由器尚未安裝 wpad-mesh-openssl，暫時無法啟用 802.11s 無線 Mesh。請先安裝 wpad-mesh-openssl（移除 wpad-basic / wpad-openssl）。',
		cardMasterTitle: '1. 設為 Mesh 主機',
		cardMasterTag: '接外網的主路由器',
		cardMasterDesc: '保留本機所有上網與 Wi-Fi 設定，自動開啟 5G 802.11s 加密回程、STP 根橋防迴路與 802.11r/k/v 無縫漫遊；啟用後即可開啟 120 秒自動搜尋配對讓副機一鍵加入。',
		curWifi5: '目前 5G Wi-Fi',
		meshChan5: 'Mesh 5G 頻道',
		autoDfsHint: '（啟用時將自動避開 DFS 並鎖定 80 MHz）',
		btnEnableMaster: '啟用為 Mesh 主機',
		applying: '套用中…',
		cardSatTitle: '2. 加入現有 Mesh（副機）',
		cardSatTag: '自動搜尋 / WPS / 短碼',
		cardSatDesc: '先在主機點「開啟自動配對（120 秒）」，再點下方搜尋自動握手（或直接長按本機 WPS 鍵 2 秒，免開網頁即可申請加入）。',
		btnScan: '搜尋附近的 Mesh 主機',
		btnScanning: '正在掃描附近主機…',
		foundMaster: '發現 Mesh 主機（代碼 %s）',
		pinLabel: '方式 A：輸入主機畫面上的 6 位數短配對碼',
		btnVerifyPin: '驗證 6 碼並自動加入',
		btnReqApprove: '或由主機點「允許」',
		satIpMode: '副機管理 IP',
		ipDhcp: '自動取得（推薦）',
		ipStatic: '指定固定 IP',
		staticIp: '副機固定 IP',
		staticGw: '主路由器閘道 IP',
		manualSummary: '改用手動貼上完整離線配對碼（MESH1-…）',
		btnJoinManual: '使用離線配對碼加入 Mesh',
		pairBoxTitle: '新增副機：一鍵無線自動搜尋配對（120 秒）',
		pairBoxDesc: '開啟後，新副機插電直接長按機身 WPS 鍵 2 秒（免開網頁、免先設密碼），或由副機網頁搜尋輸入 6 位數短碼即可自動握手加入。僅使用隔離 2.4G 通道，不影響 5G 網路。',
		syncPwLabel: '新副機若尚未設管理密碼，自動同步本機後台登入密碼',
		btnStartPair: '開啟自動配對（120 秒）',
		btnStarting: '開啟中…',
		pairActive: '自動配對已開啟 · 剩餘 %s 秒',
		pairCodeTag: '代碼 %s',
		pairPinSub: '網頁配對用 6 位數短碼（僅本次有效，錯誤 5 次自動鎖定關閉）',
		btnStopPair: '停止配對',
		waitPending: '等待新副機連線中… 您可以：① 直接長按新副機機身 WPS 鍵 2 秒（這裡會立刻跳出「允許加入」按鈕），或 ② 在副機網頁掃描並輸入上方 6 位數短碼。',
		reqTitle: '新副機請求加入：%s',
		btnReject: '拒絕',
		btnApprove: '✓ 允許加入 Mesh',
		stDelivered: '已下發設定（副機重連中）',
		stApproved: '已允許（等待副機領取）',
		stRejected: '已拒絕',
		rowMeshId: 'Mesh ID',
		rowBelongMesh: '所屬 Mesh ID',
		rowBackhaul5: '5G 回程頻道 / 頻寬',
		rowWifi: '對外 Wi-Fi',
		rowSatWifi: '廣播 Wi-Fi',
		rowRoamStp: '漫遊與防迴路',
		rowBackhaulMode: '目前回程方式',
		rowMgmtUrl: '本機專屬管理網址',
		roamEnabled: '802.11r/k/v 已啟用 · STP ',
		stpOn: '已開啟',
		stpOff: '未開啟',
		stpRootHint: '（主機根橋 · priority %s）',
		offlineSummary: '離線完整配對碼（MESH1-… 手動貼上備用）',
		offlineTitle: '離線配對碼（供無自動掃描或同步更新用）',
		btnCopy: '一鍵複製配對碼',
		btnCopied: '✓ 已複製！',
		btnRegen: '重新產生',
		nodeDesc: '本機目前正以 802.11s Mesh 副機模式運作（原生 L2 橋接、全機網路孔皆為 LAN、支援有線優先＋無線備援）。若主機日後變更 Wi-Fi 密碼或頻道，點下方「更新配對碼」即可同步。',
		resyncTitle: '貼上主機最新配對碼（保留目前管理 IP）',
		btnCancel: '取消',
		btnSyncNow: '立即同步新設定',
		btnSyncing: '同步中…',
		btnUpdateCode: '更新配對碼（同步主機）',
		btnLeaveMaster: '停用 Mesh 主機',
		btnLeaveNode: '退出 Mesh 並還原獨立路由器',
		confirmLeaveMasterT: '確定要停用 Mesh 主機嗎？',
		confirmLeaveNodeT: '確定要退出 Mesh 並還原為獨立路由器嗎？',
		confirmLeaveMasterD: '停用後將關閉 802.11s 回程介面，不會影響原本的上網與 Wi-Fi。',
		confirmLeaveNodeD: '退出後本機將恢復為獨立路由器模式（管理網址回到 192.168.1.1、重新開啟 DHCP 與原始 WAN 孔）。',
		btnConfirm: '確定執行',
		btnWorking: '處理中…',
		peersTitle: '即時 Mesh 節點狀態',
		peersSub: '介面：%s%s · 共 %s 個節點 · 自動更新中',
		ifaceUp: '（運作中）',
		ifaceWait: '（等待啟動）',
		ifaceStarting: '啟動中',
		btnRefresh: '立即更新',
		noPeersMaster: '尚未偵測到已連線的 Mesh 副機。請點上方「開啟自動配對（120 秒）」，再長按副機 WPS 鍵 2 秒（或在副機網頁搜尋輸入 6 碼）即可自動加入。',
		noPeersNode: '正在搜尋並握手連線至 Mesh 網路（請確認距離在 5G 涵蓋範圍內）…',
		labelMaster: 'Mesh 主機',
		labelSat: 'Mesh 副機 #%s',
		labelNeighbor: '鄰近 Mesh 節點 #%s',
		tagMasterRouter: '主路由器',
		bhWired: '有線回程',
		bhWireless: '5G 無線回程',
		bhWirelessStandby: '802.11s 無線備援中',
		bhWiredStandby: ' · 5G 無線備援中',
		estab: '已連線 (ESTAB)',
		connecting: '連線中',
		multihop: '多跳中繼 (%s 跳)',
		viaHop: '經由 %s 轉發',
		connectedFor: '已連線 %s',
		hopsLabel: '跳數：',
		hopsUnit: '%s 跳',
		metricLabel: '路徑權重：',
		sigGood: '優良',
		sigFair: '良好',
		sigWeak: '偏弱',
		durSec: '%s 秒',
		durMin: '%s 分鐘',
		durHr: '%s 小時 %s 分',
		codeValid: '✓ 配對碼有效，將自動同步以下設定：',
		codePrefixErr: '配對碼需以 MESH1- 開頭',
		codeInvalidErr: '配對碼格式無效或資料不完整',
		codeDecodeErr: '配對碼解碼失敗，請確認是否完整複製',
		noMasterFound: '附近沒有偵測到已開啟配對的 Mesh 主機。請先到主機「網路 → 無線 Mesh」點「開啟自動配對（120 秒）」再點一次搜尋。',
		badPinLen: '請輸入主機畫面上的 6 位數短配對碼',
		badStaticIp: '請輸入正確的副機固定 IP、子網路遮罩與主路由器閘道',
		msgMasterEnabled: '已啟用為 802.11s Mesh 主機（含 STP 根橋防迴路）！現在可點「開啟自動配對（120 秒）」讓副機自動搜尋握手。',
		msgMasterRegen: '已重新產生離線配對碼並重載無線網路，請至各副機點「更新配對碼」貼上即可同步。',
		msgPairStarted: '自動配對視窗已開啟（120 秒，僅走 2.4G 隔離通道，不影響 5G 連線）！現在可長按副機 WPS 鍵 2 秒，或在副機網頁掃描輸入 6 位數短碼。',
		msgPairStopped: '已關閉自動配對視窗並清除臨時通道。',
		msgApproved: '已允許副機（%s）加入 Mesh！副機正在自動接收設定並切換，約 20 秒後將上線。',
		msgRejected: '已拒絕副機（%s）的加入申請。',
		msgSynced: '已同步最新主機配對碼（Mesh ID：%s），無線網路正在重載，約 10～15 秒恢復連線。',
		msgJoined: '已套用 802.11s Mesh 副機設定！約 15～30 秒將自動連線。本機專屬管理網址：%s',
		msgLeftMaster: '已停用 Mesh 主機回程介面，原本 Wi-Fi 與上網設定維持不變。',
		msgLeftNode: '已退出 Mesh 並還原為獨立路由器模式（IP：192.168.1.1，DHCP 與原始 WAN 孔已恢復）。',
		rbTitle: '失聯自動回滾保護啟用中 · 剩餘 %s 秒',
		rbDesc: '若倒數結束前仍無法連上 Mesh 主機，將自動還原套用前的舊設定。',
		btnKeepCfg: '保留新設定',
		btnRestoreNow: '立即還原舊設定',
		msgRbKept: '已確認保留目前設定並解除回滾倒數。',
		msgRbTriggered: '已啟動還原舊設定，網路正在重新載入…',
		rowAutoSync: '設定自動同步',
		rowAutoSyncMaster: '已啟用 · Challenge 驗證加密 · 副機每 30 秒同步',
		rowSyncStatus: '自動同步狀態',
		syncOkText: '正常 · 版本 %s · 每 30 秒自動檢查',
		syncRescueText: '主機離線 >10 分 · 已開啟 192.168.1.1 救援入口',
		syncOfflineText: '離線 %s 秒（自動重連／掃頻中）',
		syncWaitingText: '等待首次同步…',
		rowGuard: '斷線保護',
		guardText: '180 秒自動回滾 · 10 分鐘救援 192.168.1.1',
		chanPlanBadge: ' · 即將切換至 Ch %s（%s 秒後）',
		chanSummary: '全網同步切換 5G 頻道（先通知副機，45 秒後一起切）',
		chanLabel: '目標頻道（非 DFS）：',
		chanHighPwr: '（高功率推薦）',
		chanLowBand: '（低頻段）',
		btnScheduleCh: '通知副機並同步切換（45 秒後）',
		btnChCountdown: '切換倒數 %s 秒',
		msgChScheduled: '已排程全網同步切換至 Ch %s！副機將於 45 秒內收到通知並與主機同時切換。',
		msgChFailed: '排程切換失敗'
	},
	en: {
		title: '802.11s Wireless Mesh Setup',
		subtitle: 'Supports 3 secure onboarding modes: Satellite WPS 2s Hold + Master Approve, Web Auto-Scan + 6-Digit PIN, and Offline Pairing Code — with automatic Wired-First / Wireless-Failover hybrid backhaul.',
		roleMaster: 'Mesh Master',
		roleNode: 'Mesh Satellite',
		roleOff: 'Mesh Disabled',
		noMeshPkg: 'wpad-mesh-openssl is not installed on this router. Please replace wpad-basic/wpad-openssl with wpad-mesh-openssl first.',
		cardMasterTitle: '1. Set as Mesh Master',
		cardMasterTag: 'Main Internet Router',
		cardMasterDesc: 'Keeps all existing WAN & Wi-Fi settings intact. Enables encrypted 5G 802.11s backhaul, STP Root loop protection (priority 4096), and 802.11r/k/v roaming.',
		curWifi5: 'Current 5G Wi-Fi',
		meshChan5: 'Mesh 5G Channel',
		autoDfsHint: ' (auto non-DFS & 80 MHz on enable)',
		btnEnableMaster: 'Enable Mesh Master',
		applying: 'Applying…',
		cardSatTitle: '2. Join Existing Mesh (Satellite)',
		cardSatTag: 'Auto-Scan / WPS / PIN',
		cardSatDesc: 'Click "Start Auto-Pairing (120s)" on Master first, then scan below — or simply hold this router\'s WPS button for 2 seconds (zero web setup needed).',
		btnScan: 'Scan Nearby Mesh Masters',
		btnScanning: 'Scanning nearby masters…',
		foundMaster: 'Mesh Master Found (Tag %s)',
		pinLabel: 'Option A: Enter 6-Digit PIN shown on Master',
		btnVerifyPin: 'Verify PIN & Auto-Join',
		btnReqApprove: 'Or Request Master Approval',
		satIpMode: 'Satellite Management IP',
		ipDhcp: 'Automatic DHCP (Recommended)',
		ipStatic: 'Static IP',
		staticIp: 'Satellite Static IP',
		staticGw: 'Master Gateway IP',
		manualSummary: 'Or paste Offline Pairing Code manually (MESH1-…)',
		btnJoinManual: 'Join Mesh with Offline Code',
		pairBoxTitle: 'Add Satellite: One-Click Wireless Auto-Pairing (120s)',
		pairBoxDesc: 'When active, hold a new satellite\'s WPS button for 2s (no web UI or initial password required) or scan from its Web UI and enter the 6-digit PIN. Uses an isolated 2.4G channel with zero 5G interruption.',
		syncPwLabel: 'Automatically sync Master root password to blank new satellites',
		btnStartPair: 'Start Auto-Pairing (120s)',
		btnStarting: 'Starting…',
		pairActive: 'Auto-Pairing Active · %ss left',
		pairCodeTag: 'Tag %s',
		pairPinSub: 'One-time 6-digit PIN for Web pairing (auto-locks after 5 wrong tries)',
		btnStopPair: 'Stop Pairing',
		waitPending: 'Waiting for satellite… Either ① hold the new satellite\'s WPS button for 2 seconds (an Allow button will appear here), or ② scan on the satellite Web UI and enter the 6-digit PIN.',
		reqTitle: 'Join Request: %s',
		btnReject: 'Reject',
		btnApprove: '✓ Allow into Mesh',
		stDelivered: 'Config sent (satellite reconnecting)',
		stApproved: 'Approved (awaiting pickup)',
		stRejected: 'Rejected',
		rowMeshId: 'Mesh ID',
		rowBelongMesh: 'Mesh ID',
		rowBackhaul5: '5G Backhaul Channel / Width',
		rowWifi: 'Broadcast Wi-Fi',
		rowSatWifi: 'Broadcast Wi-Fi',
		rowRoamStp: 'Roaming & Loop Guard',
		rowBackhaulMode: 'Active Backhaul',
		rowMgmtUrl: 'Management URL',
		roamEnabled: '802.11r/k/v Enabled · STP ',
		stpOn: 'Enabled',
		stpOff: 'Disabled',
		stpRootHint: ' (Root Bridge · priority %s)',
		offlineSummary: 'Offline Pairing Code (MESH1-… manual fallback)',
		offlineTitle: 'Offline Pairing Code (for manual setup or re-sync)',
		btnCopy: 'Copy Pairing Code',
		btnCopied: '✓ Copied!',
		btnRegen: 'Regenerate',
		nodeDesc: 'Operating as an 802.11s Mesh Satellite (native L2 bridge, all Ethernet ports bridged to LAN, wired-first with wireless failover). If Master Wi-Fi changes later, click "Update Pairing Code" below.',
		resyncTitle: 'Paste Latest Master Pairing Code (keeps current IP)',
		btnCancel: 'Cancel',
		btnSyncNow: 'Sync Settings Now',
		btnSyncing: 'Syncing…',
		btnUpdateCode: 'Update Pairing Code',
		btnLeaveMaster: 'Disable Mesh Master',
		btnLeaveNode: 'Leave Mesh & Restore Router',
		confirmLeaveMasterT: 'Disable Mesh Master?',
		confirmLeaveNodeT: 'Leave Mesh and restore standalone router mode?',
		confirmLeaveMasterD: 'Disables the 802.11s backhaul interface without affecting existing WAN or Wi-Fi.',
		confirmLeaveNodeD: 'Restores standalone router mode (192.168.1.1, DHCP re-enabled, original WAN port restored).',
		btnConfirm: 'Confirm',
		btnWorking: 'Working…',
		peersTitle: 'Live Mesh Nodes',
		peersSub: 'Interface: %s%s · %s node(s) · Auto-refreshing',
		ifaceUp: ' (Up)',
		ifaceWait: ' (Starting)',
		ifaceStarting: 'Starting',
		btnRefresh: 'Refresh',
		noPeersMaster: 'No Mesh satellites connected yet. Click "Start Auto-Pairing (120s)" above, then hold a satellite\'s WPS button for 2s (or scan on its Web UI).',
		noPeersNode: 'Searching and handshaking with Mesh network…',
		labelMaster: 'Mesh Master',
		labelSat: 'Mesh Satellite #%s',
		labelNeighbor: 'Mesh Peer #%s',
		tagMasterRouter: 'Main Router',
		bhWired: 'Wired Backhaul',
		bhWireless: '5G Wireless Backhaul',
		bhWirelessStandby: '802.11s Wireless Standby',
		bhWiredStandby: ' · 5G Wireless Standby',
		estab: 'Connected (ESTAB)',
		connecting: 'Connecting',
		multihop: 'Multi-hop (%s hops)',
		viaHop: 'via %s',
		connectedFor: 'uptime %s',
		hopsLabel: 'Hops: ',
		hopsUnit: '%s hops',
		metricLabel: 'Metric: ',
		sigGood: 'Excellent',
		sigFair: 'Good',
		sigWeak: 'Weak',
		durSec: '%ss',
		durMin: '%sm',
		durHr: '%sh %sm',
		codeValid: '✓ Valid pairing code — will sync:',
		codePrefixErr: 'Pairing code must start with MESH1-',
		codeInvalidErr: 'Invalid or incomplete pairing code',
		codeDecodeErr: 'Failed to decode pairing code',
		noMasterFound: 'No pairing Mesh Master found nearby. Click "Start Auto-Pairing (120s)" on Master first and scan again.',
		badPinLen: 'Please enter the 6-digit PIN shown on Master',
		badStaticIp: 'Please enter valid Static IP, Netmask, and Master Gateway IP',
		msgMasterEnabled: '802.11s Mesh Master enabled (with STP Root loop guard). Click "Start Auto-Pairing (120s)" to add satellites.',
		msgMasterRegen: 'Offline pairing code regenerated and Wi-Fi reloaded.',
		msgPairStarted: '120s Auto-Pairing started on isolated 2.4G channel (zero 5G drop). Hold satellite WPS button for 2s or scan & enter the 6-digit PIN.',
		msgPairStopped: 'Auto-Pairing window closed and temporary channel removed.',
		msgApproved: 'Approved satellite (%s). It will apply settings and join in ~20 seconds.',
		msgRejected: 'Rejected join request from %s.',
		msgSynced: 'Synced latest pairing code (Mesh ID: %s). Wi-Fi reloading (~15s).',
		msgJoined: 'Mesh Satellite settings applied! Will connect in ~15–30s. Management URL: %s',
		msgLeftMaster: 'Mesh Master backhaul disabled. Existing WAN & Wi-Fi unchanged.',
		msgLeftNode: 'Left Mesh and restored standalone router mode (192.168.1.1, DHCP & WAN restored).',
		rbTitle: 'Auto-Rollback Guard Active · %ss remaining',
		rbDesc: 'If the Mesh Master remains unreachable when the countdown ends, previous settings will be restored automatically.',
		btnKeepCfg: 'Keep New Settings',
		btnRestoreNow: 'Rollback Now',
		msgRbKept: 'Confirmed current settings and disarmed rollback guard.',
		msgRbTriggered: 'Manual rollback started — reloading network…',
		rowAutoSync: 'Config Auto-Sync',
		rowAutoSyncMaster: 'Enabled · Challenge-Auth Encrypted · Satellites poll every 30s',
		rowSyncStatus: 'Auto-Sync Status',
		syncOkText: 'Synced · rev %s · checks every 30s',
		syncRescueText: 'Master offline >10m · Rescue IP 192.168.1.1 active',
		syncOfflineText: 'Offline %ss (auto-reconnecting / hunting channel)',
		syncWaitingText: 'Waiting for first sync…',
		rowGuard: 'Offline Guard',
		guardText: '180s auto-rollback · 10m rescue 192.168.1.1',
		chanPlanBadge: ' · Switching to Ch %s in %ss',
		chanSummary: 'Coordinated Global 5G Channel Switch (notifies satellites, switches in 45s)',
		chanLabel: 'Target Non-DFS Channel: ',
		chanHighPwr: ' (High Power)',
		chanLowBand: ' (Lower Band)',
		btnScheduleCh: 'Notify & Switch Together (45s)',
		btnChCountdown: 'Switching in %ss',
		msgChScheduled: 'Scheduled global switch to Ch %s! Satellites will receive the plan and switch together in 45s.',
		msgChFailed: 'Failed to schedule channel switch'
	}
};

function detectDefaultLang() {
	var l = String((L && L.env && L.env.lang) || navigator.language || 'en').toLowerCase();
	return (l.indexOf('zh') === 0) ? 'zh' : 'en';
}

function svgMesh(size) {
	var s = size || 19;
	var span = document.createElement('span');
	span.style.display = 'inline-flex';
	span.style.alignItems = 'center';
	span.innerHTML = '<svg width="' + s + '" height="' + s + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="5" r="2.5"/><circle cx="5" cy="19" r="2.5"/><circle cx="19" cy="19" r="2.5"/><path d="M10.7 7.2 6.3 16.8M13.3 7.2l4.4 9.6M7.5 19h9"/></svg>';
	return span;
}

function fmtPinDisplay(pin) {
	var s = String(pin || '').replace(/[^0-9]/g, '');
	if (s.length === 6) return s.slice(0, 3) + ' - ' + s.slice(3);
	return s || '—';
}

function fmtHtLabel(ht) {
	if (ht === 'HE160' || ht === 'VHT160') return '160 MHz';
	if (ht === 'HE80' || ht === 'VHT80') return '80 MHz';
	if (ht === 'HE40' || ht === 'HT40') return '40 MHz';
	return ht || '80 MHz';
}

function validIpv4(ip) {
	var m = String(ip || '').trim().match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
	if (!m) return false;
	for (var i = 1; i <= 4; i++) {
		var n = parseInt(m[i], 10);
		if (isNaN(n) || n < 0 || n > 255) return false;
	}
	return true;
}

return view.extend({
	load: function() {
		return callStatus();
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null,

	render: function(initial) {
		if (!document.getElementById('ms-style-link')) {
			var link = document.createElement('link');
			link.id = 'ms-style-link';
			link.rel = 'stylesheet';
			link.href = L.resource('meshsetup/meshsetup.css') + '?v=1.3.0';
			document.head.appendChild(link);
		}

		var state = {
			lang: detectDefaultLang(),
			info: initial || {},
			codeInput: '',
			resyncInput: '',
			showResync: false,
			showManualOff: false,
			syncPw: true,
			scanning: false,
			scannedMasters: null,
			selectedMaster: null,
			pinInput: '',
			ipMode: 'dhcp',
			staticIp: '',
			staticMask: '255.255.255.0',
			staticGw: '',
			busy: false,
			copied: false,
			confirmLeave: false,
			okMsg: '',
			errMsg: '',
			targetCh: (initial && initial.channel) ? String(initial.channel) : '149',
			pollTick: 0
		};

		function t(key) {
			var dict = I18N[state.lang] || I18N.en;
			var str = (dict[key] != null) ? dict[key] : (I18N.en[key] || key);
			for (var i = 1; i < arguments.length; i++)
				str = str.replace('%s', String(arguments[i]));
			return str;
		}

		function decodePairingCodeClient(raw) {
			var s = String(raw || '').replace(/\s+/g, '');
			if (!s) return null;
			if (s.indexOf('MESH1-') !== 0) return { error: t('codePrefixErr') };
			try {
				var b64 = s.slice(6).replace(/-/g, '+').replace(/_/g, '/');
				while (b64.length % 4) b64 += '=';
				var bin = atob(b64);
				var bytes = new Uint8Array(bin.length);
				for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
				var jsonStr = new TextDecoder('utf-8').decode(bytes);
				var obj = JSON.parse(jsonStr);
				if (!obj || obj.v !== 1 || !obj.id || !obj.mk)
					return { error: t('codeInvalidErr') };
				return { data: obj };
			} catch (e) {
				return { error: t('codeDecodeErr') };
			}
		}

		function fmtSignalBadge(sig) {
			if (sig == null) return E('span', { 'class': 'ms-tag' }, ['—']);
			if (sig >= -60) return E('span', { 'class': 'ms-badge-ok' }, [sig + ' dBm · ' + t('sigGood')]);
			if (sig >= -72) return E('span', { 'class': 'ms-badge-warn' }, [sig + ' dBm · ' + t('sigFair')]);
			return E('span', { 'class': 'ms-badge-err' }, [sig + ' dBm · ' + t('sigWeak')]);
		}

		function fmtDuration(sec) {
			sec = parseInt(sec, 10) || 0;
			if (sec < 60) return t('durSec', sec);
			if (sec < 3600) return t('durMin', Math.floor(sec / 60));
			return t('durHr', Math.floor(sec / 3600), Math.floor((sec % 3600) / 60));
		}

		function fmtMasterRadioHint(ch, ht) {
			var n = parseInt(ch, 10) || 0;
			var isDfs = (n >= 52 && n <= 144) || n === 165 || !n || ch === 'auto';
			var is160 = (ht === 'HE160' || ht === 'VHT160');
			var targetCh = isDfs ? '149' : String(n);
			var targetHt = is160 ? '80 MHz' : fmtHtLabel(ht);
			if (isDfs || is160)
				return 'Ch ' + targetCh + ' · ' + targetHt + t('autoDfsHint');
			return 'Ch ' + targetCh + ' · ' + targetHt;
		}

		var root = E('div', { 'class': 'ms-root' });

		function isUserTyping() {
			var ae = document.activeElement;
			if (!ae) return false;
			var tag = (ae.tagName || '').toUpperCase();
			return (tag === 'INPUT' || tag === 'TEXTAREA');
		}

		function refreshStatus(force) {
			if (state.busy || state.showResync) return Promise.resolve();
			var ps = (state.info && state.info.pair_session) ? state.info.pair_session : {};
			var cp = (state.info && state.info.client_pair) ? state.info.client_pair : {};
			var rb = (state.info && state.info.rollback) ? state.info.rollback : {};
			var sy = (state.info && state.info.sync) ? state.info.sync : {};
			var fastMode = !!(ps.active || cp.running || rb.armed || (sy.planned_in > 0));

			if (!force) {
				state.pollTick++;
				if (state.info.role === 'off' && !cp.running) return Promise.resolve();
				if (!fastMode && (state.pollTick % 5 !== 0)) return Promise.resolve();
				if (isUserTyping() && !ps.active) return Promise.resolve();
			}

			return callStatus().then(function(res) {
				if (res && res.ok !== false) {
					state.info = res;
					renderAll();
				}
			}).catch(function() {});
		}

		function copyCode(text) {
			var done = function() {
				state.copied = true;
				renderAll();
				window.setTimeout(function() { state.copied = false; renderAll(); }, 2000);
			};
			if (navigator.clipboard && navigator.clipboard.writeText) {
				navigator.clipboard.writeText(text).then(done).catch(function() { fallbackCopy(text); done(); });
			} else {
				fallbackCopy(text);
				done();
			}
		}

		function fallbackCopy(text) {
			var ta = document.createElement('textarea');
			ta.value = text;
			ta.style.position = 'fixed';
			ta.style.opacity = '0';
			document.body.appendChild(ta);
			ta.select();
			try { document.execCommand('copy'); } catch (e) {}
			document.body.removeChild(ta);
		}

		function doEnableMaster(regen) {
			state.busy = true;
			state.okMsg = '';
			state.errMsg = '';
			renderAll();
			callEnableMaster(!!regen, '').then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					state.okMsg = regen ? t('msgMasterRegen') : t('msgMasterEnabled');
					return callStatus().then(function(s) { if (s) state.info = s; });
				}
			}).catch(function(err) {
				state.busy = false;
				state.errMsg = (err && err.message) ? err.message : 'Error';
			}).then(function() { renderAll(); });
		}

		function doStartPair() {
			state.busy = true;
			state.okMsg = '';
			state.errMsg = '';
			renderAll();
			callStartPair(!!state.syncPw).then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					state.okMsg = t('msgPairStarted');
					return callStatus().then(function(s) { if (s) state.info = s; });
				}
			}).catch(function() {
				state.busy = false;
				state.errMsg = 'Failed to start pairing';
			}).then(function() { renderAll(); });
		}

		function doStopPair() {
			state.busy = true;
			state.okMsg = '';
			state.errMsg = '';
			renderAll();
			callStopPair().then(function() {
				state.busy = false;
				state.okMsg = t('msgPairStopped');
				if (state.info && state.info.pair_session)
					state.info.pair_session.active = false;
				renderAll();
			}).catch(function() { state.busy = false; renderAll(); });
		}

		function doDecidePair(mac, allow) {
			state.busy = true;
			state.okMsg = '';
			state.errMsg = '';
			renderAll();
			var fn = allow ? callApprovePair : callRejectPair;
			fn(mac).then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					state.okMsg = allow ? t('msgApproved', mac) : t('msgRejected', mac);
					return callStatus().then(function(s) { if (s) state.info = s; });
				}
			}).catch(function() { state.busy = false; }).then(function() { renderAll(); });
		}

		function doScanMasters() {
			state.scanning = true;
			state.errMsg = '';
			state.okMsg = '';
			renderAll();
			callScanMasters().then(function(res) {
				state.scanning = false;
				var list = (res && Array.isArray(res.masters)) ? res.masters : [];
				state.scannedMasters = list;
				state.selectedMaster = list.length ? list[0] : null;
				if (!list.length) state.errMsg = t('noMasterFound');
				renderAll();
			}).catch(function() {
				state.scanning = false;
				state.errMsg = t('noMasterFound');
				renderAll();
			});
		}

		function doAutoJoin(mode) {
			state.okMsg = '';
			state.errMsg = '';
			if (!state.selectedMaster || !state.selectedMaster.ssid) {
				state.errMsg = t('noMasterFound');
				renderAll();
				return;
			}
			var cleanPin = String(state.pinInput || '').replace(/[^0-9]/g, '');
			if (mode === 'pin' && cleanPin.length !== 6) {
				state.errMsg = t('badPinLen');
				renderAll();
				return;
			}
			if (state.ipMode === 'static' && (!validIpv4(state.staticIp) || !validIpv4(state.staticMask) || !validIpv4(state.staticGw))) {
				state.errMsg = t('badStaticIp');
				renderAll();
				return;
			}
			state.busy = true;
			renderAll();
			callAutoJoin(
				mode, state.selectedMaster.ssid, state.selectedMaster.freq || 0, cleanPin,
				state.ipMode, state.staticIp.trim(), state.staticMask.trim(), state.staticGw.trim()
			).then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					state.info.client_pair = { state: 'starting', message: t('applying'), running: true };
				}
				renderAll();
			}).catch(function() { state.busy = false; renderAll(); });
		}

		function doJoinNode(isResync) {
			state.okMsg = '';
			state.errMsg = '';
			var rawCode = isResync ? state.resyncInput : state.codeInput;
			var dec = decodePairingCodeClient(rawCode);
			if (!dec || dec.error) {
				state.errMsg = (dec && dec.error) ? dec.error : t('codePrefixErr');
				renderAll();
				return;
			}
			var useIpMode = isResync ? (state.info.ip_mode || 'dhcp') : state.ipMode;
			var useStaticIp = isResync ? (state.info.static_ip || '') : state.staticIp;
			var useStaticMask = isResync ? (state.info.static_mask || '255.255.255.0') : state.staticMask;
			var useStaticGw = isResync ? (state.info.static_gw || '') : state.staticGw;

			if (!isResync && useIpMode === 'static' && (!validIpv4(useStaticIp) || !validIpv4(useStaticMask) || !validIpv4(useStaticGw))) {
				state.errMsg = t('badStaticIp');
				renderAll();
				return;
			}
			state.busy = true;
			renderAll();
			callJoinNode(rawCode.trim(), useIpMode, useStaticIp.trim(), useStaticMask.trim(), useStaticGw.trim()).then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					var host = res.hostname || state.info.hostname || 'Mesh-Node';
					state.info.hostname = host;
					state.info.role = 'node';
					state.info.mesh_id = res.mesh_id;
					state.info.channel = res.channel;
					state.info.htmode = res.htmode;
					state.info.ssid5 = res.ssid5 || state.info.ssid5;
					state.showResync = false;
					state.resyncInput = '';
					var targetAddr = (res.ip_mode === 'static' && res.static_ip) ? ('http://' + res.static_ip) : ('http://' + host + '.local');
					state.okMsg = (isResync || res.resync) ? t('msgSynced', res.mesh_id) : t('msgJoined', targetAddr);
				}
				renderAll();
			}).catch(function() {
				state.busy = false;
				state.showResync = false;
				var targetAddr = (useIpMode === 'static' && validIpv4(useStaticIp)) ? ('http://' + useStaticIp.trim()) : ('http://' + (state.info.hostname || 'Mesh-Node') + '.local');
				state.okMsg = isResync ? t('msgSynced', state.info.mesh_id || '') : t('msgJoined', targetAddr);
				state.info.role = 'node';
				renderAll();
			});
		}

		function doLeave() {
			state.busy = true;
			state.confirmLeave = false;
			state.showResync = false;
			state.okMsg = '';
			state.errMsg = '';
			renderAll();
			callLeave().then(function(res) {
				state.busy = false;
				if (!res || res.ok === false) {
					state.errMsg = (res && res.error) ? res.error : 'Failed';
				} else {
					state.okMsg = res.restored_router ? t('msgLeftNode') : t('msgLeftMaster');
					state.info.role = 'off';
					state.info.pairing_code = '';
				}
				renderAll();
			}).catch(function() {
				state.busy = false;
				state.okMsg = t('msgLeftNode');
				state.info.role = 'off';
				renderAll();
			});
		}

		function buildCodePreviewNodes(rawCode) {
			var dec = decodePairingCodeClient(rawCode);
			if (dec && dec.data) {
				var htClean = (dec.data.ht === 'HE160') ? 'HE80' : (dec.data.ht === 'VHT160' ? 'VHT80' : dec.data.ht);
				return [E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:12px;background:var(--mf-card,#ffffff)' }, [
					E('div', { 'style': 'font-size:12.5px;font-weight:600;color:var(--mf-ok-fg,#1d8f4c);margin-bottom:6px' }, [t('codeValid')]),
					E('div', { 'class': 'ms-rows' }, [
						E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowMeshId')]), E('span', { 'class': 'ms-row-v' }, [dec.data.id])]),
						E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowBackhaul5')]), E('span', { 'class': 'ms-row-v' }, ['Ch ' + dec.data.ch + ' · ' + fmtHtLabel(htClean)])]),
						E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowWifi')]), E('span', { 'class': 'ms-row-v' }, [dec.data.s5 || '—'])])
					])
				])];
			}
			if (dec && dec.error)
				return [E('div', { 'class': 'ms-err-box', 'style': 'margin-top:0;margin-bottom:12px' }, [dec.error])];
			return [];
		}

		function buildPeersCard(live, role) {
			var peers = (live && Array.isArray(live.peers)) ? live.peers : [];
			var nodes = [];
			if (!peers.length) {
				nodes.push(E('div', { 'class': 'ms-subcard', 'style': 'text-align:center;font-size:13px;color:var(--mf-muted,#6e7781);padding:20px' }, [
					role === 'master' ? t('noPeersMaster') : t('noPeersNode')
				]));
			} else {
				var satIdx = 0;
				peers.forEach(function(p) {
					var est = (p.mesh_plink === 'ESTAB');
					var isMulti = !!p.is_multihop;
					var isWired = (p.backhaul === 'wired');
					var label = '';
					if (role === 'node' && p.is_master) {
						label = t('labelMaster');
					} else {
						satIdx++;
						label = p.hostname ? p.hostname : (role === 'master' ? t('labelSat', satIdx) : t('labelNeighbor', satIdx));
					}

					var bhText = isWired
						? (t('bhWired') + (p.backhaul_port ? (' (' + p.backhaul_port + (p.backhaul_speed ? (' · ' + p.backhaul_speed + 'M') : '') + ')') : ''))
						: t('bhWireless');

					var badges = [
						E('strong', { 'style': 'font-size:14px' }, [label]),
						E('span', { 'class': est ? 'ms-badge-ok' : 'ms-badge-warn' }, [
							E('span', { 'class': 'ms-dot' }),
							isWired ? bhText : (isMulti ? t('multihop', p.hops || 2) : (est ? t('estab') : (p.mesh_plink || t('connecting'))))
						]),
						E('span', { 'class': 'ms-tag' }, [isWired ? t('bhWirelessStandby') : t('bhWireless')])
					];
					if (role === 'node' && p.is_master)
						badges.push(E('span', { 'class': 'ms-tag' }, [t('tagMasterRouter')]));
					if (!isMulti)
						badges.push(fmtSignalBadge(p.signal));
					if (p.ip) {
						badges.push(E('a', {
							'href': 'http://' + p.ip,
							'target': '_blank',
							'rel': 'noopener',
							'class': 'ms-tag',
							'style': 'text-decoration:none;color:inherit;font-family:monospace'
						}, [p.ip + ' ↗']));
					}

					var metaLine = isMulti
						? ('MAC: ' + p.mac + ' · ' + t('viaHop', p.next_hop || '—'))
						: ('MAC: ' + p.mac + ' · ' + t('connectedFor', fmtDuration(p.connected_time)));

					var rightCol = isMulti
						? E('div', { 'style': 'text-align:right;font-size:12.5px;font-family:monospace;color:var(--mf-muted,#6e7781)' }, [
							E('div', {}, [t('hopsLabel'), E('strong', { 'style': 'color:var(--mf-ink,#1f2328)' }, [t('hopsUnit', p.hops || 2)])]),
							E('div', {}, [t('metricLabel'), E('strong', { 'style': 'color:var(--mf-ink,#1f2328)' }, [String(p.metric || '—')])])
						])
						: E('div', { 'style': 'text-align:right;font-size:12.5px;font-family:monospace' }, [
							E('div', {}, ['TX: ', E('strong', {}, [p.tx_bitrate || '—'])]),
							E('div', {}, ['RX: ', E('strong', {}, [p.rx_bitrate || '—'])])
						]);

					nodes.push(E('div', { 'class': 'ms-peer-item' }, [
						E('div', {}, [
							E('div', { 'style': 'display:flex;align-items:center;gap:8px;margin-bottom:4px;flex-wrap:wrap' }, badges),
							E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781);font-family:monospace' }, [metaLine])
						]),
						rightCol
					]));
				});
			}

			var subText = t(
				'peersSub',
				(live && live.mesh_dev) ? live.mesh_dev : t('ifaceStarting'),
				(live && live.mesh_dev) ? (live.up ? t('ifaceUp') : t('ifaceWait')) : '',
				peers.length
			);

			return E('div', { 'class': 'ms-card' }, [
				E('div', { 'class': 'ms-head' }, [
					E('div', {}, [
						E('h3', { 'class': 'ms-title', 'style': 'font-size:16px' }, [t('peersTitle')]),
						E('p', { 'class': 'ms-sub' }, [subText])
					]),
					E('button', { 'type': 'button', 'class': 'ms-btn-ghost', 'click': function() { refreshStatus(true); } }, [t('btnRefresh')])
				]),
				E('div', {}, nodes)
			]);
		}

		function renderAll() {
			var info = state.info || {};
			var role = info.role || 'off';
			var hasMesh = !!info.has_mesh;

			var roleBadge;
			if (role === 'master')
				roleBadge = E('span', { 'class': 'ms-badge-ok' }, [E('span', { 'class': 'ms-dot' }), t('roleMaster') + ' · ' + (info.mesh_id || '')]);
			else if (role === 'node')
				roleBadge = E('span', { 'class': 'ms-badge-ok' }, [E('span', { 'class': 'ms-dot' }), t('roleNode') + ' · ' + (info.mesh_id || '')]);
			else
				roleBadge = E('span', { 'class': 'ms-tag' }, [t('roleOff')]);

			var langToggle = E('button', {
				'type': 'button',
				'class': 'ms-btn-ghost',
				'style': 'padding:5px 11px;font-size:12px',
				'click': function() { state.lang = (state.lang === 'zh') ? 'en' : 'zh'; renderAll(); }
			}, [state.lang === 'zh' ? 'EN' : '繁體中文']);

			var cards = [];
			var mainBody = [];

			if (!hasMesh) {
				mainBody.push(E('div', { 'class': 'ms-err-box', 'style': 'margin-top:0;margin-bottom:14px' }, [t('noMeshPkg')]));
			}

			var rb = info.rollback || {};
			if (rb.armed) {
				mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:14px;border:1.5px solid #d97706;background:rgba(217,119,6,0.08)' }, [
					E('div', { 'style': 'display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px' }, [
						E('div', {}, [
							E('strong', { 'style': 'font-size:13.5px;display:block;margin-bottom:2px' }, [t('rbTitle', rb.remaining || 0)]),
							E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781)' }, [t('rbDesc')])
						]),
						E('div', { 'class': 'ms-actions' }, [
							E('button', {
								'type': 'button',
								'class': 'ms-btn-primary',
								'style': 'padding:6px 14px;font-size:12.5px',
								'disabled': state.busy ? 'disabled' : null,
								'click': function() {
									state.busy = true; renderAll();
									callConfirmRollback().then(function() {
										state.busy = false;
										state.info.rollback = { armed: false, remaining: 0 };
										state.okMsg = t('msgRbKept');
										renderAll();
									}).catch(function() { state.busy = false; renderAll(); });
								}
							}, [t('btnKeepCfg')]),
							E('button', {
								'type': 'button',
								'class': 'ms-btn-ghost ms-btn-danger',
								'style': 'padding:6px 12px;font-size:12.5px',
								'disabled': state.busy ? 'disabled' : null,
								'click': function() {
									state.busy = true; renderAll();
									callTriggerRollback().then(function() {
										state.busy = false;
										state.info.rollback = { armed: false, remaining: 0 };
										state.okMsg = t('msgRbTriggered');
										renderAll();
									}).catch(function() { state.busy = false; renderAll(); });
								}
							}, [t('btnRestoreNow')])
						])
					])
				]));
			}

			if (role === 'off') {
				var cp = info.client_pair || {};
				var clientBanner = null;
				if (cp.running || (cp.state && cp.state !== 'idle')) {
					var bCls = (cp.state === 'error') ? 'ms-err-box' : 'ms-ok-box';
					clientBanner = E('div', { 'class': bCls, 'style': 'margin-top:0;margin-bottom:12px' }, [cp.message || t('applying')]);
				}

				var previewBox = E('div', {});
				var renderPreview = function() { dom.content(previewBox, buildCodePreviewNodes(state.codeInput)); };
				renderPreview();

				var staticFields = [];
				if (state.ipMode === 'static') {
					staticFields.push(E('div', { 'class': 'ms-grid-2', 'style': 'margin-bottom:8px' }, [
						E('div', { 'class': 'ms-field' }, [
							E('label', { 'class': 'ms-label' }, [t('staticIp')]),
							E('input', { 'class': 'ms-input', 'placeholder': '192.168.1.2', 'value': state.staticIp, 'input': function(ev) { state.staticIp = ev.target.value; } })
						]),
						E('div', { 'class': 'ms-field' }, [
							E('label', { 'class': 'ms-label' }, [t('staticGw')]),
							E('input', { 'class': 'ms-input', 'placeholder': '192.168.1.1', 'value': state.staticGw, 'input': function(ev) { state.staticGw = ev.target.value; } })
						])
					]));
				}

				var scanNodes = [];
				if (Array.isArray(state.scannedMasters) && state.scannedMasters.length) {
					state.scannedMasters.forEach(function(m) {
						var sel = state.selectedMaster && state.selectedMaster.ssid === m.ssid;
						scanNodes.push(E('div', {
							'class': 'ms-scan-item' + (sel ? ' is-selected' : ''),
							'click': function() { state.selectedMaster = m; renderAll(); }
						}, [
							E('div', {}, [
								E('strong', { 'style': 'font-size:13.5px' }, [t('foundMaster', m.tag)]),
								E('div', { 'style': 'font-size:12px;color:var(--mf-muted,#6e7781);font-family:monospace' }, [m.ssid + ' · ' + m.freq + ' MHz'])
							]),
							fmtSignalBadge(m.signal)
						]));
					});

					scanNodes.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:10px;background:var(--mf-card,#ffffff)' }, [
						E('div', { 'class': 'ms-field' }, [
							E('label', { 'class': 'ms-label' }, [t('pinLabel')]),
							E('input', {
								'class': 'ms-pin-input',
								'type': 'text',
								'inputmode': 'numeric',
								'maxlength': '7',
								'placeholder': '000000',
								'value': state.pinInput,
								'input': function(ev) { state.pinInput = ev.target.value; state.errMsg = ''; }
							})
						]),
						E('div', { 'class': 'ms-actions' }, [
							E('button', {
								'type': 'button',
								'class': 'ms-btn-primary',
								'style': 'flex:1',
								'disabled': (state.busy || cp.running || !hasMesh) ? 'disabled' : null,
								'click': function() { doAutoJoin('pin'); }
							}, [t('btnVerifyPin')]),
							E('button', {
								'type': 'button',
								'class': 'ms-btn-ghost',
								'disabled': (state.busy || cp.running || !hasMesh) ? 'disabled' : null,
								'click': function() { doAutoJoin('approve'); }
							}, [t('btnReqApprove')])
						])
					]));
				}

				var satCardBody = [
					E('div', { 'style': 'display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;gap:8px;flex-wrap:wrap' }, [
						E('strong', { 'style': 'font-size:15.5px' }, [t('cardSatTitle')]),
						E('span', { 'class': 'ms-tag' }, [t('cardSatTag')])
					]),
					E('p', { 'class': 'ms-sub', 'style': 'margin-bottom:10px' }, [t('cardSatDesc')])
				];
				if (clientBanner) satCardBody.push(clientBanner);

				satCardBody.push(E('div', { 'style': 'margin-bottom:12px' }, [
					E('button', {
						'type': 'button',
						'class': 'ms-btn-primary',
						'style': 'width:100%',
						'disabled': (state.scanning || state.busy || cp.running || !hasMesh) ? 'disabled' : null,
						'click': doScanMasters
					}, [state.scanning ? t('btnScanning') : t('btnScan')])
				]));

				satCardBody = satCardBody.concat(scanNodes);

				satCardBody.push(E('div', { 'class': 'ms-field' }, [
					E('label', { 'class': 'ms-label' }, [t('satIpMode')]),
					E('div', { 'class': 'ms-pill-group' }, [
						['dhcp', t('ipDhcp')],
						['static', t('ipStatic')]
					].map(function(m) {
						return E('button', {
							'type': 'button',
							'class': 'ms-pill-btn' + (state.ipMode === m[0] ? ' is-active' : ''),
							'click': function() { state.ipMode = m[0]; renderAll(); }
						}, [m[1]]);
					}))
				]));
				satCardBody = satCardBody.concat(staticFields);

				satCardBody.push(E('details', {
					'class': 'ms-details',
					'open': state.showManualOff ? 'open' : null
				}, [
					E('summary', { 'click': function() { state.showManualOff = !state.showManualOff; } }, [t('manualSummary')]),
					E('div', { 'style': 'margin-top:10px' }, [
						E('div', { 'class': 'ms-field' }, [
							E('textarea', {
								'class': 'ms-textarea',
								'placeholder': 'MESH1-eyJ2IjoxLCJpZCI6Ik1lc2gt...',
								'input': function(ev) { state.codeInput = ev.target.value; state.errMsg = ''; renderPreview(); }
							}, [state.codeInput])
						]),
						previewBox,
						E('button', {
							'type': 'button',
							'class': 'ms-btn-ghost',
							'style': 'width:100%',
							'disabled': (state.busy || !hasMesh) ? 'disabled' : null,
							'click': function() { doJoinNode(false); }
						}, [state.busy ? t('applying') : t('btnJoinManual')])
					])
				]));

				mainBody.push(E('div', { 'class': 'ms-grid-2' }, [
					E('div', { 'class': 'ms-role-card' }, [
						E('div', {}, [
							E('div', { 'style': 'display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;gap:8px;flex-wrap:wrap' }, [
								E('strong', { 'style': 'font-size:15.5px' }, [t('cardMasterTitle')]),
								E('span', { 'class': 'ms-tag' }, [t('cardMasterTag')])
							]),
							E('p', { 'class': 'ms-sub', 'style': 'margin-bottom:12px' }, [t('cardMasterDesc')]),
							E('div', { 'class': 'ms-rows' }, [
								E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('curWifi5')]), E('span', { 'class': 'ms-row-v' }, [info.ssid5 || '—'])]),
								E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('meshChan5')]), E('span', { 'class': 'ms-row-v' }, [fmtMasterRadioHint(info.channel, info.htmode)])])
							])
						]),
						E('button', {
							'type': 'button',
							'class': 'ms-btn-primary',
							'disabled': (state.busy || !hasMesh) ? 'disabled' : null,
							'click': function() { doEnableMaster(false); }
						}, [state.busy ? t('applying') : t('btnEnableMaster')])
					]),
					E('div', { 'class': 'ms-role-card' }, [E('div', {}, satCardBody)])
				]));
			} else if (role === 'master') {
				var ps = info.pair_session || {};
				if (ps.active) {
					var pendNodes = [];
					var plist = Array.isArray(ps.pending) ? ps.pending : [];
					if (plist.length) {
						plist.forEach(function(item) {
							var rightActions;
							if (item.status === 'pending') {
								rightActions = E('div', { 'class': 'ms-actions' }, [
									E('button', {
										'type': 'button',
										'class': 'ms-btn-ghost ms-btn-danger',
										'style': 'padding:6px 12px;font-size:12.5px',
										'disabled': state.busy ? 'disabled' : null,
										'click': function() { doDecidePair(item.mac, false); }
									}, [t('btnReject')]),
									E('button', {
										'type': 'button',
										'class': 'ms-btn-primary',
										'style': 'padding:6px 14px;font-size:12.5px',
										'disabled': state.busy ? 'disabled' : null,
										'click': function() { doDecidePair(item.mac, true); }
									}, [t('btnApprove')])
								]);
							} else if (item.status === 'approved') {
								rightActions = E('span', { 'class': 'ms-badge-ok' }, [E('span', { 'class': 'ms-dot' }), item.delivered ? t('stDelivered') : t('stApproved')]);
							} else {
								rightActions = E('span', { 'class': 'ms-badge-err' }, [t('stRejected')]);
							}

							pendNodes.push(E('div', { 'class': 'ms-pend-item' }, [
								E('div', {}, [
									E('strong', { 'style': 'font-size:13.5px' }, [t('reqTitle', item.model || 'OpenWrt')]),
									E('div', { 'style': 'font-size:12px;color:var(--mf-muted,#6e7781);font-family:monospace' }, ['MAC: ' + item.mac])
								]),
								rightActions
							]));
						});
					} else {
						pendNodes.push(E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781);margin-top:8px;line-height:1.55' }, [t('waitPending')]));
					}

					mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:14px' }, [
						E('div', { 'class': 'ms-pin-hero' }, [
							E('div', {}, [
								E('div', { 'style': 'display:flex;align-items:center;gap:8px;margin-bottom:4px;flex-wrap:wrap' }, [
									E('span', { 'class': 'ms-badge-ok' }, [E('span', { 'class': 'ms-dot' }), t('pairActive', ps.remaining || 0)]),
									E('span', { 'class': 'ms-tag' }, [t('pairCodeTag', ps.tag || '')])
								]),
								E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781)' }, [t('pairPinSub')])
							]),
							E('div', { 'style': 'display:flex;align-items:center;gap:12px;flex-wrap:wrap' }, [
								E('div', { 'class': 'ms-pin-digits' }, [fmtPinDisplay(ps.pin)]),
								E('button', {
									'type': 'button',
									'class': 'ms-btn-ghost ms-btn-danger',
									'disabled': state.busy ? 'disabled' : null,
									'click': doStopPair
								}, [t('btnStopPair')])
							])
						]),
						E('div', {}, pendNodes)
					]));
				} else {
					mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:14px' }, [
						E('div', { 'style': 'display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:12px' }, [
							E('div', { 'style': 'flex:1;min-width:220px' }, [
								E('strong', { 'style': 'font-size:14.5px;display:block;margin-bottom:4px' }, [t('pairBoxTitle')]),
								E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781);line-height:1.55' }, [t('pairBoxDesc')]),
								E('label', { 'class': 'ms-check-label', 'style': 'margin-top:8px' }, [
									E('input', {
										'type': 'checkbox',
										'checked': state.syncPw ? 'checked' : null,
										'change': function(ev) { state.syncPw = !!ev.target.checked; }
									}),
									t('syncPwLabel')
								])
							]),
							E('button', {
								'type': 'button',
								'class': 'ms-btn-primary',
								'disabled': state.busy ? 'disabled' : null,
								'click': doStartPair
							}, [state.busy ? t('btnStarting') : t('btnStartPair')])
						])
					]));
				}

				var stpLabel = info.stp
					? (t('stpOn') + (info.live && info.live.is_stp_root ? t('stpRootHint', info.live.stp_priority || 4096) : ''))
					: t('stpOff');
				var mSync = info.sync || {};
				var planBadge = (mSync.planned_in > 0) ? t('chanPlanBadge', mSync.planned_ch, mSync.planned_in) : '';
				mainBody.push(E('div', { 'class': 'ms-rows', 'style': 'margin-bottom:12px' }, [
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowMeshId')]), E('span', { 'class': 'ms-row-v' }, [info.mesh_id || '—'])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowBackhaul5')]), E('span', { 'class': 'ms-row-v' }, ['Ch ' + (info.channel || '149') + ' · ' + fmtHtLabel(info.htmode) + planBadge])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowWifi')]), E('span', { 'class': 'ms-row-v' }, [(info.ssid5 || '—') + (info.ssid24 && info.ssid24 !== info.ssid5 ? (' / ' + info.ssid24) : '')])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowAutoSync')]), E('span', { 'class': 'ms-row-v' }, [t('rowAutoSyncMaster')])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowRoamStp')]), E('span', { 'class': 'ms-row-v' }, [t('roamEnabled') + stpLabel])])
				]));

				var chOpts = ['149', '153', '157', '161', '36', '40', '44', '48'];
				mainBody.push(E('details', { 'class': 'ms-details', 'style': 'margin-bottom:10px' }, [
					E('summary', {}, [t('chanSummary')]),
					E('div', { 'class': 'ms-subcard', 'style': 'margin-top:10px;display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px' }, [
						E('div', { 'style': 'display:flex;align-items:center;gap:8px;flex-wrap:wrap' }, [
							E('span', { 'class': 'ms-label' }, [t('chanLabel')]),
							E('select', {
								'class': 'ms-input',
								'style': 'width:auto;min-width:135px;height:40px !important;padding:6px 12px',
								'change': function(ev) { state.targetCh = ev.target.value; }
							}, chOpts.map(function(c) {
								var lbl = 'Ch ' + c + ((+c >= 149) ? t('chanHighPwr') : t('chanLowBand'));
								return E('option', { 'value': c, 'selected': (String(state.targetCh) === c) ? 'selected' : null }, [lbl]);
							}))
						]),
						E('button', {
							'type': 'button',
							'class': 'ms-btn-primary',
							'style': 'padding:7px 14px;font-size:12.5px',
							'disabled': (state.busy || mSync.planned_in > 0) ? 'disabled' : null,
							'click': function() {
								state.busy = true; state.okMsg = ''; state.errMsg = ''; renderAll();
								callScheduleChannel(state.targetCh).then(function(res) {
									state.busy = false;
									if (!res || res.ok === false) state.errMsg = (res && res.error) ? res.error : t('msgChFailed');
									else state.okMsg = t('msgChScheduled', res.target_ch);
									return callStatus().then(function(s) { if (s) state.info = s; });
								}).catch(function() { state.busy = false; }).then(function() { renderAll(); });
							}
						}, [mSync.planned_in > 0 ? t('btnChCountdown', mSync.planned_in) : t('btnScheduleCh')])
					])
				]));

				mainBody.push(E('details', { 'class': 'ms-details', 'style': 'margin-bottom:14px' }, [
					E('summary', {}, [t('offlineSummary')]),
					E('div', { 'class': 'ms-subcard', 'style': 'margin-top:10px' }, [
						E('div', { 'style': 'display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:8px;margin-bottom:8px' }, [
							E('strong', { 'style': 'font-size:13.5px' }, [t('offlineTitle')]),
							E('div', { 'class': 'ms-actions' }, [
								E('button', {
									'type': 'button',
									'class': 'ms-btn-primary',
									'style': 'padding:6px 14px;font-size:12.5px',
									'click': function() { copyCode(info.pairing_code || ''); }
								}, [state.copied ? t('btnCopied') : t('btnCopy')]),
								E('button', {
									'type': 'button',
									'class': 'ms-btn-ghost',
									'style': 'padding:6px 12px;font-size:12.5px',
									'disabled': state.busy ? 'disabled' : null,
									'click': function() { doEnableMaster(true); }
								}, [t('btnRegen')])
							])
						]),
						E('div', { 'class': 'ms-code-box' }, [info.pairing_code || '—'])
					])
				]));
			} else {
				var ul = (info.live && info.live.uplink) ? info.live.uplink : { mode: 'wireless' };
				var uplinkLabel = (ul.mode === 'wired')
					? (t('bhWired') + (ul.port ? (' (' + ul.port + (ul.speed ? (' · ' + ul.speed + 'M') : '') + ')') : '') + t('bhWiredStandby'))
					: (t('bhWireless') + ' (Ch ' + (info.channel || '149') + ' · ' + fmtHtLabel(info.htmode) + ')');
				var nSync = info.sync || {};
				var syncText = nSync.rescue_active
					? t('syncRescueText')
					: (nSync.ok ? t('syncOkText', nSync.rev || '—') : (nSync.offline_sec > 0 ? t('syncOfflineText', nSync.offline_sec) : t('syncWaitingText')));

				mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:14px' }, [
					E('div', { 'style': 'font-size:13px;color:var(--mf-muted,#6e7781);line-height:1.6' }, [t('nodeDesc')])
				]));
				mainBody.push(E('div', { 'class': 'ms-rows', 'style': 'margin-bottom:14px' }, [
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowBackhaulMode')]), E('span', { 'class': 'ms-row-v' }, [uplinkLabel])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowSyncStatus')]), E('span', { 'class': 'ms-row-v' }, [syncText])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowGuard')]), E('span', { 'class': 'ms-row-v' }, [t('guardText')])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowBelongMesh')]), E('span', { 'class': 'ms-row-v' }, [info.mesh_id || '—'])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowSatWifi')]), E('span', { 'class': 'ms-row-v' }, [info.ssid5 || '—'])]),
					E('div', { 'class': 'ms-row' }, [E('span', { 'class': 'ms-row-k' }, [t('rowMgmtUrl')]), E('span', { 'class': 'ms-row-v' }, ['http://' + (info.lan_ip || '—') + ' / http://' + (info.hostname || 'OpenWrt') + '.local'])])
				]));

				if (state.showResync) {
					var resyncPreviewBox = E('div', {});
					var renderResyncPreview = function() { dom.content(resyncPreviewBox, buildCodePreviewNodes(state.resyncInput)); };
					renderResyncPreview();

					mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-bottom:14px' }, [
						E('div', { 'style': 'font-weight:600;font-size:13.5px;margin-bottom:8px' }, [t('resyncTitle')]),
						E('div', { 'class': 'ms-field' }, [
							E('textarea', {
								'class': 'ms-textarea',
								'placeholder': 'MESH1-eyJ2IjoxLCJpZCI6Ik1lc2gt...',
								'input': function(ev) { state.resyncInput = ev.target.value; state.errMsg = ''; renderResyncPreview(); }
							}, [state.resyncInput])
						]),
						resyncPreviewBox,
						E('div', { 'class': 'ms-actions', 'style': 'justify-content:flex-end' }, [
							E('button', { 'type': 'button', 'class': 'ms-btn-ghost', 'click': function() { state.showResync = false; state.resyncInput = ''; renderAll(); } }, [t('btnCancel')]),
							E('button', { 'type': 'button', 'class': 'ms-btn-primary', 'disabled': state.busy ? 'disabled' : null, 'click': function() { doJoinNode(true); } }, [state.busy ? t('btnSyncing') : t('btnSyncNow')])
						])
					]));
				}
			}

			if (role === 'master' || role === 'node') {
				if (state.confirmLeave) {
					mainBody.push(E('div', { 'class': 'ms-subcard', 'style': 'margin-top:8px' }, [
						E('div', { 'style': 'font-weight:600;font-size:13.5px;margin-bottom:6px' }, [role === 'master' ? t('confirmLeaveMasterT') : t('confirmLeaveNodeT')]),
						E('div', { 'style': 'font-size:12.5px;color:var(--mf-muted,#6e7781);margin-bottom:12px' }, [role === 'master' ? t('confirmLeaveMasterD') : t('confirmLeaveNodeD')]),
						E('div', { 'class': 'ms-actions', 'style': 'justify-content:flex-end' }, [
							E('button', { 'type': 'button', 'class': 'ms-btn-ghost', 'click': function() { state.confirmLeave = false; renderAll(); } }, [t('btnCancel')]),
							E('button', { 'type': 'button', 'class': 'ms-btn-primary', 'disabled': state.busy ? 'disabled' : null, 'click': doLeave }, [state.busy ? t('btnWorking') : t('btnConfirm')])
						])
					]));
				} else {
					var actionBtns = [];
					if (role === 'node' && !state.showResync) {
						actionBtns.push(E('button', {
							'type': 'button',
							'class': 'ms-btn-ghost',
							'click': function() { state.showResync = true; state.confirmLeave = false; renderAll(); }
						}, [t('btnUpdateCode')]));
					}
					actionBtns.push(E('button', {
						'type': 'button',
						'class': 'ms-btn-ghost ms-btn-danger',
						'click': function() { state.confirmLeave = true; state.showResync = false; renderAll(); }
					}, [role === 'master' ? t('btnLeaveMaster') : t('btnLeaveNode')]));
					mainBody.push(E('div', { 'class': 'ms-actions', 'style': 'justify-content:flex-end' }, actionBtns));
				}
			}

			if (state.okMsg) mainBody.push(E('div', { 'class': 'ms-ok-box' }, [state.okMsg]));
			if (state.errMsg) mainBody.push(E('div', { 'class': 'ms-err-box' }, [state.errMsg]));

			cards.push(E('div', { 'class': 'ms-card' }, [
				E('div', { 'class': 'ms-head' }, [
					E('div', {}, [
						E('h2', { 'class': 'ms-title' }, [svgMesh(20), t('title')]),
						E('p', { 'class': 'ms-sub' }, [t('subtitle')])
					]),
					E('div', { 'style': 'display:flex;align-items:center;gap:8px;flex-wrap:wrap' }, [roleBadge, langToggle])
				]),
				E('div', {}, mainBody)
			]));

			if (role === 'master' || role === 'node') {
				cards.push(buildPeersCard(info.live, role));
			}

			dom.content(root, cards);
		}

		renderAll();
		poll.add(function() { return refreshStatus(false); }, 2);
		return root;
	}
});
