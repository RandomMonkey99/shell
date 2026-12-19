#!/usr/bin/env lua

local CONFIG_PATH = os.getenv("HOME") .. "/.config/hypr/modules/variables.lua"

local function escape_str(s)
	return s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r")
end

local function to_json(val)
	local t = type(val)
	if t == "string" then
		return '"' .. escape_str(val) .. '"'
	elseif t == "number" or t == "boolean" then
		return tostring(val)
	elseif t == "table" then
		local parts = {}
		for k, v in pairs(val) do
			if type(v) ~= "function" then
				table.insert(parts, '"' .. escape_str(tostring(k)) .. '":' .. to_json(v))
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

local function parse_json(str)
	local lua_tbl = str:gsub('"(.-)"%s*:', '["%1"]='):gsub("%[", "{"):gsub("%]", "}")
	local fn, err = load("return " .. lua_tbl, "json", "t", {})
	if not fn then
		error("JSON parse error: " .. tostring(err))
	end
	return fn()
end

local mode = arg[1]

if mode == "read" then
	local ok, cfg = pcall(dofile, CONFIG_PATH)
	if not ok then
		io.stderr:write("Failed to load variables.lua: " .. tostring(cfg) .. "\n")
		os.exit(1)
	end
	print(to_json(cfg))
elseif mode == "write" then
	local input = io.read("*a")
	local data = parse_json(input)

	-- Keep a single backup of the previous valid file
	local orig = io.open(CONFIG_PATH, "r")
	if orig then
		local content = orig:read("*a")
		orig:close()
		local bak = io.open(CONFIG_PATH .. ".bak", "w")
		if bak then
			bak:write(content)
			bak:close()
		end
	end

	local f = io.open(CONFIG_PATH, "w")
	if not f then
		io.stderr:write("Failed to open variables.lua for writing\n")
		os.exit(1)
	end

	local template = string.format(
		[[return {
	apps = {
		terminal = %q,
		fileManager = %q,
		menu = %q,
		browser = %q,
		editor = %q,
	},
	binds = {
		mainMod = %q,
	},
	layout = {
		layout = %q,
		change_layout = function(self, new_layout)
			self.layout = new_layout
		end,
	},
	appearance = {
		gaps_in = %s,
		gaps_out = %s,
		border_size = %s,
		rounding = %s,
		active_opacity = %s,
		inactive_opacity = %s,
	},
	input = {
		kb_layout = %q,
		kb_variant = %q,
		follow_mouse = %s,
		touchpad = {
			natural_scroll = %s,
		},
	},
	notify = function(text)
		hl.exec_cmd("notify-send " .. text)
	end,
}
]],
		data.apps.terminal,
		data.apps.fileManager,
		data.apps.menu,
		data.apps.browser,
		data.apps.editor,
		data.binds.mainMod,
		data.layout.layout,
		tostring(data.appearance.gaps_in),
		tostring(data.appearance.gaps_out),
		tostring(data.appearance.border_size),
		tostring(data.appearance.rounding),
		tostring(data.appearance.active_opacity),
		tostring(data.appearance.inactive_opacity),
		data.input.kb_layout,
		data.input.kb_variant,
		tostring(data.input.follow_mouse),
		tostring(data.input.touchpad.natural_scroll)
	)

	f:write(template)
	f:close()
	print("OK")
end
