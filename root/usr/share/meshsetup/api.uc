'use strict';
import * as fs from 'fs';
import { connect } from 'ubus';
import { cursor } from 'uci';

const method = ARGV[0] ?? '';
const PAIR_SESSION_FILE = '/tmp/meshpair-session.json';
const PAIR_PENDING_FILE = '/tmp/meshpair-pending.json';
const CLIENT_STATUS_FILE = '/tmp/meshpair-client-status.json';
const BACKUP_DIR = '/etc/meshsetup-backup';
const PREV_DIR = '/tmp/meshsetup-prev';
const ROLLBACK_FILE = '/etc/meshsetup-rollback.json';
const SYNC_STATUS_FILE = '/tmp/meshsetup-sync-status.json';
const CHAN_PLAN_FILE = '/tmp/mesh-chan-plan.json';

function read_stdin_json() {
	try {
		let raw = fs.stdin.read('all');
		if (!raw || !length(trim(raw)))
			return {};
		let parsed = json(raw);
		return type(parsed) == 'object' ? parsed : {};
	} catch (e) {
		return {};
	}
}

function out_json(obj) {
	print(sprintf('%J\n', obj));
}

function read_json_file(path) {
	let raw = fs.readfile(path);
	if (!raw || !length(trim(raw))) return null;
	try { return json(raw); } catch (e) { return null; }
}

function write_json_file(path, obj, mode) {
	let tmp = path + '.tmp.' + time();
	fs.writefile(tmp, sprintf('%J\n', obj));
	if (mode != null)
		fs.chmod(tmp, mode);
	fs.rename(tmp, path);
}

function run_cmd(cmd) {
	let p = fs.popen(cmd, 'r');
	if (!p)
		return '';
	let out = '';
	while (true) {
		let chunk = p.read(32768);
		if (chunk == null || !length(chunk))
			break;
		out += chunk;
		if (length(out) > 262144)
			break;
	}
	p.close();
	return out;
}

function to_list(val) {
	if (type(val) == 'array')
		return [ ...val ];
	if (type(val) == 'string' && length(trim(val)))
		return split(trim(val), /\s+/);
	return [];
}

function valid_ipv4(ip) {
	if (type(ip) != 'string')
		return false;
	let m = match(trim(ip), /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
	if (!m)
		return false;
	for (let i = 1; i <= 4; i++) {
		let n = +m[i];
		if (n < 0 || n > 255)
			return false;
	}
	return true;
}

function random_chars(alphabet, count) {
	let alen = length(alphabet);
	let f = fs.open('/dev/urandom', 'r');
	let raw = f ? f.read(count * 2) : null;
	if (f) f.close();
	let out = '';
	for (let i = 0; i < count; i++) {
		let b = (raw && i < length(raw)) ? ord(raw, i) : ((time() + i * 31) & 255);
		out += substr(alphabet, b % alen, 1);
	}
	return out;
}

function random_alnum(count) {
	return random_chars('ABCDEFGHJKLMNPQRSTUVWXYZ23456789abcdefghjkmnpqrstuvwxyz', count);
}

function random_digits(count) {
	return random_chars('0123456789', count);
}

function b64url_encode(str) {
	let b = b64enc(str);
	b = replace(b, /\+/g, '-');
	b = replace(b, /\//g, '_');
	b = replace(b, /=+$/, '');
	return b;
}

function b64url_decode(str) {
	let s = replace(trim('' + (str ?? '')), /-/g, '+');
	s = replace(s, /_/g, '/');
	let rem = length(s) % 4;
	if (rem == 2) s += '==';
	else if (rem == 3) s += '=';
	else if (rem == 1) return null;
	return b64dec(s);
}

function get_lan_mac() {
	for (let p in ['/sys/class/net/br-lan/address', '/sys/class/net/eth0/address']) {
		let raw = fs.readfile(p);
		if (raw) {
			let mac = lc(trim(raw));
			if (match(mac, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/))
				return mac;
		}
	}
	return '';
}

function get_root_shadow_hash() {
	let raw = fs.readfile('/etc/shadow');
	if (!raw) return '';
	for (let line in split(raw, '\n')) {
		if (substr(line, 0, 5) == 'root:') {
			let parts = split(line, ':');
			let h = '' + (parts[1] ?? '');
			if (length(h) >= 10 && substr(h, 0, 1) == '$')
				return h;
		}
	}
	return '';
}

function sync_root_hash_if_blank(new_hash) {
	let h = trim('' + (new_hash ?? ''));
	if (length(h) < 10 || length(h) > 160 || substr(h, 0, 1) != '$' || index(h, ':') >= 0 || index(h, '\n') >= 0)
		return false;
	let raw = fs.readfile('/etc/shadow');
	if (!raw) return false;
	let lines = split(raw, '\n');
	let out = [];
	let applied = false;
	for (let line in lines) {
		if (!applied && substr(line, 0, 5) == 'root:') {
			let parts = split(line, ':');
			let cur = '' + (parts[1] ?? '');
			// ONLY sync if this router currently has NO password set (blank / ! / *)
			if (cur == '' || cur == '!' || cur == '*') {
				parts[1] = h;
				line = join(':', parts);
				applied = true;
			}
		}
		push(out, line);
	}
	if (applied) {
		let tmp = '/etc/shadow.mesh.' + time();
		fs.writefile(tmp, join('\n', out));
		fs.chmod(tmp, 0600);
		fs.rename(tmp, '/etc/shadow');
	}
	return applied;
}

function check_has_mesh() {
	let pkg_ok = false;
	for (let dir in ['/lib/apk/packages', '/usr/lib/opkg/info']) {
		if (fs.access(dir)) {
			for (let fn in (fs.lsdir(dir) ?? [])) {
				if (index(fn, 'wpad-mesh') == 0) {
					pkg_ok = true;
					break;
				}
			}
		}
		if (pkg_ok) break;
	}
	let iw_ok = index(run_cmd('iw list 2>/dev/null'), '* mesh point') >= 0;
	return { pkg_ok: pkg_ok, iw_ok: iw_ok, ready: (pkg_ok && iw_ok) };
}

function discover_wireless(cfg) {
	let radios = {};
	let r5 = null, r24 = null;
	cfg.foreach('wireless', 'wifi-device', (s) => {
		let name = s['.name'];
		let band = lc('' + (s.band ?? ''));
		let hwmode = lc('' + (s.hwmode ?? ''));
		let ch = +(s.channel ?? 0);
		let is5 = (band == '5g' || hwmode == '11a' || ch >= 36);
		let is24 = (band == '2g' || hwmode == '11g' || hwmode == '11b' || (!is5 && band != '6g'));
		radios[name] = {
			name,
			band: is5 ? '5g' : (is24 ? '2g' : band),
			channel: '' + (s.channel ?? '149'),
			htmode: '' + (s.htmode ?? (is5 ? 'HE80' : 'HE20')),
			country: '' + (s.country ?? 'TW'),
			disabled: '' + (s.disabled ?? '0')
		};
		if (is5 && !r5) r5 = name;
		if (is24 && !r24) r24 = name;
	});

	let if5 = null, if24 = null, mesh_if = null;
	cfg.foreach('wireless', 'wifi-iface', (s) => {
		if (s['.name'] == 'meshpair_ap')
			return;
		let mode = s.mode ?? 'ap';
		if (mode == 'mesh') {
			if (!mesh_if || s['.name'] == 'mesh_5g')
				mesh_if = s;
			return;
		}
		if (mode != 'ap')
			return;
		if (s.device == r5 && !if5) if5 = s;
		else if (s.device == r24 && !if24) if24 = s;
	});

	return { radios, r5, r24, if5, if24, mesh_if };
}

function get_real_wan_device(cfg) {
	let saved = trim('' + (cfg.get('meshsetup', 'main', 'orig_wan_dev') ?? ''));
	if (length(saved) && fs.access('/sys/class/net/' + saved))
		return saved;
	let dev = trim('' + (cfg.get('network', 'wan', 'device') ?? cfg.get('network', 'wan', 'ifname') ?? ''));
	if (length(dev) && dev != 'br-lan' && dev != 'lo' && substr(dev, 0, 6) != 'pppoe-' && fs.access('/sys/class/net/' + dev))
		return dev;
	if (fs.access('/sys/class/net/wan'))
		return 'wan';
	return '';
}

function find_br_lan_device(cfg) {
	let dev_sec = null;
	cfg.foreach('network', 'device', (s) => {
		if (s.name == 'br-lan' && !dev_sec)
			dev_sec = s;
	});
	return dev_sec;
}

function set_br_lan_wan_port(cfg, include_wan, wan_dev) {
	let dev_sec = find_br_lan_device(cfg);
	if (!dev_sec || !length(wan_dev)) return;
	if (include_wan && !fs.access('/sys/class/net/' + wan_dev)) return;
	let ports = to_list(dev_sec.ports);
	let out = [];
	let has_wan = false;
	for (let p in ports) {
		if (p == wan_dev) {
			has_wan = true;
			if (include_wan) push(out, p);
		} else {
			push(out, p);
		}
	}
	if (include_wan && !has_wan)
		push(out, wan_dev);
	cfg.set('network', dev_sec['.name'], 'ports', out);
}

function set_br_lan_stp(cfg, enabled, priority) {
	let dev_sec = find_br_lan_device(cfg);
	if (!dev_sec) return;
	if (enabled) {
		cfg.set('network', dev_sec['.name'], 'stp', '1');
		cfg.set('network', dev_sec['.name'], 'forward_delay', '4');
		if (priority != null)
			cfg.set('network', dev_sec['.name'], 'priority', '' + priority);
	} else {
		cfg.delete('network', dev_sec['.name'], 'stp');
		cfg.delete('network', dev_sec['.name'], 'forward_delay');
		cfg.delete('network', dev_sec['.name'], 'priority');
	}
}

function set_lan_zone_clean(cfg) {
	cfg.foreach('firewall', 'zone', (s) => {
		if (s.name != 'lan') return;
		let nets = to_list(s.network);
		let out = [];
		let seen = {};
		for (let n in nets) {
			if (n == 'wwan' || n == 'repeater') continue;
			if (!seen[n]) { seen[n] = true; push(out, n); }
		}
		if (!seen['lan']) push(out, 'lan');
		cfg.set('firewall', s['.name'], 'network', out);
	});
}

function set_umdns_lan(cfg) {
	if (!fs.access('/etc/config/umdns')) return;
	let done = false;
	cfg.foreach('umdns', 'umdns', (s) => {
		if (!done) {
			done = true;
			cfg.set('umdns', s['.name'], 'network', [ 'lan' ]);
		}
	});
	if (done) cfg.commit('umdns');
}

function sanitize_country(cc) {
	let c = uc(trim('' + (cc ?? '')));
	if (match(c, /^[A-Z]{2}$/) && c != '00')
		return c;
	return 'US';
}

function default_mesh_channel(cc) {
	// U-NII-3 (Ch 149) has higher legal TX power in FCC/TW/US/CN/AU/CA/KR/HK; use Ch 36 for ETSI/EU/JP
	let c = sanitize_country(cc);
	if (c == 'TW' || c == 'US' || c == 'CA' || c == 'CN' || c == 'AU' || c == 'HK' || c == 'SG' || c == 'KR')
		return '149';
	return '36';
}

function sanitize_mesh_radio(ch, ht, cc) {
	let c = trim('' + (ch ?? ''));
	let n = match(c, /^\d{1,3}$/) ? +c : 0;
	// 802.11s wpa_supplicant cannot start on DFS channels (52-144), and ch 165 is 20MHz only
	if (n <= 0 || (n >= 52 && n <= 144) || n == 165)
		c = default_mesh_channel(cc);
	else
		c = '' + n;

	let h = trim('' + (ht ?? ''));
	if (h == 'HE160') h = 'HE80';
	else if (h == 'VHT160') h = 'VHT80';
	else if (!match(h, /^(HT20|HT40|VHT20|VHT40|VHT80|HE20|HE40|HE80)$/)) h = 'HE80';
	return { ch: c, ht: h };
}

function get_local_mesh_info() {
	let iw_devs = run_cmd('iw dev 2>/dev/null');
	let mesh_dev = null;
	let mesh_mac = '';
	let mesh_has_chan = false;
	let cur_if = null;
	let cur_mac = '';
	let in_mesh = false;
	for (let line in split(iw_devs, '\n')) {
		let m_if = match(line, /^\s*Interface\s+(\S+)/);
		if (m_if) {
			cur_if = m_if[1];
			cur_mac = '';
			in_mesh = false;
			continue;
		}
		let m_addr = match(line, /^\s*addr\s+([0-9a-fA-F:]{17})/);
		if (m_addr) {
			cur_mac = lc(m_addr[1]);
			if (in_mesh) mesh_mac = cur_mac;
			continue;
		}
		if (cur_if && index(line, 'type mesh point') >= 0 && !mesh_dev) {
			mesh_dev = cur_if;
			mesh_mac = cur_mac;
			in_mesh = true;
			continue;
		}
		if (in_mesh && match(line, /^\s*channel\s+\d+/)) {
			mesh_has_chan = true;
		}
	}
	return { mesh_dev: mesh_dev ?? '', mesh_mac: mesh_mac, up: (mesh_dev != null && mesh_has_chan) };
}

function find_2g_ap_ifname() {
	let iw_devs = run_cmd('iw dev 2>/dev/null');
	let cur_if = '';
	for (let line in split(iw_devs, '\n')) {
		let mi = match(line, /^\s*Interface\s+(\S+)/);
		if (mi) { cur_if = mi[1]; continue; }
		let mc = match(line, /^\s*channel\s+\d+\s+\((\d+)\s*MHz\)/);
		if (mc && +mc[1] >= 2400 && +mc[1] <= 2500 && length(cur_if))
			return cur_if;
	}
	return 'phy0-ap0';
}

function build_pairing_code(cfg, w, local_mesh_mac) {
	let mesh_id = '' + (cfg.get('meshsetup', 'main', 'mesh_id') ?? w.mesh_if?.mesh_id ?? '');
	let mesh_key = '' + (cfg.get('meshsetup', 'main', 'mesh_key') ?? w.mesh_if?.key ?? '');
	if (!length(mesh_id) || !length(mesh_key))
		return '';
	let r5_info = w.r5 ? w.radios[w.r5] : null;
	let cc = sanitize_country(r5_info?.country ?? '');
	let rad = sanitize_mesh_radio(
		r5_info?.channel ?? cfg.get('meshsetup', 'main', 'channel') ?? default_mesh_channel(cc),
		r5_info?.htmode ?? cfg.get('meshsetup', 'main', 'htmode') ?? 'HE80',
		cc
	);
	let ch = rad.ch;
	let ht = rad.ht;

	let s5 = '' + (w.if5?.ssid ?? '');
	let s2 = '' + (w.if24?.ssid ?? '');
	let wk = '' + (w.if5?.key ?? w.if24?.key ?? '');
	let en = '' + (w.if5?.encryption ?? w.if24?.encryption ?? 'sae-mixed');
	let mg = (length(s5) > 0 && s5 == s2);

	let payload = {
		v: 1,
		id: mesh_id,
		mk: mesh_key,
		ch: ch,
		ht: ht,
		cc: cc,
		s5: s5,
		s2: s2,
		wk: wk,
		en: en,
		mg: mg
	};
	if (length(local_mesh_mac ?? ''))
		payload.mm = lc(local_mesh_mac);
	return 'MESH1-' + b64url_encode(sprintf('%J', payload));
}

function parse_pairing_code(raw) {
	let s = replace(trim('' + (raw ?? '')), /\s+/g, '');
	if (substr(s, 0, 6) != 'MESH1-')
		return { ok: false, error: '配對碼格式不正確（需以 MESH1- 開頭）' };
	let decoded = b64url_decode(substr(s, 6));
	if (!decoded || !length(decoded))
		return { ok: false, error: '配對碼解碼失敗，請確認是否複製完整' };
	let obj = null;
	try { obj = json(decoded); } catch (e) {}
	if (type(obj) != 'object' || obj.v != 1)
		return { ok: false, error: '配對碼版本不支援或內容損毀' };

	let mid = trim('' + (obj.id ?? ''));
	let mkey = '' + (obj.mk ?? '');
	let cc = sanitize_country(obj.cc ?? '');
	let rad = sanitize_mesh_radio(obj.ch ?? default_mesh_channel(cc), obj.ht ?? 'HE80', cc);
	let ch = rad.ch;
	let ht = rad.ht;
	if (!length(mid) || length(mid) > 32)
		return { ok: false, error: '配對碼缺少有效的 Mesh ID' };
	if (length(mkey) < 8 || length(mkey) > 63)
		return { ok: false, error: '配對碼缺少有效的 Mesh 金鑰' };

	let en = lc(trim('' + (obj.en ?? 'sae-mixed')));
	if (en != 'none' && en != 'psk' && en != 'psk2' && en != 'psk2+ccmp' && en != 'sae' && en != 'sae-mixed')
		en = 'sae-mixed';

	let mm = lc(trim('' + (obj.mm ?? '')));
	if (!match(mm, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/))
		mm = '';

	return {
		ok: true,
		data: {
			id: mid,
			mk: mkey,
			ch: ch,
			ht: ht,
			cc: cc,
			s5: trim('' + (obj.s5 ?? '')),
			s2: trim('' + (obj.s2 ?? '')),
			wk: '' + (obj.wk ?? ''),
			en: en,
			mg: !!obj.mg,
			mm: mm
		}
	};
}

function load_lease_hints() {
	let exact = {};
	let suffix = {};
	let raw = fs.readfile('/tmp/dhcp.leases');
	if (!raw)
		return { exact, suffix };
	for (let line in split(raw, '\n')) {
		let parts = split(trim(line), /\s+/);
		if (length(parts) < 4) continue;
		let mac = lc(parts[1]);
		let ip = parts[2];
		let host = (parts[3] == '*') ? '' : parts[3];
		if (!match(mac, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/) || !valid_ipv4(ip))
			continue;
		let entry = { ip: ip, hostname: host };
		if (!exact[mac] || (length(host) && !length(exact[mac].hostname)))
			exact[mac] = entry;
		let suf = substr(mac, 3);
		if (!suffix[suf] || (length(host) && !length(suffix[suf].hostname)))
			suffix[suf] = entry;
	}
	return { exact, suffix };
}

function resolve_peer_hint(leases, mac) {
	let m = lc(mac);
	if (leases.exact[m])
		return leases.exact[m];
	let suf = substr(m, 3);
	if (leases.suffix[suf])
		return leases.suffix[suf];
	return null;
}

function read_int_file(path, defval) {
	let raw = fs.readfile(path);
	if (raw == null) return defval;
	let s = trim(raw);
	if (match(s, /^0x[0-9a-fA-F]+$/)) return hex(substr(s, 2));
	if (match(s, /^-?\d+$/)) return +s;
	return defval;
}

function get_bridge_backhaul_info(mesh_dev) {
	let stp_live = read_int_file('/sys/class/net/br-lan/bridge/stp_state', 0) == 1;
	let stp_prio = read_int_file('/sys/class/net/br-lan/bridge/priority', 32768);
	let root_port_no = read_int_file('/sys/class/net/br-lan/bridge/root_port', 0);

	let ports_by_no = {};
	let mesh_port_state = 0;
	let brif_dir = '/sys/class/net/br-lan/brif';
	if (fs.access(brif_dir)) {
		for (let name in (fs.lsdir(brif_dir) ?? [])) {
			if (name == '.' || name == '..') continue;
			let pno = read_int_file(brif_dir + '/' + name + '/port_no', 0);
			let st = read_int_file(brif_dir + '/' + name + '/state', 0);
			let spd = read_int_file('/sys/class/net/' + name + '/speed', 0);
			if (spd < 0) spd = 0;
			let is_wifi = (index(name, 'phy') == 0 || index(name, 'wlan') == 0 || index(name, 'mesh') >= 0);
			if (pno > 0) {
				ports_by_no[pno] = {
					name: name,
					port_no: pno,
					state: st,
					speed: spd,
					is_mesh: (length(mesh_dev) > 0 && name == mesh_dev),
					is_wifi: is_wifi
				};
			}
			if (length(mesh_dev) > 0 && name == mesh_dev)
				mesh_port_state = st;
		}
	}

	// Parse bridge FDB via brctl (or iproute2 `bridge fdb` fallback) to tell wired vs wireless backhaul
	let fdb_exact = {};
	let fdb_suf = {};
	let ports_by_name = {};
	for (let k in ports_by_no)
		ports_by_name[ports_by_no[k].name] = ports_by_no[k];

	let record_fdb = (mac, pinfo, age) => {
		if (!pinfo) return;
		let entry = { port: pinfo, age: age };
		let prev = fdb_exact[mac];
		if (!prev || (!pinfo.is_wifi && prev.port.is_wifi) || (pinfo.is_wifi == prev.port.is_wifi && age < prev.age))
			fdb_exact[mac] = entry;
		let suf = substr(mac, 3);
		let prevs = fdb_suf[suf];
		if (!prevs || (!pinfo.is_wifi && prevs.port.is_wifi) || (pinfo.is_wifi == prevs.port.is_wifi && age < prevs.age))
			fdb_suf[suf] = entry;
	};

	let macs_out = run_cmd('brctl showmacs br-lan 2>/dev/null');
	let parsed_any = false;
	for (let line in split(macs_out, '\n')) {
		let cols = split(trim(line), /\s+/);
		if (length(cols) < 4) continue;
		if (!match(cols[0], /^\d+$/) || cols[2] == 'yes') continue;
		let pno = +cols[0];
		let mac = lc(cols[1]);
		if (!match(mac, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/)) continue;
		parsed_any = true;
		record_fdb(mac, ports_by_no[pno], +cols[3]);
	}
	if (!parsed_any) {
		let fdb_out = run_cmd('bridge fdb show br br-lan 2>/dev/null');
		for (let line in split(fdb_out, '\n')) {
			if (index(line, 'permanent') >= 0) continue;
			let m = match(line, /^([0-9a-fA-F:]{17})\s+dev\s+(\S+)/);
			if (!m) continue;
			record_fdb(lc(m[1]), ports_by_name[m[2]], 0);
		}
	}

	let uplink = { mode: 'wireless', port: mesh_dev ?? '', speed: 0 };
	if (root_port_no > 0 && ports_by_no[root_port_no]) {
		let rp = ports_by_no[root_port_no];
		uplink = {
			mode: rp.is_wifi ? 'wireless' : 'wired',
			port: rp.name,
			speed: rp.speed
		};
	} else if (mesh_port_state == 4) {
		// Mesh interface is STP-blocked -> wired Ethernet backhaul is active
		uplink = { mode: 'wired', port: '', speed: 0 };
	}

	return {
		stp_live: stp_live,
		stp_priority: stp_prio,
		is_stp_root: (stp_live && root_port_no == 0),
		mesh_port_state: mesh_port_state,
		uplink: uplink,
		fdb_exact: fdb_exact,
		fdb_suf: fdb_suf
	};
}

function get_live_mesh_peers(master_mac, role) {
	let linfo = get_local_mesh_info();
	let brinfo = get_bridge_backhaul_info(linfo.mesh_dev);
	if (!length(linfo.mesh_dev))
		return { mesh_dev: '', mesh_mac: '', up: false, uplink: brinfo.uplink, is_stp_root: brinfo.is_stp_root, stp_priority: brinfo.stp_priority, peers: [] };

	let resolve_peer_backhaul = (pmac, is_master_peer) => {
		if (role == 'node' && is_master_peer)
			return { mode: brinfo.uplink.mode, port: brinfo.uplink.port, speed: brinfo.uplink.speed };
		let f = brinfo.fdb_suf[substr(pmac, 3)] ?? brinfo.fdb_exact[pmac];
		if (f && f.port && !f.port.is_wifi)
			return { mode: 'wired', port: f.port.name, speed: f.port.speed };
		if (role == 'node' && brinfo.uplink.mode == 'wired')
			return { mode: 'wired', port: brinfo.uplink.port, speed: brinfo.uplink.speed };
		return { mode: 'wireless', port: linfo.mesh_dev, speed: 0 };
	};

	let leases = load_lease_hints();
	let mm = lc(trim('' + (master_mac ?? '')));
	let dump = run_cmd('iw dev ' + linfo.mesh_dev + ' station dump 2>/dev/null');
	let peers = [];
	let peer_by_mac = {};
	let cur = null;
	for (let line in split(dump, '\n')) {
		let m_st = match(line, /^Station\s+([0-9a-fA-F:]{17})/);
		if (m_st) {
			if (cur) {
				push(peers, cur);
				peer_by_mac[cur.mac] = cur;
			}
			let pmac = lc(m_st[1]);
			let hint = resolve_peer_hint(leases, pmac);
			let is_mp = (length(mm) > 0 && pmac == mm);
			let bh = resolve_peer_backhaul(pmac, is_mp);
			cur = {
				mac: pmac,
				signal: null,
				signal_avg: null,
				tx_bitrate: '',
				rx_bitrate: '',
				mesh_plink: '',
				connected_time: 0,
				rx_bytes: 0,
				tx_bytes: 0,
				hops: 1,
				next_hop: pmac,
				metric: 0,
				is_multihop: false,
				is_master: is_mp,
				backhaul: bh.mode,
				backhaul_port: bh.port,
				backhaul_speed: bh.speed,
				ip: hint ? hint.ip : '',
				hostname: hint ? hint.hostname : ''
			};
			continue;
		}
		if (!cur) continue;
		let m;
		if ((m = match(line, /^\s*signal:\s*(-?\d+)/))) cur.signal = +m[1];
		else if ((m = match(line, /^\s*signal avg:\s*(-?\d+)/))) cur.signal_avg = +m[1];
		else if ((m = match(line, /^\s*tx bitrate:\s*(.+)$/))) cur.tx_bitrate = trim(m[1]);
		else if ((m = match(line, /^\s*rx bitrate:\s*(.+)$/))) cur.rx_bitrate = trim(m[1]);
		else if ((m = match(line, /^\s*mesh plink:\s*(\S+)/))) cur.mesh_plink = trim(m[1]);
		else if ((m = match(line, /^\s*connected time:\s*(\d+)/))) cur.connected_time = +m[1];
		else if ((m = match(line, /^\s*rx bytes:\s*(\d+)/))) cur.rx_bytes = +m[1];
		else if ((m = match(line, /^\s*tx bytes:\s*(\d+)/))) cur.tx_bytes = +m[1];
	}
	if (cur) {
		push(peers, cur);
		peer_by_mac[cur.mac] = cur;
	}

	let mpath = run_cmd('iw dev ' + linfo.mesh_dev + ' mpath dump 2>/dev/null');
	for (let line in split(mpath, '\n')) {
		let cols = split(trim(line), /\s+/);
		if (length(cols) < 12) continue;
		let dest = lc(cols[0]);
		let nhop = lc(cols[1]);
		if (!match(dest, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/)) continue;
		if (nhop == '00:00:00:00:00:00' || dest == linfo.mesh_mac) continue;
		let metric = +cols[4];
		let flags = cols[9];
		let hops = +cols[10];
		if (flags == '0x0' || hops < 1 || metric <= 0) continue;

		if (peer_by_mac[dest]) {
			peer_by_mac[dest].metric = metric;
			peer_by_mac[dest].hops = hops;
			peer_by_mac[dest].next_hop = nhop;
		} else {
			let hint = resolve_peer_hint(leases, dest);
			let is_mp = (length(mm) > 0 && dest == mm);
			let bh = resolve_peer_backhaul(dest, is_mp);
			let mp = {
				mac: dest,
				signal: null,
				signal_avg: null,
				tx_bitrate: '',
				rx_bitrate: '',
				mesh_plink: 'ESTAB',
				connected_time: 0,
				rx_bytes: 0,
				tx_bytes: 0,
				hops: hops,
				next_hop: nhop,
				metric: metric,
				is_multihop: true,
				is_master: is_mp,
				backhaul: bh.mode,
				backhaul_port: bh.port,
				backhaul_speed: bh.speed,
				ip: hint ? hint.ip : '',
				hostname: hint ? hint.hostname : ''
			};
			push(peers, mp);
			peer_by_mac[dest] = mp;
		}
	}

	return {
		mesh_dev: linfo.mesh_dev,
		mesh_mac: linfo.mesh_mac,
		up: linfo.up,
		uplink: brinfo.uplink,
		is_stp_root: brinfo.is_stp_root,
		stp_priority: brinfo.stp_priority,
		peers: peers
	};
}

function get_pair_session_status() {
	let sess = read_json_file(PAIR_SESSION_FILE);
	let now = time();
	if (type(sess) != 'object' || !sess.active || now >= +(sess.expires ?? 0))
		return { active: false, remaining: 0, pin: '', tag: '', ssid: '', sync_pw: true, pending: [] };

	let raw_pend = read_json_file(PAIR_PENDING_FILE);
	let pend = [];
	if (type(raw_pend) == 'array') {
		for (let item in raw_pend) {
			if (type(item) != 'object') continue;
			if (now - +(item.ts ?? 0) > 150) continue;
			push(pend, {
				mac: '' + (item.mac ?? ''),
				model: '' + (item.model ?? 'OpenWrt 副機'),
				status: '' + (item.status ?? 'pending'),
				delivered: !!item.delivered,
				age: now - +(item.ts ?? now)
			});
		}
	}

	return {
		active: true,
		remaining: +(sess.expires ?? now) - now,
		pin: '' + (sess.pin ?? ''),
		tag: '' + (sess.tag ?? ''),
		ssid: '' + (sess.ssid ?? ''),
		sync_pw: !!sess.sync_pw,
		pending: pend
	};
}

function get_client_pair_status() {
	let st = read_json_file(CLIENT_STATUS_FILE);
	if (type(st) != 'object')
		return { state: 'idle', message: '', running: false };
	let pid_raw = fs.readfile('/tmp/meshpair-client.pid');
	let running = false;
	if (pid_raw) {
		let p = trim(pid_raw);
		if (match(p, /^\d+$/) && fs.access('/proc/' + p))
			running = true;
	}
	let age = time() - +(st.updated ?? 0);
	if (!running && age > 90)
		return { state: 'idle', message: '', running: false };
	return {
		state: '' + (st.state ?? 'idle'),
		message: '' + (st.message ?? ''),
		running: running
	};
}

function handle_status() {
	let cfg = cursor();
	let bus = connect();
	let w = discover_wireless(cfg);
	let mesh_cap = check_has_mesh();

	let role = lc('' + (cfg.get('meshsetup', 'main', 'role') ?? 'off'));
	if (role != 'master' && role != 'node')
		role = w.mesh_if ? (('' + (cfg.get('dhcp', 'lan', 'ignore') ?? '0')) == '1' ? 'node' : 'master') : 'off';

	let lan_st = {};
	if (bus) {
		try { lan_st = bus.call('network.interface.lan', 'status', {}) ?? {}; } catch (e) {}
	}
	let lan_ip = replace(lan_st['ipv4-address']?.[0]?.address ?? ('' + (cfg.get('network', 'lan', 'ipaddr') ?? '192.168.1.1')), /\/.*$/, '');

	let hostname = 'OpenWrt';
	cfg.foreach('system', 'system', (s) => {
		if (s.hostname) hostname = '' + s.hostname;
	});

	let r5_info = w.r5 ? w.radios[w.r5] : null;
	let master_mac = '' + (cfg.get('meshsetup', 'main', 'master_mac') ?? '');
	let live = get_live_mesh_peers(master_mac, role);
	let pairing_code = (role == 'master') ? build_pairing_code(cfg, w, live.mesh_mac) : '';

	let br_dev = find_br_lan_device(cfg);
	let stp_on = ('' + (br_dev?.stp ?? '0')) == '1';

	let sync_info = { enabled: false };
	if (role == 'master') {
		let plan = read_json_file(CHAN_PLAN_FILE);
		let plan_rem = (type(plan) == 'object' && +(plan.switch_at ?? 0) > time()) ? (+(plan.switch_at) - time()) : 0;
		sync_info = {
			enabled: true,
			mode: 'master',
			planned_ch: plan_rem > 0 ? ('' + (plan.target_ch ?? '')) : '',
			planned_in: plan_rem
		};
	} else if (role == 'node') {
		let ss = read_json_file(SYNC_STATUS_FILE);
		if (type(ss) == 'object') {
			sync_info = {
				enabled: true,
				mode: 'node',
				ok: !!ss.ok,
				last_sync: +(ss.last_sync ?? 0),
				rev: '' + (ss.rev ?? ''),
				master_ip: '' + (ss.master_ip ?? ''),
				offline_sec: +(ss.offline_sec ?? 0),
				rescue_active: !!ss.rescue_active
			};
		} else {
			sync_info = { enabled: true, mode: 'node', ok: false, last_sync: 0, rev: '', master_ip: '', offline_sec: 0, rescue_active: false };
		}
	}

	let rb_info = { armed: false, remaining: 0, mode: '' };
	let rb_raw = read_json_file(ROLLBACK_FILE);
	if (type(rb_raw) == 'object' && rb_raw.armed) {
		let rem = +(rb_raw.deadline ?? 0) - time();
		if (rem < 0) rem = 0;
		rb_info = { armed: true, remaining: rem, mode: '' + (rb_raw.mode ?? 'join') };
	}

	out_json({
		ok: true,
		role: role,
		has_mesh: mesh_cap.ready,
		mesh_pkg_ok: mesh_cap.pkg_ok,
		mesh_iw_ok: mesh_cap.iw_ok,
		hostname: hostname,
		lan_ip: lan_ip,
		ip_mode: '' + (cfg.get('meshsetup', 'main', 'ip_mode') ?? (cfg.get('network', 'lan', 'proto') == 'static' ? 'static' : 'dhcp')),
		static_ip: '' + (cfg.get('meshsetup', 'main', 'static_ip') ?? cfg.get('network', 'lan', 'ipaddr') ?? ''),
		static_mask: '' + (cfg.get('meshsetup', 'main', 'static_mask') ?? cfg.get('network', 'lan', 'netmask') ?? '255.255.255.0'),
		static_gw: '' + (cfg.get('meshsetup', 'main', 'static_gw') ?? cfg.get('network', 'lan', 'gateway') ?? ''),
		stp: stp_on,
		has_backup: fs.access(BACKUP_DIR + '/wireless') ? true : false,
		sync: sync_info,
		rollback: rb_info,
		mesh_id: '' + (cfg.get('meshsetup', 'main', 'mesh_id') ?? w.mesh_if?.mesh_id ?? ''),
		channel: '' + (r5_info?.channel ?? '149'),
		htmode: '' + (r5_info?.htmode ?? 'HE80'),
		ssid5: '' + (w.if5?.ssid ?? ''),
		ssid24: '' + (w.if24?.ssid ?? ''),
		pairing_code: pairing_code,
		pair_session: (role == 'master') ? get_pair_session_status() : { active: false, remaining: 0, pending: [] },
		client_pair: (role == 'off') ? get_client_pair_status() : { state: 'idle', message: '', running: false },
		live: live
	});
}

function enable_roaming_on_ap(cfg, sec, domain) {
	if (!sec) return;
	let enc = lc('' + (sec.encryption ?? 'none'));
	let key = '' + (sec.key ?? '');
	let name = sec['.name'];
	cfg.set('wireless', name, 'ieee80211k', '1');
	cfg.set('wireless', name, 'bss_transition', '1');
	if (enc != 'none' && length(key) >= 8) {
		let is_sae = (enc == 'sae' || enc == 'sae-mixed');
		cfg.set('wireless', name, 'ieee80211r', '1');
		cfg.set('wireless', name, 'ft_over_ds', '0');
		cfg.set('wireless', name, 'mobility_domain', domain);
		if (is_sae) {
			cfg.set('wireless', name, 'ft_psk_generate_local', '0');
			cfg.set('wireless', name, 'reassociation_deadline', '20000');
		} else {
			cfg.set('wireless', name, 'ft_psk_generate_local', '1');
			cfg.delete('wireless', name, 'reassociation_deadline');
		}
	}
}

function handle_enable_master() {
	let args = read_stdin_json();
	let cfg = cursor();
	let cap = check_has_mesh();
	if (!cap.ready) {
		out_json({ ok: false, error: '尚未安裝 wpad-mesh-openssl 或驅動不支援 802.11s Mesh' });
		return;
	}

	let w = discover_wireless(cfg);
	if (!w.r5) {
		out_json({ ok: false, error: '找不到 5G 無線介面，無法啟用 802.11s Mesh 回程' });
		return;
	}

	system('mkdir -p /tmp/meshsetup-backup && cp -f /etc/config/wireless /etc/config/network /etc/config/dhcp /tmp/meshsetup-backup/ 2>/dev/null || true');

	let r5_info = w.radios[w.r5];
	let cc = sanitize_country(r5_info.country ?? '');
	let rad = sanitize_mesh_radio(r5_info.channel ?? default_mesh_channel(cc), r5_info.htmode ?? 'HE80', cc);
	let ch = rad.ch;
	let ht = rad.ht;

	let regen = !!args.regenerate;
	let custom_id = trim('' + (args.mesh_id ?? ''));
	let mesh_id = '';
	if (length(custom_id) >= 3 && length(custom_id) <= 28 && match(custom_id, /^[A-Za-z0-9_-]+$/)) {
		mesh_id = custom_id;
	} else if (!regen && length('' + (cfg.get('meshsetup', 'main', 'mesh_id') ?? ''))) {
		mesh_id = '' + cfg.get('meshsetup', 'main', 'mesh_id');
	} else {
		mesh_id = 'Mesh-' + uc(random_alnum(4));
	}

	let mesh_key = (!regen && length('' + (cfg.get('meshsetup', 'main', 'mesh_key') ?? '')) >= 12)
		? ('' + cfg.get('meshsetup', 'main', 'mesh_key'))
		: random_alnum(16);

	set_br_lan_stp(cfg, true, 4096);
	cfg.commit('network');

	cfg.set('wireless', w.r5, 'country', cc);
	cfg.set('wireless', w.r5, 'disabled', '0');
	cfg.set('wireless', w.r5, 'channel', ch);
	cfg.set('wireless', w.r5, 'htmode', ht);

	if (!cfg.get('wireless', 'mesh_5g'))
		cfg.set('wireless', 'mesh_5g', 'wifi-iface');
	cfg.set('wireless', 'mesh_5g', 'device', w.r5);
	cfg.set('wireless', 'mesh_5g', 'mode', 'mesh');
	cfg.set('wireless', 'mesh_5g', 'mesh_id', mesh_id);
	cfg.set('wireless', 'mesh_5g', 'mesh_fwding', '1');
	cfg.set('wireless', 'mesh_5g', 'mesh_rssi_threshold', '0');
	cfg.set('wireless', 'mesh_5g', 'network', 'lan');
	cfg.set('wireless', 'mesh_5g', 'encryption', 'sae');
	cfg.set('wireless', 'mesh_5g', 'key', mesh_key);
	cfg.set('wireless', 'mesh_5g', 'disabled', '0');

	let merged = (w.if5 && w.if24 && w.if5.ssid == w.if24.ssid);
	enable_roaming_on_ap(cfg, w.if5, '4f57');
	enable_roaming_on_ap(cfg, w.if24, merged ? '4f57' : '4f58');
	cfg.commit('wireless');

	if (!cfg.get('meshsetup', 'main'))
		cfg.set('meshsetup', 'main', 'main');
	cfg.set('meshsetup', 'main', 'role', 'master');
	cfg.set('meshsetup', 'main', 'mesh_id', mesh_id);
	cfg.set('meshsetup', 'main', 'mesh_key', mesh_key);
	cfg.set('meshsetup', 'main', 'channel', ch);
	cfg.set('meshsetup', 'main', 'htmode', ht);
	cfg.commit('meshsetup');

	let w2 = discover_wireless(cfg);
	let linfo = get_local_mesh_info();
	let code = build_pairing_code(cfg, w2, linfo.mesh_mac);

	let script = '#!/bin/sh\nsleep 2\nlogger -t meshsetup "reloading wifi (master)"\n[ -w /sys/class/net/br-lan/bridge/stp_state ] && echo 1 > /sys/class/net/br-lan/bridge/stp_state\n[ -w /sys/class/net/br-lan/bridge/forward_delay ] && echo 400 > /sys/class/net/br-lan/bridge/forward_delay\n[ -w /sys/class/net/br-lan/bridge/priority ] && echo 4096 > /sys/class/net/br-lan/bridge/priority\n/sbin/wifi reload >/dev/null 2>&1\nrm -f /tmp/mesh-reload.sh\n';
	fs.writefile('/tmp/mesh-reload.sh', script);
	system('/usr/bin/setsid /bin/sh /tmp/mesh-reload.sh </dev/null >/dev/null 2>&1 &');

	out_json({
		ok: true,
		role: 'master',
		mesh_id: mesh_id,
		channel: ch,
		htmode: ht,
		pairing_code: code
	});
}

function handle_start_pair() {
	let args = read_stdin_json();
	let cfg = cursor();
	let role = lc('' + (cfg.get('meshsetup', 'main', 'role') ?? 'off'));
	if (role != 'master') {
		out_json({ ok: false, error: '請先啟用為 Mesh 主機後再開啟自動配對視窗' });
		return;
	}
	let w = discover_wireless(cfg);
	let linfo = get_local_mesh_info();
	let code = build_pairing_code(cfg, w, linfo.mesh_mac);
	if (!length(code)) {
		out_json({ ok: false, error: '無法產生主機配對碼' });
		return;
	}

	let sync_pw = (args.sync_pw == null) ? true : !!args.sync_pw;
	let pin = random_digits(6);
	let tag = uc(random_chars('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 4));
	let ssid = '_MSHPAIR_' + tag;
	let now = time();
	let duration = 120;

	let sess = {
		active: true,
		pin: pin,
		tag: tag,
		ssid: ssid,
		started: now,
		expires: now + duration,
		attempts: 0,
		sync_pw: sync_pw,
		pairing_code: code,
		root_hash: sync_pw ? get_root_shadow_hash() : ''
	};
	write_json_file(PAIR_SESSION_FILE, sess, 0600);
	write_json_file(PAIR_PENDING_FILE, [], 0600);

	system('/usr/bin/setsid /usr/libexec/meshpair-master start ' + tag + ' ' + duration + ' </dev/null >/dev/null 2>&1 &');

	out_json({
		ok: true,
		pin: pin,
		tag: tag,
		ssid: ssid,
		remaining: duration,
		sync_pw: sync_pw
	});
}

function handle_stop_pair() {
	system('/usr/bin/setsid /usr/libexec/meshpair-master stop </dev/null >/dev/null 2>&1 &');
	out_json({ ok: true });
}

function handle_decide_pair(decision) {
	let args = read_stdin_json();
	let mac = lc(trim('' + (args.mac ?? '')));
	if (!match(mac, /^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/)) {
		out_json({ ok: false, error: '無效的副機 MAC 位址' });
		return;
	}
	let list = read_json_file(PAIR_PENDING_FILE);
	if (type(list) != 'array') {
		out_json({ ok: false, error: '目前沒有待確認的加入申請' });
		return;
	}
	let matched = false;
	for (let item in list) {
		if (type(item) == 'object' && lc('' + (item.mac ?? '')) == mac) {
			item.status = decision;
			matched = true;
			break;
		}
	}
	if (!matched) {
		out_json({ ok: false, error: '找不到該副機的申請（可能已逾期）' });
		return;
	}
	write_json_file(PAIR_PENDING_FILE, list, 0600);
	out_json({ ok: true, mac: mac, status: decision });
}

function handle_scan_masters() {
	let ifn = find_2g_ap_ifname();
	let txt = run_cmd('iw dev ' + ifn + ' scan ap-force 2>/dev/null');
	let masters = [];
	let by_ssid = {};
	let cur = null;

	let flush_cur = () => {
		if (!cur || !cur.ssid || index(cur.ssid, '_MSHPAIR_') != 0) return;
		let tag = substr(cur.ssid, 9);
		if (!length(tag)) return;
		if (!by_ssid[cur.ssid] || cur.signal > by_ssid[cur.ssid].signal) {
			by_ssid[cur.ssid] = {
				ssid: cur.ssid,
				tag: tag,
				bssid: cur.bssid,
				freq: cur.freq,
				signal: cur.signal
			};
		}
	};

	for (let line in split(txt, '\n')) {
		let mb = match(line, /^BSS\s+([0-9a-fA-F:]{17})/);
		if (mb) {
			flush_cur();
			cur = { bssid: lc(mb[1]), ssid: '', freq: 0, signal: -100 };
			continue;
		}
		if (!cur) continue;
		let m;
		if ((m = match(line, /^\s*freq:\s*(\d+)/))) cur.freq = +m[1];
		else if ((m = match(line, /^\s*signal:\s*(-?\d+)/))) cur.signal = +m[1];
		else if ((m = match(line, /^\s*SSID:\s*(.+)$/))) cur.ssid = trim(m[1]);
	}
	flush_cur();

	for (let k in by_ssid)
		push(masters, by_ssid[k]);
	sort(masters, (a, b) => b.signal - a.signal);

	out_json({ ok: true, iface: ifn, masters: masters });
}

function handle_auto_join() {
	let args = read_stdin_json();
	let cap = check_has_mesh();
	if (!cap.ready) {
		out_json({ ok: false, error: '本機尚未安裝 wpad-mesh-openssl，無法加入 802.11s Mesh' });
		return;
	}

	let mode = lc(trim('' + (args.mode ?? 'pin')));
	if (mode != 'pin' && mode != 'approve') mode = 'pin';

	let ssid = trim('' + (args.ssid ?? ''));
	if (!match(ssid, /^_MSHPAIR_[A-Za-z0-9]{4,8}$/)) {
		out_json({ ok: false, error: '請先點「搜尋附近的 Mesh 主機」並選擇目標主機' });
		return;
	}
	let freq = +(args.freq ?? 0);
	if (freq < 2400 || freq > 2500) freq = 0;

	let pin = replace(trim('' + (args.pin ?? '')), /[^0-9]/g, '');
	if (mode == 'pin' && length(pin) != 6) {
		out_json({ ok: false, error: '請輸入主機畫面上的 6 位數短配對碼' });
		return;
	}

	let ip_mode = lc(trim('' + (args.ip_mode ?? 'dhcp')));
	if (ip_mode != 'dhcp' && ip_mode != 'static') ip_mode = 'dhcp';
	let sip = trim('' + (args.static_ip ?? ''));
	let smask = trim('' + (args.static_mask ?? '255.255.255.0'));
	let sgw = trim('' + (args.static_gw ?? ''));
	if (ip_mode == 'static' && (!valid_ipv4(sip) || !valid_ipv4(smask) || !valid_ipv4(sgw))) {
		out_json({ ok: false, error: '請輸入正確的副機固定 IP、子網路遮罩與主路由器閘道' });
		return;
	}

	write_json_file(CLIENT_STATUS_FILE, {
		state: 'starting',
		message: mode == 'pin' ? '正在連線至主機驗證 6 位數短碼…' : '正在連線至主機送出加入申請…',
		updated: time()
	}, 0644);

	let cmd = sprintf(
		'/usr/bin/setsid /usr/libexec/meshpair-client %s %s %d %s %s %s %s %s </dev/null >/dev/null 2>&1 &',
		mode, ssid, freq, (mode == 'pin' ? pin : '000000'), ip_mode,
		(length(sip) ? sip : '""'), (length(smask) ? smask : '255.255.255.0'), (length(sgw) ? sgw : '""')
	);
	system(cmd);

	out_json({ ok: true, mode: mode, ssid: ssid });
}

function handle_join_node() {
	let args = read_stdin_json();
	let cfg = cursor();
	let cap = check_has_mesh();
	if (!cap.ready) {
		out_json({ ok: false, error: '本機尚未安裝 wpad-mesh-openssl，無法加入 802.11s Mesh' });
		return;
	}

	let parsed = parse_pairing_code(args.code);
	if (!parsed.ok) {
		out_json(parsed);
		return;
	}
	let d = parsed.data;

	let prev_role = lc('' + (cfg.get('meshsetup', 'main', 'role') ?? 'off'));
	let ip_mode = lc(trim('' + (args.ip_mode ?? cfg.get('meshsetup', 'main', 'ip_mode') ?? 'dhcp')));
	if (ip_mode != 'dhcp' && ip_mode != 'static') ip_mode = 'dhcp';
	let sip = trim('' + (args.static_ip ?? cfg.get('meshsetup', 'main', 'static_ip') ?? ''));
	let smask = trim('' + (args.static_mask ?? cfg.get('meshsetup', 'main', 'static_mask') ?? '255.255.255.0'));
	let sgw = trim('' + (args.static_gw ?? cfg.get('meshsetup', 'main', 'static_gw') ?? ''));
	if (ip_mode == 'static' && (!valid_ipv4(sip) || !valid_ipv4(smask) || !valid_ipv4(sgw))) {
		out_json({ ok: false, error: '請輸入正確的副機固定管理 IP、子網路遮罩與主路由器閘道' });
		return;
	}

	let w = discover_wireless(cfg);
	if (!w.r5) {
		out_json({ ok: false, error: '找不到 5G 無線介面' });
		return;
	}

	// Save persistent pre-Mesh backup in flash (survives reboot!) only on first join;
	// use /tmp/meshsetup-prev for subsequent resyncs so the original standalone config is preserved.
	if (prev_role != 'node' && !fs.access(BACKUP_DIR + '/wireless')) {
		system('mkdir -p ' + BACKUP_DIR + ' && cp -f /etc/config/wireless /etc/config/network /etc/config/dhcp /etc/config/firewall /etc/config/system ' + BACKUP_DIR + '/ 2>/dev/null || true');
	} else {
		system('mkdir -p ' + PREV_DIR + ' && cp -f /etc/config/wireless /etc/config/network /etc/config/dhcp /etc/config/firewall /etc/config/system /etc/config/meshsetup ' + PREV_DIR + '/ 2>/dev/null || true');
	}

	// Optional: sync Master root password hash ONLY if this satellite currently has no password
	let pw_synced = false;
	if (length('' + (args.root_hash ?? '')))
		pw_synced = sync_root_hash_if_blank(args.root_hash);

	// 1. Auto-assign unique hostname if still generic
	let cur_host = 'ImmortalWrt';
	let sys_sec = null;
	cfg.foreach('system', 'system', (s) => {
		if (!sys_sec) {
			sys_sec = s['.name'];
			if (s.hostname) cur_host = '' + s.hostname;
		}
	});
	let new_host = cur_host;
	let lc_host = lc(cur_host);
	if (sys_sec && (!length(cur_host) || lc_host == 'immortalwrt' || lc_host == 'openwrt')) {
		let mac = get_lan_mac();
		let tag = length(mac) >= 5 ? uc(replace(substr(mac, length(mac) - 5), ':', '')) : uc(random_alnum(4));
		new_host = 'Mesh-Node-' + tag;
		if (!cfg.get('meshsetup', 'main'))
			cfg.set('meshsetup', 'main', 'main');
		if (!length('' + (cfg.get('meshsetup', 'main', 'orig_hostname') ?? '')))
			cfg.set('meshsetup', 'main', 'orig_hostname', cur_host);
		cfg.set('system', sys_sec, 'hostname', new_host);
		cfg.commit('system');
	}

	// 2. Convert Satellite to clean DSA Dumb AP (dynamically bridges real WAN port + enables STP)
	let wan_dev = get_real_wan_device(cfg);
	if (!cfg.get('meshsetup', 'main'))
		cfg.set('meshsetup', 'main', 'main');
	if (length(wan_dev))
		cfg.set('meshsetup', 'main', 'orig_wan_dev', wan_dev);

	set_br_lan_wan_port(cfg, true, wan_dev);
	set_br_lan_stp(cfg, true, 32768);
	if (cfg.get('network', 'wan')) cfg.set('network', 'wan', 'disabled', '1');
	if (cfg.get('network', 'wan6')) cfg.set('network', 'wan6', 'disabled', '1');
	cfg.delete('network', 'wwan');
	cfg.delete('network', 'repeater');

	if (ip_mode == 'static') {
		cfg.set('network', 'lan', 'proto', 'static');
		cfg.set('network', 'lan', 'ipaddr', sip);
		cfg.set('network', 'lan', 'netmask', smask);
		cfg.set('network', 'lan', 'gateway', sgw);
		cfg.set('network', 'lan', 'peerdns', '0');
		cfg.set('network', 'lan', 'dns', [ '1.1.1.1', '8.8.8.8' ]);
	} else {
		cfg.set('network', 'lan', 'proto', 'dhcp');
		cfg.delete('network', 'lan', 'ipaddr');
		cfg.delete('network', 'lan', 'netmask');
		cfg.delete('network', 'lan', 'gateway');
		cfg.delete('network', 'lan', 'dns');
		cfg.delete('network', 'lan', 'peerdns');
	}
	cfg.commit('network');

	cfg.set('dhcp', 'lan', 'ignore', '1');
	cfg.set('dhcp', 'lan', 'ra', 'disabled');
	cfg.set('dhcp', 'lan', 'dhcpv6', 'disabled');
	let d_addrs = cfg.get('dhcp', '@dnsmasq[0]', 'address');
	if (type(d_addrs) == 'array') {
		let kept = [];
		for (let a in d_addrs) {
			if (substr('' + a, 0, 3) != '/#/') push(kept, a);
		}
		if (length(kept)) cfg.set('dhcp', '@dnsmasq[0]', 'address', kept);
		else cfg.delete('dhcp', '@dnsmasq[0]', 'address');
	} else if (type(d_addrs) == 'string' && substr(d_addrs, 0, 3) == '/#/') {
		cfg.delete('dhcp', '@dnsmasq[0]', 'address');
	}
	cfg.commit('dhcp');

	if (cfg.get('uhttpd', 'main', 'error_page') == '/cgi-bin/portal') {
		cfg.delete('uhttpd', 'main', 'error_page');
		cfg.commit('uhttpd');
	}

	set_lan_zone_clean(cfg);
	cfg.commit('firewall');
	set_umdns_lan(cfg);

	// 3. Configure 5G radio to match Master non-DFS channel & htmode + create 802.11s mesh_5g
	cfg.delete('wireless', 'qs_wwan_sta');
	cfg.set('wireless', w.r5, 'country', d.cc);
	cfg.set('wireless', w.r5, 'disabled', '0');
	cfg.set('wireless', w.r5, 'channel', d.ch);
	cfg.set('wireless', w.r5, 'htmode', d.ht);
	if (w.r24) {
		cfg.set('wireless', w.r24, 'country', d.cc);
		cfg.set('wireless', w.r24, 'disabled', '0');
		cfg.set('wireless', w.r24, 'channel', 'auto');
	}

	if (!cfg.get('wireless', 'mesh_5g'))
		cfg.set('wireless', 'mesh_5g', 'wifi-iface');
	cfg.set('wireless', 'mesh_5g', 'device', w.r5);
	cfg.set('wireless', 'mesh_5g', 'mode', 'mesh');
	cfg.set('wireless', 'mesh_5g', 'mesh_id', d.id);
	cfg.set('wireless', 'mesh_5g', 'mesh_fwding', '1');
	cfg.set('wireless', 'mesh_5g', 'mesh_rssi_threshold', '0');
	cfg.set('wireless', 'mesh_5g', 'network', 'lan');
	cfg.set('wireless', 'mesh_5g', 'encryption', 'sae');
	cfg.set('wireless', 'mesh_5g', 'key', d.mk);
	cfg.set('wireless', 'mesh_5g', 'disabled', '0');

	// 4. Sync AP SSID / password / encryption / 802.11r (PSK & SAE) + 802.11k/v
	let sync_ap = (sec, ssid, domain) => {
		if (!sec || !length(ssid)) return;
		let name = sec['.name'];
		let is_sae = (d.en == 'sae' || d.en == 'sae-mixed');
		cfg.set('wireless', name, 'disabled', '0');
		cfg.set('wireless', name, 'network', 'lan');
		cfg.set('wireless', name, 'ssid', ssid);
		cfg.set('wireless', name, 'encryption', d.en);
		if (d.en == 'sae-mixed')
			cfg.set('wireless', name, 'ieee80211w', '1');
		else if (d.en == 'sae')
			cfg.set('wireless', name, 'ieee80211w', '2');
		else
			cfg.delete('wireless', name, 'ieee80211w');
		if (d.en == 'none' || !length(d.wk)) {
			cfg.delete('wireless', name, 'key');
			cfg.delete('wireless', name, 'ieee80211r');
		} else {
			cfg.set('wireless', name, 'key', d.wk);
			cfg.set('wireless', name, 'ieee80211r', '1');
			cfg.set('wireless', name, 'ft_over_ds', '0');
			cfg.set('wireless', name, 'mobility_domain', domain);
			if (is_sae) {
				cfg.set('wireless', name, 'ft_psk_generate_local', '0');
				cfg.set('wireless', name, 'reassociation_deadline', '20000');
			} else {
				cfg.set('wireless', name, 'ft_psk_generate_local', '1');
				cfg.delete('wireless', name, 'reassociation_deadline');
			}
		}
		cfg.set('wireless', name, 'ieee80211k', '1');
		cfg.set('wireless', name, 'bss_transition', '1');
	};
	sync_ap(w.if5, d.s5, '4f57');
	sync_ap(w.if24, d.mg ? d.s5 : (length(d.s2) ? d.s2 : (d.s5 + '-2.4G')), d.mg ? '4f57' : '4f58');
	cfg.commit('wireless');

	cfg.set('meshsetup', 'main', 'role', 'node');
	cfg.set('meshsetup', 'main', 'mesh_id', d.id);
	cfg.set('meshsetup', 'main', 'mesh_key', d.mk);
	cfg.set('meshsetup', 'main', 'channel', d.ch);
	cfg.set('meshsetup', 'main', 'htmode', d.ht);
	cfg.set('meshsetup', 'main', 'ip_mode', ip_mode);
	if (length(d.mm))
		cfg.set('meshsetup', 'main', 'master_mac', d.mm);
	if (ip_mode == 'static') {
		cfg.set('meshsetup', 'main', 'static_ip', sip);
		cfg.set('meshsetup', 'main', 'static_mask', smask);
		cfg.set('meshsetup', 'main', 'static_gw', sgw);
	} else {
		cfg.delete('meshsetup', 'main', 'static_ip');
		cfg.delete('meshsetup', 'main', 'static_mask');
		cfg.delete('meshsetup', 'main', 'static_gw');
	}
	cfg.commit('meshsetup');

	if (fs.access('/etc/config/quicksetup')) {
		if (!cfg.get('quicksetup', 'main'))
			cfg.set('quicksetup', 'main', 'main');
		cfg.set('quicksetup', 'main', 'completed', '1');
		cfg.set('quicksetup', 'main', 'op_mode', 'ap');
		cfg.commit('quicksetup');
	}

	let is_resync = (prev_role == 'node' && !args.force_net_restart);
	let cmds = [];
	if (new_host != cur_host)
		push(cmds, '/etc/init.d/system reload >/dev/null 2>&1');

	if (is_resync) {
		push(cmds, '[ -w /sys/class/net/br-lan/bridge/stp_state ] && echo 1 > /sys/class/net/br-lan/bridge/stp_state');
		push(cmds, '[ -w /sys/class/net/br-lan/bridge/forward_delay ] && echo 400 > /sys/class/net/br-lan/bridge/forward_delay');
		push(cmds, '[ -w /sys/class/net/br-lan/bridge/priority ] && echo 32768 > /sys/class/net/br-lan/bridge/priority');
		push(cmds, '/sbin/wifi reload >/dev/null 2>&1');
		if (fs.access('/etc/init.d/umdns'))
			push(cmds, '/etc/init.d/umdns restart >/dev/null 2>&1');
	} else {
		push(cmds, '/etc/init.d/uhttpd restart >/dev/null 2>&1');
		push(cmds, '/etc/init.d/network restart >/dev/null 2>&1');
		push(cmds, '/etc/init.d/dnsmasq restart >/dev/null 2>&1');
		push(cmds, '/etc/init.d/odhcpd restart >/dev/null 2>&1');
		push(cmds, '/etc/init.d/firewall reload >/dev/null 2>&1');
		push(cmds, '/sbin/wifi reload >/dev/null 2>&1');
		if (fs.access('/etc/init.d/relayd')) {
			push(cmds, '/etc/init.d/relayd stop >/dev/null 2>&1');
			push(cmds, '/etc/init.d/relayd disable >/dev/null 2>&1');
		}
		if (fs.access('/etc/init.d/umdns')) {
			push(cmds, '/etc/init.d/umdns enable >/dev/null 2>&1');
			push(cmds, '/etc/init.d/umdns restart >/dev/null 2>&1');
		}
	}

	if (fs.access('/etc/init.d/meshsetup-daemon')) {
		push(cmds, '/etc/init.d/meshsetup-daemon enable >/dev/null 2>&1');
		push(cmds, '/etc/init.d/meshsetup-daemon restart >/dev/null 2>&1');
	}

	// Arm 180s auto-rollback watchdog before switching network/wifi
	write_json_file(ROLLBACK_FILE, {
		armed: true,
		mode: is_resync ? 'sync' : 'join',
		deadline: time() + 180,
		prev_dir: is_resync ? PREV_DIR : BACKUP_DIR
	}, 0600);

	let script = '#!/bin/sh\nsleep 2\nlogger -t meshsetup "joining mesh (node, resync=' + (is_resync ? '1' : '0') + ')"\n' + join('\n', cmds) + '\nlogger -t meshsetup "join reloads done"\nrm -f /tmp/mesh-reload.sh\n';
	fs.writefile('/tmp/mesh-reload.sh', script);
	system('/usr/bin/setsid /bin/sh /tmp/mesh-reload.sh </dev/null >/dev/null 2>&1 &');

	out_json({
		ok: true,
		role: 'node',
		resync: is_resync,
		pw_synced: pw_synced,
		hostname: new_host,
		mesh_id: d.id,
		channel: d.ch,
		htmode: d.ht,
		ssid5: d.s5,
		ip_mode: ip_mode,
		static_ip: (ip_mode == 'static') ? sip : ''
	});
}

function handle_leave() {
	let cfg = cursor();
	let prev_role = lc('' + (cfg.get('meshsetup', 'main', 'role') ?? 'off'));

	if (prev_role == 'master')
		system('/usr/libexec/meshpair-master stop >/dev/null 2>&1 || true');

	fs.unlink(ROLLBACK_FILE);
	fs.unlink(SYNC_STATUS_FILE);
	fs.unlink(CHAN_PLAN_FILE);

	if (prev_role == 'node' && fs.access(BACKUP_DIR + '/wireless')) {
		// Restore exact pre-Mesh configuration from persistent flash backup
		let script = '#!/bin/sh\nsleep 2\nlogger -t meshsetup "leaving mesh -> restoring persistent backup"\ncp -f ' + BACKUP_DIR + '/* /etc/config/ 2>/dev/null || true\nrm -rf ' + BACKUP_DIR + '\nuci -q set meshsetup.main.role=off\nuci -q delete meshsetup.main.master_mac\nuci -q delete meshsetup.main.sync_rev\nuci -q commit meshsetup\nif [ -f /etc/config/quicksetup ]; then uci -q set quicksetup.main.op_mode=router; uci -q commit quicksetup; fi\n[ -x /etc/init.d/meshsetup-daemon ] && /etc/init.d/meshsetup-daemon restart >/dev/null 2>&1\n/etc/init.d/system reload >/dev/null 2>&1\n/etc/init.d/network restart >/dev/null 2>&1\n/etc/init.d/dnsmasq restart >/dev/null 2>&1\n/etc/init.d/odhcpd restart >/dev/null 2>&1\n/etc/init.d/firewall reload >/dev/null 2>&1\n/sbin/wifi reload >/dev/null 2>&1\nrm -f /tmp/mesh-reload.sh\n';
		fs.writefile('/tmp/mesh-reload.sh', script);
		system('/usr/bin/setsid /bin/sh /tmp/mesh-reload.sh </dev/null >/dev/null 2>&1 &');
		out_json({ ok: true, prev_role: prev_role, restored_router: true, restored_backup: true });
		return;
	}

	cfg.delete('wireless', 'mesh_5g');
	cfg.commit('wireless');

	if (!cfg.get('meshsetup', 'main'))
		cfg.set('meshsetup', 'main', 'main');
	cfg.set('meshsetup', 'main', 'role', 'off');
	cfg.delete('meshsetup', 'main', 'master_mac');
	cfg.commit('meshsetup');

	let cmds = [ '/sbin/wifi reload >/dev/null 2>&1' ];

	if (prev_role == 'node') {
		let wan_dev = get_real_wan_device(cfg);
		set_br_lan_wan_port(cfg, false, wan_dev);
		set_br_lan_stp(cfg, false);
		cfg.set('network', 'lan', 'proto', 'static');
		cfg.set('network', 'lan', 'ipaddr', '192.168.1.1');
		cfg.set('network', 'lan', 'netmask', '255.255.255.0');
		cfg.delete('network', 'lan', 'gateway');
		cfg.delete('network', 'lan', 'dns');
		cfg.delete('network', 'lan', 'peerdns');
		if (cfg.get('network', 'wan')) {
			if (length(wan_dev))
				cfg.set('network', 'wan', 'device', wan_dev);
			cfg.delete('network', 'wan', 'disabled');
		}
		if (cfg.get('network', 'wan6'))
			cfg.delete('network', 'wan6', 'disabled');
		cfg.commit('network');

		cfg.delete('dhcp', 'lan', 'ignore');
		cfg.set('dhcp', 'lan', 'ra', 'server');
		cfg.set('dhcp', 'lan', 'dhcpv6', 'server');
		cfg.commit('dhcp');

		let sys_sec = null;
		let cur_host = '';
		cfg.foreach('system', 'system', (s) => {
			if (!sys_sec) {
				sys_sec = s['.name'];
				cur_host = '' + (s.hostname ?? '');
			}
		});
		if (sys_sec && substr(cur_host, 0, 10) == 'Mesh-Node-') {
			let orig_host = trim('' + (cfg.get('meshsetup', 'main', 'orig_hostname') ?? ''));
			cfg.set('system', sys_sec, 'hostname', length(orig_host) ? orig_host : 'ImmortalWrt');
			cfg.commit('system');
		}

		if (fs.access('/etc/config/quicksetup')) {
			cfg.set('quicksetup', 'main', 'op_mode', 'router');
			cfg.commit('quicksetup');
		}

		cmds = [
			'/etc/init.d/system reload >/dev/null 2>&1',
			'/etc/init.d/network restart >/dev/null 2>&1',
			'/etc/init.d/dnsmasq restart >/dev/null 2>&1',
			'/etc/init.d/odhcpd restart >/dev/null 2>&1',
			'/etc/init.d/firewall reload >/dev/null 2>&1',
			'/sbin/wifi reload >/dev/null 2>&1'
		];
	}

	let script = '#!/bin/sh\nsleep 2\nlogger -t meshsetup "leaving mesh (prev=' + prev_role + ')"\n' + join('\n', cmds) + '\nrm -f /tmp/mesh-reload.sh\n';
	fs.writefile('/tmp/mesh-reload.sh', script);
	system('/usr/bin/setsid /bin/sh /tmp/mesh-reload.sh </dev/null >/dev/null 2>&1 &');

	out_json({ ok: true, prev_role: prev_role, restored_router: (prev_role == 'node') });
}

function handle_confirm_rollback() {
	fs.unlink(ROLLBACK_FILE);
	out_json({ ok: true });
}

function handle_trigger_rollback() {
	let rb = read_json_file(ROLLBACK_FILE);
	let prev_dir = (type(rb) == 'object' && length('' + (rb.prev_dir ?? ''))) ? ('' + rb.prev_dir) : BACKUP_DIR;
	let mode = (type(rb) == 'object' && length('' + (rb.mode ?? ''))) ? ('' + rb.mode) : 'join';
	if (!fs.access(prev_dir + '/wireless')) {
		out_json({ ok: false, error: '找不到可還原的舊設定備份' });
		return;
	}
	fs.unlink(ROLLBACK_FILE);
	let reload_cmd = (mode == 'join')
		? '/etc/init.d/system reload >/dev/null 2>&1\n/etc/init.d/network restart >/dev/null 2>&1\n/etc/init.d/dnsmasq restart >/dev/null 2>&1\n/etc/init.d/odhcpd restart >/dev/null 2>&1\n/etc/init.d/firewall reload >/dev/null 2>&1\n/sbin/wifi reload >/dev/null 2>&1'
		: '/sbin/wifi reload >/dev/null 2>&1';
	let script = '#!/bin/sh\nsleep 2\nlogger -t meshsetup "manual rollback triggered (mode=' + mode + ')"\ncp -f ' + prev_dir + '/* /etc/config/ 2>/dev/null || true\n' + reload_cmd + '\nrm -f /tmp/mesh-reload.sh\n';
	fs.writefile('/tmp/mesh-reload.sh', script);
	system('/usr/bin/setsid /bin/sh /tmp/mesh-reload.sh </dev/null >/dev/null 2>&1 &');
	out_json({ ok: true, mode: mode });
}

function handle_schedule_channel() {
	let args = read_stdin_json();
	let cfg = cursor();
	let role = lc('' + (cfg.get('meshsetup', 'main', 'role') ?? 'off'));
	if (role != 'master') {
		out_json({ ok: false, error: '僅 Mesh 主機可發起全網頻道切換' });
		return;
	}
	let ch = trim('' + (args.channel ?? ''));
	let allowed = [ '36', '40', '44', '48', '149', '153', '157', '161' ];
	let valid = false;
	for (let a in allowed) {
		if (ch == a) { valid = true; break; }
	}
	if (!valid) {
		out_json({ ok: false, error: '請選擇有效的非 DFS 5G 頻道（36–48 或 149–161）' });
		return;
	}
	let w = discover_wireless(cfg);
	if (!w.r5) {
		out_json({ ok: false, error: '找不到 5G 無線介面' });
		return;
	}
	let ht = '' + (w.radios[w.r5]?.htmode ?? 'HE80');
	if (ht == 'HE160') ht = 'HE80';
	else if (ht == 'VHT160') ht = 'VHT80';

	let delay = 45;
	let switch_at = time() + delay;
	write_json_file(CHAN_PLAN_FILE, {
		target_ch: ch,
		target_ht: ht,
		switch_at: switch_at
	}, 0600);

	let script = '#!/bin/sh\nlogger -t meshsetup "scheduled global 5G channel switch -> Ch ' + ch + ' in ' + delay + 's"\nsleep ' + delay + '\nuci -q set wireless.' + w.r5 + '.channel=' + ch + '\nuci -q set wireless.' + w.r5 + '.htmode=' + ht + '\nuci -q commit wireless\nuci -q set meshsetup.main.channel=' + ch + '\nuci -q set meshsetup.main.htmode=' + ht + '\nuci -q commit meshsetup\nrm -f ' + CHAN_PLAN_FILE + '\n/sbin/wifi reload ' + w.r5 + ' >/dev/null 2>&1\nrm -f /tmp/mesh-chan-switch.sh\n';
	fs.writefile('/tmp/mesh-chan-switch.sh', script);
	system('/usr/bin/setsid /bin/sh /tmp/mesh-chan-switch.sh </dev/null >/dev/null 2>&1 &');

	out_json({ ok: true, target_ch: ch, target_ht: ht, switch_in: delay });
}

if (method == 'status')
	handle_status();
else if (method == 'enable_master')
	handle_enable_master();
else if (method == 'join_node')
	handle_join_node();
else if (method == 'leave')
	handle_leave();
else if (method == 'start_pair')
	handle_start_pair();
else if (method == 'stop_pair')
	handle_stop_pair();
else if (method == 'approve_pair')
	handle_decide_pair('approved');
else if (method == 'reject_pair')
	handle_decide_pair('rejected');
else if (method == 'scan_masters')
	handle_scan_masters();
else if (method == 'auto_join')
	handle_auto_join();
else if (method == 'confirm_rollback')
	handle_confirm_rollback();
else if (method == 'trigger_rollback')
	handle_trigger_rollback();
else if (method == 'schedule_channel')
	handle_schedule_channel();
else
	out_json({ ok: false, error: 'unknown method' });
