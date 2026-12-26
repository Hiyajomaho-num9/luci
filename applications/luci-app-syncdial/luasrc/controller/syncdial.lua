module("luci.controller.syncdial", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/syncdial") then
		return
	end

	local page
	page = entry({"admin", "network", "syncdial"}, cbi("syncdial"), _("多线多拨"), 103)
	page.dependent = true
	page.acl_depends = { "luci-app-syncdial" }

	page = entry({"admin", "network", "syncdial", "status"}, call("act_status"))
	page.leaf = true

	page = entry({"admin", "network", "macvlan_redial"}, call("redial"), nil)
	page.leaf = true
end

function act_status()
	local uci = require("luci.model.uci").cursor()
	local util = require("luci.util")
	local fs = require("nixio.fs")

	local enabled = (uci:get("syncdial", "config", "enabled") == "1")
	local wannum = tonumber(uci:get("syncdial", "config", "wannum") or "0") or 0
	local dial_type = uci:get("syncdial", "config", "dial_type") or "1"
	if dial_type == "2" then
		wannum = wannum + (tonumber(uci:get("syncdial", "config", "wannum2") or "0") or 0)
	end

	local ips = {}
	local online_cnt = 0
	local addr_out = util.exec("ip -o -4 addr show 2>/dev/null") or ""
	for ifname, ip in addr_out:gmatch("%d+:%s+(pppoe%-vwan%d+)%s+inet%s+([%d%.]+)") do
		online_cnt = online_cnt + 1
		local short = ifname:gsub("^pppoe%-", "")
		ips[#ips + 1] = short .. ": " .. ip
	end
	table.sort(ips)

	local npu_flows = 0
	local flow_path = "/sys/kernel/debug/zx279133-flows-19000000.ethernet"
	if fs.access(flow_path) then
		local wc = util.exec("wc -l < " .. flow_path .. " 2>/dev/null") or "0"
		npu_flows = tonumber(wc:match("%d+") or "0") or 0
	end

	local busy = (fs.access("/var/lock/genwancfg.lock") ~= nil) or (fs.access("/var/lock/pppconnectcheck.lock") ~= nil)

	local resp = {
		enabled = enabled,
		target = wannum,
		num_online = online_cnt,
		ip_summary = (#ips > 0) and table.concat(ips, "  |  ") or "",
		npu_flows = npu_flows,
		busy = busy
	}
	luci.http.prepare_content("application/json")
	luci.http.write_json(resp)
end

function redial()
	os.execute("/bin/pppconnectcheck --force >/dev/null 2>&1 &")
	luci.http.prepare_content("application/json")
	luci.http.write_json({ ok = true })
end
