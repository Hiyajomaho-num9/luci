local uci = require("luci.model.uci").cursor()

local function add_parent_wan_choices(field)
	local seen = {}
	local saved1 = uci:get("syncdial", "config", "saved_1_if")
	if saved1 and saved1 ~= "" then
		field:value(saved1)
		seen[saved1] = true
	end
	uci:foreach("network", "interface", function(sec)
		local name = sec[".name"]
		if not name or seen[name] then
			return
		end
		if name == "loopback" or name == "lan" or name == "wan6" or name == "wanb6" then
			return
		end
		if name:match("^vwan%d+$") or name:match("^zte_") then
			return
		end
		field:value(name)
		seen[name] = true
	end)
end

m = Map("syncdial")
m.title = translate("多线多拨")
m.description = translate("基于独立固定 MAC 的 macvlan 虚拟 WAN 多拨，自动适配 ZX279132/ZX279133 NPU 硬件流表卸载与 MWAN3 负载均衡。")

m:section(SimpleSection).template = "syncdial/syncdial_status"

s = m:section(NamedSection, "config", "syncdial", translate("多拨参数配置"))
s.anonymous = true

o = s:option(Flag, "enabled", translate("启用"))
o.rmempty = false

o = s:option(Flag, "syncon", translate("启用并发多拨 (syncppp)"))
o.description = translate("广东电信等存在 62005000 并发认证互斥的地区请勿勾选；保持不勾选即按 6 秒间隔错峰顺序拨号。")
o.rmempty = false

o = s:option(ListValue, "dial_type", translate("多拨类型"))
o:value("1", translate("单线多拨"))
o:value("2", translate("双线多拨"))
o.rmempty = false

o = s:option(Value, "wanselect", translate("选择外网母接口"))
o.description = translate("先在“网络 -> 接口”中将该接口配好单线 PPPoE 账号密码（如 wan），开启多拨后会自动继承其账号与 VLAN。")
add_parent_wan_choices(o)
o.optional = false
o.rmempty = false

o = s:option(Value, "wannum", translate("虚拟WAN接口数量"))
o.description = translate("G7615 NPU 硬件流表无损上限为 5；请按宽带账号最大可拨路数填写（本机电信上限为 2 路，请填 2）。")
o.datatype = "and(uinteger,range(1,5))"
o.optional = false
o.default = 2

o = s:option(Flag, "bindwan", translate("绑定物理接口"))
o.description = translate("保持不勾选即可自动创建 macvlan 并启用 NPU 硬件卸载。")
o.rmempty = false

o = s:option(Value, "wanselect2", translate("选择第二个外网接口"))
o.description = translate("指定要多拨的第二个外网接口，如 wan2")
add_parent_wan_choices(o)
o.optional = false
o:depends("dial_type", "2")

o = s:option(Value, "wannum2", translate("第二条线虚拟WAN接口数量"))
o.datatype = "and(uinteger,range(1,4))"
o.optional = false
o.default = 1
o:depends("dial_type", "2")

o = s:option(Flag, "bindwan2", translate("第二条线绑定物理接口"))
o.rmempty = false
o:depends("dial_type", "2")

o = s:option(Flag, "dialchk", translate("启用掉线自动重拨检测"))
o.rmempty = false

o = s:option(Value, "dialnum", translate("最低在线接口数量"))
o.description = translate("在线路数低于该值时自动触发重拨（2 路多拨填 2）。")
o.datatype = "and(uinteger,range(1,5))"
o.optional = false
o.default = 2

o = s:option(Value, "dialnum2", translate("第二条线最低在线接口数量"))
o.datatype = "and(uinteger,range(1,4))"
o.optional = false
o.default = 1
o:depends("dial_type", "2")

o = s:option(Value, "dialwait", translate("重拨等待时间（秒）"))
o.description = translate("全部下线发送 PADT 后等待局端 RADIUS 销账的时间，建议 20~30 秒。")
o.datatype = "and(uinteger,min(10))"
o.optional = false
o.default = 25

o = s:option(Flag, "nomwan", translate("不自动配置 MWAN3 负载均衡"))
o.description = translate("默认不勾选，保存时自动生成精简版 MWAN3 均衡策略与 443 粘滞规则。")
o.rmempty = false

o = s:option(DummyValue, "_redial", translate("手动重新拨号"))
o.template = "syncdial/redial_button"
o.width = "20%"

return m
