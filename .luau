--[[
	Jade UI Library v2  -  Luau / Roblox
	* Default window 520x350, auto-fits small screens, full touch support
	* Floating draggable open/close button on mobile
	* Live theme system (presets + custom colors) and config system (tab + top bar)
]]

local Jade = {
	Version = "2.0.0",
	Flags = {},
	Options = {},
	Icons = {},
	Windows = {},
	ConfigFolder = "Jade",
	IncludeTheme = true, -- save theme inside configs
	CurrentTheme = "Jade",
	Notifications = { Enabled = true, Duration = 5, Style = "Normal" },
}

--// Services
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")

local Touch = UIS.TouchEnabled
Jade.Touch = Touch
local ROW = Touch and 40 or 34

--// Themes ---------------------------------------------------------------------
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

Jade.Themes = {
	Jade = {
		Window = rgb(19, 19, 24), WindowT = 0.12, Panel = rgb(27, 27, 31), PanelT = 0.05, Popup = rgb(30, 30, 36),
		Text = rgb(244, 244, 247), Dim = rgb(157, 157, 168), Accent = rgb(233, 233, 238), OnAccent = rgb(19, 19, 24),
		Tint = rgb(255, 255, 255), CardT = 0.965, ControlT = 0.92, BorderT = 0.92,
	},
	Midnight = {
		Window = rgb(11, 14, 28), WindowT = 0.1, Panel = rgb(16, 20, 38), PanelT = 0.04, Popup = rgb(21, 26, 48),
		Text = rgb(236, 240, 255), Dim = rgb(140, 150, 184), Accent = rgb(96, 134, 255), OnAccent = rgb(255, 255, 255),
		Tint = rgb(255, 255, 255), CardT = 0.96, ControlT = 0.9, BorderT = 0.9,
	},
	Violet = {
		Window = rgb(20, 14, 30), WindowT = 0.1, Panel = rgb(28, 20, 42), PanelT = 0.04, Popup = rgb(36, 27, 54),
		Text = rgb(246, 240, 255), Dim = rgb(164, 148, 190), Accent = rgb(168, 120, 255), OnAccent = rgb(255, 255, 255),
		Tint = rgb(255, 255, 255), CardT = 0.96, ControlT = 0.9, BorderT = 0.9,
	},
	Rose = {
		Window = rgb(26, 14, 20), WindowT = 0.1, Panel = rgb(35, 20, 28), PanelT = 0.04, Popup = rgb(44, 26, 36),
		Text = rgb(255, 240, 245), Dim = rgb(192, 150, 166), Accent = rgb(255, 105, 150), OnAccent = rgb(255, 255, 255),
		Tint = rgb(255, 255, 255), CardT = 0.96, ControlT = 0.9, BorderT = 0.9,
	},
	Emerald = {
		Window = rgb(11, 22, 19), WindowT = 0.1, Panel = rgb(16, 30, 26), PanelT = 0.04, Popup = rgb(21, 39, 33),
		Text = rgb(236, 255, 247), Dim = rgb(138, 180, 163), Accent = rgb(60, 220, 150), OnAccent = rgb(8, 24, 18),
		Tint = rgb(255, 255, 255), CardT = 0.96, ControlT = 0.9, BorderT = 0.9,
	},
	Amoled = {
		Window = rgb(0, 0, 0), WindowT = 0, Panel = rgb(10, 10, 10), PanelT = 0, Popup = rgb(18, 18, 18),
		Text = rgb(255, 255, 255), Dim = rgb(150, 150, 150), Accent = rgb(255, 255, 255), OnAccent = rgb(0, 0, 0),
		Tint = rgb(255, 255, 255), CardT = 0.96, ControlT = 0.9, BorderT = 0.9,
	},
	Light = {
		Window = rgb(236, 236, 242), WindowT = 0.04, Panel = rgb(249, 249, 252), PanelT = 0, Popup = rgb(255, 255, 255),
		Text = rgb(24, 24, 32), Dim = rgb(106, 106, 122), Accent = rgb(40, 40, 52), OnAccent = rgb(255, 255, 255),
		Tint = rgb(0, 0, 0), CardT = 0.96, ControlT = 0.92, BorderT = 0.88,
	},
}
Jade.ThemeOrder = { "Jade", "Midnight", "Violet", "Rose", "Emerald", "Amoled", "Light" }

local Theme = {}
for k, v in pairs(Jade.Themes.Jade) do Theme[k] = v end
Jade.Theme = Theme

local THEME_COLORS = { "Window", "Panel", "Popup", "Text", "Dim", "Accent", "OnAccent", "Tint" }
local THEME_NUMBERS = { "WindowT", "PanelT", "CardT", "ControlT", "BorderT" }

local FontSemi = Font.fromEnum(Enum.Font.GothamMedium)
local FontBold = Font.fromEnum(Enum.Font.GothamBold)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- Theme tokens: K.Panel in a create() prop binds that prop to Theme.Panel for life
local K = setmetatable({}, { __index = function(_, key) return { __t = key } end })
local bound = {}      -- { inst, prop, key }
local refreshers = {} -- { inst, fn }
local themeListeners = {}

local function onTheme(inst, fn)
	table.insert(refreshers, { inst = inst, fn = fn })
end

local function alive(inst)
	return inst.Parent ~= nil and inst:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
end

function Jade:_applyTheme()
	for i = #bound, 1, -1 do
		local b = bound[i]
		if not alive(b.inst) then
			table.remove(bound, i)
		else
			pcall(function() b.inst[b.prop] = Theme[b.key] end)
		end
	end
	for i = #refreshers, 1, -1 do
		local r = refreshers[i]
		if not alive(r.inst) then table.remove(refreshers, i) else pcall(r.fn) end
	end
	for _, fn in ipairs(themeListeners) do pcall(fn) end
end

function Jade:SetTheme(t)
	if type(t) == "string" then
		local name = t
		t = Jade.Themes[name]
		if t then Jade.CurrentTheme = name end
	else
		Jade.CurrentTheme = "Custom"
	end
	if type(t) ~= "table" then return false end
	for k, v in pairs(t) do
		if Theme[k] ~= nil then Theme[k] = v end
	end
	Jade:_applyTheme()
	return true
end

function Jade:SetThemeColor(key, value)
	if Theme[key] == nil then return end
	Theme[key] = value
	Jade:_applyTheme()
end

function Jade:_themeData()
	local out = {}
	for _, k in ipairs(THEME_COLORS) do
		local c = Theme[k]
		out[k] = { c.R, c.G, c.B }
	end
	for _, k in ipairs(THEME_NUMBERS) do out[k] = Theme[k] end
	return out
end

function Jade:_loadThemeData(d)
	if type(d) ~= "table" then return end
	local t = {}
	for _, k in ipairs(THEME_COLORS) do
		if type(d[k]) == "table" then t[k] = Color3.new(d[k][1], d[k][2], d[k][3]) end
	end
	for _, k in ipairs(THEME_NUMBERS) do
		if type(d[k]) == "number" then t[k] = d[k] end
	end
	Jade:SetTheme(t)
end

--// Helpers --------------------------------------------------------------------
local function def(p, k, v) if p[k] == nil then p[k] = v end end

local function create(class, props, children)
	local inst = Instance.new(class)
	local p = props or {}
	if class == "TextButton" or class == "TextLabel" or class == "TextBox" then
		def(p, "FontFace", FontSemi)
		def(p, "TextSize", 13)
		def(p, "BackgroundTransparency", 1)
		def(p, "TextColor3", K.Text)
		if class == "TextButton" then
			def(p, "AutoButtonColor", false)
			def(p, "Text", "")
		elseif class == "TextBox" then
			def(p, "ClearTextOnFocus", false)
		end
	elseif class == "ImageLabel" or class == "ImageButton" then
		def(p, "BackgroundTransparency", 1)
	end
	if inst:IsA("GuiObject") then inst.BorderSizePixel = 0 end
	local parent
	for k, v in pairs(p) do
		if k == "Parent" then
			parent = v
		elseif type(v) == "table" and v.__t then
			table.insert(bound, { inst = inst, prop = k, key = v.__t })
			inst[k] = Theme[v.__t]
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do c.Parent = inst end
	inst.Parent = parent
	return inst
end

local function corner(inst, r)
	return create("UICorner", { CornerRadius = UDim.new(0, r), Parent = inst })
end

local function stroke(inst, transparency)
	return create("UIStroke", {
		Color = K.Tint, Transparency = transparency or K.BorderT,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = inst,
	})
end

local function pad(inst, t, r, b, l)
	return create("UIPadding", {
		PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t), PaddingLeft = UDim.new(0, l or r or t), Parent = inst,
	})
end

local function list(inst, padding, dir, halign, valign)
	return create("UIListLayout", {
		Padding = UDim.new(0, padding or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = dir or Enum.FillDirection.Vertical,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top, Parent = inst,
	})
end

local function tween(inst, props, t)
	local tw = TweenService:Create(inst, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function isPress(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
	return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end

-- press + drag helper. Locks the parent ScrollingFrame while dragging (touch scrolling fix).
local function dragify(frame, cb, onEnd)
	frame.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		local sf = frame:FindFirstAncestorWhichIsA("ScrollingFrame")
		local was = sf and sf.ScrollingEnabled
		if sf then sf.ScrollingEnabled = false end
		cb(input)
		local moveC, endC
		moveC = UIS.InputChanged:Connect(function(i)
			if isMove(i) then cb(i) end
		end)
		endC = UIS.InputEnded:Connect(function(i)
			if isPress(i) then
				moveC:Disconnect()
				endC:Disconnect()
				if sf and sf.Parent then sf.ScrollingEnabled = was end
				if onEnd then onEnd() end
			end
		end)
	end)
end

local function chevron(parent, key)
	local holder = create("Frame", {
		Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5),
	})
	local function arm(rot, dx)
		local f = create("Frame", {
			Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, dx, 0.5, 0),
			Size = UDim2.fromOffset(6, 1.5), Rotation = rot, BackgroundColor3 = K[key or "Dim"],
		})
		corner(f, 1)
	end
	arm(45, -2)
	arm(-45, 2)
	return holder
end

local LUCIDE_URL = "https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua"
local lucide, lucideTried

local function getLucide()
	if lucideTried then return lucide end
	lucideTried = true
	pcall(function()
		lucide = loadstring(game:HttpGet(LUCIDE_URL))()
	end)
	return lucide
end

-- number / "123" / "rbxassetid://123" / url / local file in the executor workspace -> image string
local function resolveImage(v)
	if v == nil or v == false then return nil end
	if type(v) == "number" then return "rbxassetid://" .. v end
	if type(v) ~= "string" or v == "" then return nil end
	if v:find("^rbxasset") or v:find("^http") then return v end
	if v:find("^%d+$") then return "rbxassetid://" .. v end
	if typeof(isfile) == "function" and typeof(getcustomasset) == "function" then
		local ok, res = pcall(function()
			if isfile(v) then return getcustomasset(v) end
		end)
		if ok and res then return res end
	end
	return nil
end

-- icon can be: a Lucide name ("crosshair", "user", "globe"...), an asset id, or Jade.Icons[name]
local function makeIcon(parent, icon, size, pos)
	if not icon then return nil end
	local ref = Jade.Icons[icon] or icon
	local props = {
		Parent = parent, ImageColor3 = Theme.Dim, Size = UDim2.fromOffset(size, size),
		Position = pos, AnchorPoint = Vector2.new(0, 0.5),
	}
	local img = resolveImage(ref)
	if img then
		props.Image = img
	elseif type(icon) == "string" then
		local L = getLucide()
		if L then
			local name = icon:lower():gsub("^lucide[:%-]", ""):gsub("[%s_]", "-")
			local ok, asset = pcall(L.GetAsset, name)
			if ok and asset and asset.Url then
				props.Image = asset.Url
				props.ImageRectSize = asset.ImageRectSize
				props.ImageRectOffset = asset.ImageRectOffset
			end
		end
	end
	if not props.Image then return nil end
	return create("ImageLabel", props)
end

local function guiParent()
	if typeof(gethui) == "function" then
		local ok, r = pcall(gethui)
		if ok and r then return r end
	end
	local ok = pcall(function()
		local t = Instance.new("Folder")
		t.Parent = CoreGui
		t:Destroy()
	end)
	if ok then return CoreGui end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function keyName(k) return k and k.Name or "None" end

--// Config ---------------------------------------------------------------------
local hasFS = typeof(writefile) == "function" and typeof(readfile) == "function"
	and typeof(isfolder) == "function" and typeof(makefolder) == "function"
local memConfigs, memAuto = {}, nil

local function ensureFolder()
	if hasFS and not isfolder(Jade.ConfigFolder) then makefolder(Jade.ConfigFolder) end
end
local function cfgPath(name) return Jade.ConfigFolder .. "/" .. name .. ".json" end
local function cleanName(n) return (tostring(n or ""):gsub("[^%w_%- ]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function Jade:Serialize()
	local out = { flags = {} }
	for flag, obj in pairs(Jade.Options) do
		if obj.Serialize then out.flags[flag] = obj:Serialize() end
	end
	if Jade.IncludeTheme then out.theme = Jade:_themeData() end
	return HttpService:JSONEncode(out)
end

function Jade:Deserialize(json)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(data) ~= "table" then return false end
	local flags = data.flags or data
	if data.theme then Jade:_loadThemeData(data.theme) end
	for flag, v in pairs(flags) do
		local obj = Jade.Options[flag]
		if obj and obj.Load then pcall(obj.Load, obj, v) end
	end
	return true
end

function Jade:ListConfigs()
	local out = {}
	if hasFS and typeof(listfiles) == "function" then
		ensureFolder()
		local ok, files = pcall(listfiles, Jade.ConfigFolder)
		if ok then
			for _, path in ipairs(files) do
				local n = path:match("([^/\\]+)%.json$")
				if n then table.insert(out, n) end
			end
		end
	else
		for n in pairs(memConfigs) do table.insert(out, n) end
	end
	table.sort(out)
	return out
end

function Jade:SaveConfig(name)
	name = cleanName(name)
	if name == "" then return false end
	local json = Jade:Serialize()
	if hasFS then
		ensureFolder()
		writefile(cfgPath(name), json)
	else
		memConfigs[name] = json
	end
	return true
end

function Jade:LoadConfig(name)
	local json
	if hasFS then
		local ok, r = pcall(readfile, cfgPath(name))
		if ok then json = r end
	else
		json = memConfigs[name]
	end
	return json ~= nil and Jade:Deserialize(json)
end

function Jade:DeleteConfig(name)
	if hasFS and typeof(delfile) == "function" then
		pcall(delfile, cfgPath(name))
	else
		memConfigs[name] = nil
	end
end

function Jade:SetAutoload(name)
	if hasFS then
		ensureFolder()
		pcall(writefile, Jade.ConfigFolder .. "/autoload.txt", name or "")
	else
		memAuto = name
	end
end

function Jade:GetAutoload()
	local n
	if hasFS then
		local ok, r = pcall(readfile, Jade.ConfigFolder .. "/autoload.txt")
		if ok then n = r end
	else
		n = memAuto
	end
	n = cleanName(n)
	return n ~= "" and n or nil
end

--// Classes --------------------------------------------------------------------
local Window, Section, Tab, Page, Group = {}, {}, {}, {}, {}
Window.__index, Section.__index, Tab.__index, Page.__index, Group.__index = Window, Section, Tab, Page, Group
local newGroup

--// Popups ---------------------------------------------------------------------
function Window:_closePopup()
	if self.Popup then
		self.Popup:Destroy()
		self.Popup = nil
	end
	self.PopupOwner = nil
	self.PopupPlace = nil
	self.Blocker.Visible = false
end

-- All geometry here is in the scaled "virtual" space of the root frame.
function Window:_popup(anchor, width, height, alignRight)
	self:_closePopup()
	self.Blocker.Visible = true
	local pop = create("Frame", {
		Parent = self.Overlay, BackgroundColor3 = K.Popup, ZIndex = 2, Active = true,
		Size = UDim2.fromOffset(width, height or 0),
		AutomaticSize = height and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
	})
	corner(pop, 8)
	stroke(pop, 0.88)
	self.Popup = pop

	local function place()
		local s = self.Scale
		local ov = self.Overlay.AbsoluteSize / s
		local ap = (anchor.AbsolutePosition - self.Overlay.AbsolutePosition) / s
		local sz2 = anchor.AbsoluteSize / s
		local sz = pop.AbsoluteSize / s
		if sz.X < 1 then sz = Vector2.new(width, height or 120) end
		local x = alignRight and (ap.X + sz2.X - sz.X) or ap.X
		local y = ap.Y + sz2.Y + 6
		if y + sz.Y > ov.Y - 8 then y = math.max(8, ap.Y - sz.Y - 6) end
		x = math.clamp(x, 8, math.max(8, ov.X - sz.X - 8))
		pop.Position = UDim2.fromOffset(x, y)
	end
	place()
	self.PopupPlace = place
	task.spawn(function()
		RunService.RenderStepped:Wait()
		if pop.Parent then place() end
	end)
	return pop
end

--// Color popup ----------------------------------------------------------------
function Window:_colorPopup(anchor, obj)
	local pop = self:_popup(anchor, 196, nil, true)
	self.PopupOwner = obj
	pad(pop, 10)
	list(pop, 8)

	local h, s, v = obj.Value:ToHSV()
	local alpha = obj.Alpha

	local svBox = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = Color3.fromHSV(h, 1, 1), LayoutOrder = 1 })
	corner(svBox, 6)
	local white = create("Frame", { Parent = svBox, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE })
	corner(white, 6)
	create("UIGradient", {
		Parent = white, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
	local black = create("Frame", { Parent = svBox, Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK })
	corner(black, 6)
	create("UIGradient", {
		Parent = black, Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
	})
	local svKnob = create("Frame", {
		Parent = svBox, Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3,
	})
	corner(svKnob, 6)
	create("UIStroke", { Parent = svKnob, Color = WHITE, Thickness = 2 })

	local barH = Touch and 16 or 12
	local hueBar = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, barH), BackgroundColor3 = WHITE, LayoutOrder = 2 })
	corner(hueBar, 6)
	local seq = {}
	for i = 0, 6 do
		table.insert(seq, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(math.min(i / 6, 0.999), 1, 1)))
	end
	create("UIGradient", { Parent = hueBar, Color = ColorSequence.new(seq) })
	local hueKnob = create("Frame", {
		Parent = hueBar, Size = UDim2.fromOffset(6, barH + 4), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE,
	})
	corner(hueKnob, 3)
	create("UIStroke", { Parent = hueKnob, Color = BLACK, Transparency = 0.5 })

	local alphaBar, alphaKnob, alphaFill
	if obj.HasAlpha then
		alphaBar = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, barH), BackgroundColor3 = rgb(70, 70, 76), LayoutOrder = 3 })
		corner(alphaBar, 6)
		alphaFill = create("Frame", { Parent = alphaBar, Size = UDim2.fromScale(1, 1), BackgroundColor3 = obj.Value })
		corner(alphaFill, 6)
		create("UIGradient", {
			Parent = alphaFill, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		})
		alphaKnob = create("Frame", {
			Parent = alphaBar, Size = UDim2.fromOffset(6, barH + 4), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0.5), BackgroundColor3 = WHITE, ZIndex = 3,
		})
		corner(alphaKnob, 3)
		create("UIStroke", { Parent = alphaKnob, Color = BLACK, Transparency = 0.5 })
	end

	local hex = create("TextBox", {
		Parent = pop, Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = K.Tint, BackgroundTransparency = Theme.ControlT,
		TextSize = 12, LayoutOrder = 4, PlaceholderText = "#FFFFFF",
	})
	corner(hex, 6)

	local function refresh(push)
		local c = Color3.fromHSV(h, s, v)
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svKnob.Position = UDim2.fromScale(s, 1 - v)
		hueKnob.Position = UDim2.fromScale(h, 0.5)
		hex.Text = "#" .. c:ToHex():upper()
		if alphaFill then
			alphaFill.BackgroundColor3 = c
			alphaKnob.Position = UDim2.fromScale(alpha, 0.5)
		end
		if push then obj:Set(c, alpha) end
	end
	refresh(false)

	local function rel(frame, input)
		local p, sz = frame.AbsolutePosition, frame.AbsoluteSize
		return math.clamp((input.Position.X - p.X) / sz.X, 0, 1), math.clamp((input.Position.Y - p.Y) / sz.Y, 0, 1)
	end
	dragify(svBox, function(i)
		local x, y = rel(svBox, i)
		s, v = x, 1 - y
		refresh(true)
	end)
	dragify(hueBar, function(i)
		h = math.min((rel(hueBar, i)), 0.999)
		refresh(true)
	end)
	if alphaBar then
		dragify(alphaBar, function(i)
			alpha = (rel(alphaBar, i))
			refresh(true)
		end)
	end
	hex.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, hex.Text)
		if ok and c then h, s, v = c:ToHSV() end
		refresh(true)
	end)
end

--// Swatch (shared by Toggle + ColorPicker) -----------------------------------
local function makeSwatch(window, parent, opts)
	opts = opts or {}
	local obj = {
		Type = "Color", Value = opts.Default or WHITE, Alpha = opts.Alpha or 1,
		HasAlpha = opts.AllowAlpha == true, Callback = opts.Callback,
	}
	local btn = create("TextButton", {
		Parent = parent, Size = Touch and UDim2.fromOffset(34, 20) or UDim2.fromOffset(30, 14),
		BackgroundColor3 = obj.Value, BackgroundTransparency = 0, LayoutOrder = opts.LayoutOrder or 1,
	})
	corner(btn, 4)
	stroke(btn, 0.85)
	obj.Button = btn

	function obj:Set(color, alpha, silent)
		self.Value = color
		if alpha then self.Alpha = alpha end
		btn.BackgroundColor3 = color
		btn.BackgroundTransparency = self.HasAlpha and (1 - self.Alpha) * 0.9 or 0
		if opts.Flag then Jade.Flags[opts.Flag] = color end
		if opts.AlphaFlag then Jade.Flags[opts.AlphaFlag] = self.Alpha end
		if not silent and self.Callback then task.spawn(self.Callback, color, self.Alpha) end
	end
	function obj:Get() return self.Value, self.Alpha end
	function obj:Serialize() return { r = self.Value.R, g = self.Value.G, b = self.Value.B, a = self.Alpha } end
	function obj:Load(d) self:Set(Color3.new(d.r, d.g, d.b), d.a) end

	btn.MouseButton1Click:Connect(function()
		if window.Popup and window.PopupOwner == obj then
			window:_closePopup()
		else
			window:_colorPopup(btn, obj)
		end
	end)
	obj:Set(obj.Value, obj.Alpha, true)
	if opts.Flag then Jade.Options[opts.Flag] = obj end
	return obj
end

--// Group (card) ---------------------------------------------------------------
function newGroup(window, parent, title)
	local card = create("Frame", {
		Parent = parent, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = K.Tint, BackgroundTransparency = K.CardT,
	})
	corner(card, 8)
	stroke(card)
	list(card, 0)
	local g = setmetatable({ Window = window, Card = card, _order = 0, _rows = 0 }, Group)
	if title and title ~= "" then
		g._order = g._order + 1
		local head = create("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = g._order })
		create("TextLabel", {
			Parent = head, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 2), Text = title,
			TextColor3 = K.Dim, TextSize = 11, FontFace = FontBold, TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	return g
end

-- row, right (right-aligned control container), label
function Group:_row(name, height)
	self._order = self._order + 1
	self._rows = self._rows + 1
	local row = create("Frame", {
		Parent = self.Card, Size = UDim2.new(1, 0, 0, height or ROW), BackgroundTransparency = 1, LayoutOrder = self._order,
	})
	if self._rows > 1 then
		create("Frame", {
			Parent = row, Size = UDim2.new(1, -20, 0, 1), Position = UDim2.fromOffset(10, 0),
			BackgroundColor3 = K.Tint, BackgroundTransparency = 0.94,
		})
	end
	local label
	if name then
		label = create("TextLabel", {
			Parent = row, Size = UDim2.new(0.55, -12, 1, 0), Position = UDim2.fromOffset(12, 0), Text = name,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	-- full-row tap target (big touch area); controls sit above it
	local hit = create("TextButton", { Parent = row, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local right = create("Frame", {
		Parent = row, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2,
	})
	list(right, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	return row, right, label, hit
end

local function register(obj, opts)
	if opts.Flag then
		Jade.Options[opts.Flag] = obj
		Jade.Flags[opts.Flag] = obj.Value
		obj.Flag = opts.Flag
	end
end

local function fire(obj, ...)
	if obj.Flag then Jade.Flags[obj.Flag] = obj.Value end
	if obj.Callback then task.spawn(obj.Callback, ...) end
end

local function quiet(obj)
	if obj.Flag then Jade.Flags[obj.Flag] = obj.Value end
end

--// Toggle
function Group:AddToggle(name, opts)
	opts = opts or {}
	local _, right, _, hit = self:_row(name)
	local obj = { Type = "Toggle", Value = opts.Default == true, Callback = opts.Callback }

	if opts.Color then
		obj.Swatch = makeSwatch(self.Window, right, {
			Default = opts.Color, Alpha = opts.ColorAlpha, AllowAlpha = opts.AllowAlpha, Callback = opts.ColorCallback,
			Flag = opts.Flag and (opts.ColorFlag or (opts.Flag .. "_Color")) or opts.ColorFlag,
			AlphaFlag = opts.Flag and (opts.Flag .. "_Alpha") or nil, LayoutOrder = 1,
		})
	end

	local tw, th = Touch and 44 or 36, Touch and 24 or 20
	local track = create("Frame", { Parent = right, Size = UDim2.fromOffset(tw, th), BackgroundColor3 = Theme.Tint, BackgroundTransparency = 0.88, LayoutOrder = 2 })
	corner(track, th / 2)
	local ks = th - 6
	local knob = create("Frame", {
		Parent = track, Size = UDim2.fromOffset(ks, ks), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = Theme.Text,
	})
	corner(knob, ks / 2)

	local function render(animate)
		local t = animate and 0.15 or 0
		local on = obj.Value
		tween(track, { BackgroundColor3 = on and Theme.Accent or Theme.Tint, BackgroundTransparency = on and 0 or 0.88 }, t)
		tween(knob, {
			Position = UDim2.new(0, on and (tw - ks - 3) or 3, 0.5, 0),
			BackgroundColor3 = on and Theme.OnAccent or Theme.Text,
		}, t)
	end
	render(false)
	onTheme(track, function() render(false) end)

	function obj:Set(v, silent)
		self.Value = v == true
		render(true)
		if silent then quiet(self) else fire(self, self.Value) end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(d == true) end

	hit.MouseButton1Click:Connect(function() obj:Set(not obj.Value) end)
	register(obj, opts)
	return obj
end

--// Slider
function Group:AddSlider(name, opts)
	opts = opts or {}
	local min, max = opts.Min or 0, opts.Max or 100
	local inc = opts.Increment or (opts.Decimals and 10 ^ -opts.Decimals) or 1
	local dec = opts.Decimals or (inc < 1 and math.max(0, math.ceil(-math.log10(inc))) or 0)
	local suffix = opts.Suffix or ""
	local row = self:_row(nil, ROW + 14)
	local obj = { Type = "Slider", Value = math.clamp(opts.Default or min, min, max), Callback = opts.Callback }

	create("TextLabel", {
		Parent = row, Size = UDim2.new(0.6, -12, 0, 24), Position = UDim2.fromOffset(12, 3), Text = name, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local valueLbl = create("TextLabel", {
		Parent = row, Size = UDim2.new(0.4, -12, 0, 24), Position = UDim2.new(0.6, 0, 0, 3), TextColor3 = K.Dim,
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12,
	})
	local hit = create("Frame", { Parent = row, Size = UDim2.new(1, -24, 0, Touch and 28 or 22), Position = UDim2.fromOffset(12, ROW - 6), BackgroundTransparency = 1 })
	local track = create("Frame", {
		Parent = hit, Size = UDim2.new(1, 0, 0, 4), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = K.Tint, BackgroundTransparency = 0.88,
	})
	corner(track, 2)
	local fill = create("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = K.Accent })
	corner(fill, 2)
	local ks = Touch and 18 or 12
	local knob = create("Frame", {
		Parent = track, Size = UDim2.fromOffset(ks, ks), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = K.Text,
	})
	corner(knob, ks / 2)

	local function round(v)
		v = math.clamp(math.floor((v - min) / inc + 0.5) * inc + min, min, max)
		return tonumber(string.format("%." .. dec .. "f", v))
	end
	local function render()
		local a = (obj.Value - min) / math.max(max - min, 1e-9)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		valueLbl.Text = string.format("%." .. dec .. "f", obj.Value) .. suffix
	end

	function obj:Set(v, silent)
		self.Value = round(v)
		render()
		if silent then quiet(self) else fire(self, self.Value) end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(tonumber(d) or min) end

	dragify(hit, function(i)
		local a = math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		obj:Set(min + (max - min) * a)
	end)
	render()
	register(obj, opts)
	return obj
end

--// Dropdown (single / multi)
function Group:AddDropdown(name, opts)
	opts = opts or {}
	local win = self.Window
	local multi = opts.Multi == true
	local options = opts.Options or {}
	local _, right, _, hit = self:_row(name)
	local obj = { Type = "Dropdown", Callback = opts.Callback, Options = options, Multi = multi }
	if multi then
		obj.Value = {}
		for _, d in ipairs(opts.Default or {}) do obj.Value[d] = true end
	else
		obj.Value = opts.Default or options[1]
	end

	local box = create("Frame", {
		Parent = right, Size = UDim2.fromOffset(Touch and 118 or 104, Touch and 28 or 24),
		BackgroundColor3 = K.Tint, BackgroundTransparency = K.ControlT,
	})
	corner(box, 6)
	local txt = create("TextLabel", {
		Parent = box, Size = UDim2.new(1, -26, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chev = chevron(box, "Dim")
	chev.Position = UDim2.new(1, -12, 0.5, 0)

	local function display()
		if multi then
			local t = {}
			for _, o in ipairs(obj.Options) do if obj.Value[o] then table.insert(t, o) end end
			txt.Text = #t > 0 and table.concat(t, ", ") or "None"
		else
			txt.Text = obj.Value ~= nil and tostring(obj.Value) or "None"
		end
	end
	display()

	function obj:Set(v, silent)
		if multi then
			self.Value = {}
			if type(v) == "table" then
				for k, val in pairs(v) do
					if type(k) == "number" then self.Value[val] = true elseif val then self.Value[k] = true end
				end
			end
		else
			self.Value = v
		end
		display()
		if silent then quiet(self) else fire(self, self.Value) end
	end
	function obj:Get() return self.Value end
	function obj:SetOptions(opts2)
		self.Options = opts2
		if not multi and self.Value ~= nil and not table.find(opts2, self.Value) then self.Value = nil end
		display()
	end
	function obj:Serialize()
		if multi then
			local t = {}
			for k, v in pairs(self.Value) do if v then table.insert(t, k) end end
			return t
		end
		return self.Value
	end
	function obj:Load(d) self:Set(d) end

	hit.MouseButton1Click:Connect(function()
		if win.Popup and win.PopupOwner == obj then win:_closePopup() return end
		local pop = win:_popup(box, math.max(box.AbsoluteSize.X / win.Scale, 110), nil, true)
		win.PopupOwner = obj
		pad(pop, 4)
		list(pop, 2)
		if #obj.Options == 0 then
			create("TextLabel", { Parent = pop, Size = UDim2.new(1, 0, 0, 26), Text = "No options", TextColor3 = K.Dim, TextSize = 12 })
		end
		for i, o in ipairs(obj.Options) do
			local b = create("TextButton", {
				Parent = pop, Size = UDim2.new(1, 0, 0, Touch and 32 or 26), LayoutOrder = i, BackgroundColor3 = K.Tint, BackgroundTransparency = 1,
			})
			corner(b, 6)
			local lbl = create("TextLabel", {
				Parent = b, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), Text = tostring(o), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			local function selected()
				if multi then return obj.Value[o] == true end
				return obj.Value == o
			end
			local function paint()
				local sel = selected()
				b.BackgroundTransparency = sel and 0.9 or 1
				lbl.TextColor3 = sel and Theme.Text or Theme.Dim
			end
			paint()
			b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = selected() and 0.86 or 0.93 }, 0.1) end)
			b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = selected() and 0.9 or 1 }, 0.1) end)
			b.MouseButton1Click:Connect(function()
				if multi then
					local nv = {}
					for k2, v2 in pairs(obj.Value) do nv[k2] = v2 end
					nv[o] = (not nv[o]) or nil
					obj:Set(nv)
					paint()
				else
					obj:Set(o)
					win:_closePopup()
				end
			end)
		end
	end)
	register(obj, opts)
	return obj
end

--// Segmented
function Group:AddSegmented(name, opts)
	opts = opts or {}
	local options = opts.Options or {}
	local row = self:_row(nil, name and (ROW + 24) or (ROW + 6))
	local obj = { Type = "Segmented", Value = opts.Default or options[1], Callback = opts.Callback }
	if name then
		create("TextLabel", {
			Parent = row, Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 4), Text = name, TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	local bh = Touch and 30 or 26
	local bar = create("Frame", {
		Parent = row, Size = UDim2.new(1, -24, 0, bh), Position = UDim2.fromOffset(12, name and 30 or 6),
		BackgroundColor3 = K.Tint, BackgroundTransparency = K.ControlT,
	})
	corner(bar, 7)
	pad(bar, 2)
	list(bar, 2, Enum.FillDirection.Horizontal)
	local buttons = {}
	local function render()
		for o, b in pairs(buttons) do
			local on = obj.Value == o
			tween(b, { BackgroundTransparency = on and 0 or 1, BackgroundColor3 = on and Theme.Accent or Theme.Tint }, 0.12)
			b.TextColor3 = on and Theme.OnAccent or Theme.Dim
		end
	end
	for i, o in ipairs(options) do
		local b = create("TextButton", {
			Parent = bar, Size = UDim2.new(1 / #options, -2 * (#options - 1) / #options, 1, 0), LayoutOrder = i,
			Text = tostring(o), TextSize = 12, BackgroundColor3 = K.Tint,
		})
		corner(b, 5)
		buttons[o] = b
		b.MouseButton1Click:Connect(function() obj:Set(o) end)
	end
	function obj:Set(v, silent)
		self.Value = v
		render()
		if silent then quiet(self) else fire(self, v) end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(d) end
	onTheme(bar, render)
	render()
	register(obj, opts)
	return obj
end

--// ColorPicker row
function Group:AddColorPicker(name, opts)
	opts = opts or {}
	local _, right, _, hit = self:_row(name)
	local sw = makeSwatch(self.Window, right, {
		Default = opts.Default, Alpha = opts.Alpha, AllowAlpha = opts.AllowAlpha, Callback = opts.Callback,
		Flag = opts.Flag, AlphaFlag = opts.Flag and (opts.Flag .. "_Alpha") or nil,
	})
	hit.MouseButton1Click:Connect(function()
		local win = self.Window
		if win.Popup and win.PopupOwner == sw then win:_closePopup() else win:_colorPopup(sw.Button, sw) end
	end)
	return sw
end

--// Keybind (desktop; on touch the box is still shown for config compatibility)
function Group:AddKeybind(name, opts)
	opts = opts or {}
	local win = self.Window
	local _, right = self:_row(name)
	local obj = { Type = "Keybind", Value = opts.Default, Mode = opts.Mode or "Toggle", State = false, Callback = opts.Callback }
	local btn = create("TextButton", {
		Parent = right, Size = UDim2.fromOffset(78, Touch and 28 or 24), BackgroundColor3 = K.Tint, BackgroundTransparency = K.ControlT,
		Text = keyName(obj.Value), TextColor3 = K.Dim, TextSize = 12,
	})
	corner(btn, 6)
	local listening = false

	function obj:Set(key, silent)
		self.Value = key
		btn.Text = keyName(key)
		if opts.OnChange and not silent then task.spawn(opts.OnChange, key) end
		if self.Flag then Jade.Flags[self.Flag] = key end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value and self.Value.Name or false end
	function obj:Load(d) self:Set(d and Enum.KeyCode[d] or nil) end

	btn.MouseButton1Click:Connect(function()
		listening = true
		Jade.Listening = true
		btn.Text = "..."
	end)
	table.insert(win.Conns, UIS.InputBegan:Connect(function(input, gp)
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				task.defer(function() Jade.Listening = false end)
				if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
					obj:Set(nil)
				else
					obj:Set(input.KeyCode)
				end
			end
			return
		end
		if gp or not obj.Value or input.KeyCode ~= obj.Value then return end
		if obj.Mode == "Hold" then
			obj.State = true
			if obj.Callback then task.spawn(obj.Callback, true) end
		elseif obj.Mode == "Toggle" then
			obj.State = not obj.State
			if obj.Callback then task.spawn(obj.Callback, obj.State) end
		elseif obj.Callback then
			task.spawn(obj.Callback)
		end
	end))
	table.insert(win.Conns, UIS.InputEnded:Connect(function(input)
		if obj.Mode == "Hold" and obj.Value and input.KeyCode == obj.Value and obj.State then
			obj.State = false
			if obj.Callback then task.spawn(obj.Callback, false) end
		end
	end))
	register(obj, opts)
	return obj
end

--// Textbox
function Group:AddTextbox(name, opts)
	opts = opts or {}
	local _, right = self:_row(name)
	local obj = { Type = "Textbox", Value = opts.Default or "", Callback = opts.Callback }
	local box = create("TextBox", {
		Parent = right, Size = UDim2.fromOffset(Touch and 130 or 116, Touch and 28 or 24), BackgroundColor3 = K.Tint,
		BackgroundTransparency = K.ControlT, Text = obj.Value, PlaceholderText = opts.Placeholder or "",
		PlaceholderColor3 = K.Dim, TextSize = 12, ClipsDescendants = true,
	})
	corner(box, 6)
	obj.Box = box
	function obj:Set(v, silent)
		self.Value = tostring(v or "")
		box.Text = self.Value
		if silent then quiet(self) else fire(self, self.Value) end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(d) end
	box.FocusLost:Connect(function() obj:Set(box.Text) end)
	register(obj, opts)
	return obj
end

--// Button
function Group:AddButton(name, callback)
	local row = self:_row(nil, ROW + 4)
	local btn = create("TextButton", {
		Parent = row, Size = UDim2.new(1, -24, 0, ROW - 6), Position = UDim2.fromOffset(12, 5), Text = name,
		BackgroundColor3 = K.Tint, BackgroundTransparency = Theme.ControlT,
	})
	corner(btn, 7)
	-- keep in sync with theme changes
	onTheme(btn, function() btn.BackgroundTransparency = Theme.ControlT end)
	btn.MouseEnter:Connect(function() tween(btn, { BackgroundTransparency = Theme.ControlT - 0.06 }, 0.1) end)
	btn.MouseLeave:Connect(function() tween(btn, { BackgroundTransparency = Theme.ControlT }, 0.1) end)
	btn.MouseButton1Click:Connect(function()
		tween(btn, { BackgroundTransparency = Theme.ControlT - 0.12 }, 0.05)
		task.delay(0.08, function() if btn.Parent then tween(btn, { BackgroundTransparency = Theme.ControlT }, 0.12) end end)
		if callback then task.spawn(callback) end
	end)
	return { Button = btn, SetText = function(_, t) btn.Text = t end }
end

--// Label
function Group:AddLabel(text)
	local row = self:_row(nil, ROW - 4)
	local lbl = create("TextLabel", {
		Parent = row, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), Text = text,
		TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return { Label = lbl, SetText = function(_, t) lbl.Text = t end }
end

--// Preview (ViewportFrame) ----------------------------------------------------
local function newPreview(window, parent)
	local holder = create("Frame", { Parent = parent, BackgroundTransparency = 1 })
	local vp = create("ViewportFrame", {
		Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = rgb(150, 150, 160), LightColor = WHITE, LightDirection = Vector3.new(-0.3, -0.6, -0.7),
	})
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vp
	vp.CurrentCamera = cam

	local P = { Frame = holder, Viewport = vp, Camera = cam, Yaw = 0, Spin = true, Model = nil, Center = Vector3.zero, Dist = 10 }

	local function stripAnimation(m)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BaseScript") or d:IsA("Animator") then d:Destroy() end
		end
	end

	-- A ViewportFrame has no physics, so welds/joints don't solve themselves. We position every
	-- part by hand from the joint tree (rest pose, Transform = identity) so nothing floats or detaches.
	local function assemble(model)
		local joints = {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("JointInstance") and d.Part0 and d.Part1 then
				if d:IsA("Motor6D") then pcall(function() d.Transform = CFrame.new() end) end
				table.insert(joints, { a = d.Part0, b = d.Part1, c0 = d.C0, c1 = d.C1 })
			elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
				table.insert(joints, { a = d.Part0, b = d.Part1, c0 = d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame), c1 = CFrame.new() })
			end
		end
		local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart", true) or (joints[1] and joints[1].a)
		if not root then return end
		root.CFrame = CFrame.new() -- origin, facing -Z (front of the character)
		local placed = { [root] = true }
		local changed, guard = true, 0
		while changed and guard < 200 do
			changed = false
			guard = guard + 1
			for _, j in ipairs(joints) do
				if placed[j.a] and not placed[j.b] then
					j.b.CFrame = j.a.CFrame * j.c0 * j.c1:Inverse()
					placed[j.b] = true
					changed = true
				elseif placed[j.b] and not placed[j.a] then
					j.a.CFrame = j.b.CFrame * j.c1 * j.c0:Inverse()
					placed[j.a] = true
					changed = true
				end
			end
		end
		-- accessories without a usable weld: snap their attachment onto the matching body attachment
		local bodyAtt = {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Attachment") and d.Parent:IsA("BasePart") and placed[d.Parent] and not d:FindFirstAncestorWhichIsA("Accessory") then
				bodyAtt[d.Name] = d
			end
		end
		for _, acc in ipairs(model:GetDescendants()) do
			if acc:IsA("Accessory") then
				local handle = acc:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") and not placed[handle] then
					for _, att in ipairs(handle:GetChildren()) do
						if att:IsA("Attachment") and bodyAtt[att.Name] then
							handle.CFrame = bodyAtt[att.Name].WorldCFrame * att.CFrame:Inverse()
							break
						end
					end
				end
			end
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end) end
	end

	-- own = true: model is freshly built (no clone needed)
	function P:SetModel(model, own)
		if self.Model then self.Model:Destroy() self.Model = nil end
		if not model then return end
		local clone = model
		if not own then
			local ok, c = pcall(function() return model:Clone() end)
			if not ok or not c then return end
			clone = c
		end
		stripAnimation(clone)
		if not own and clone:IsA("Model") then pcall(assemble, clone) end
		clone.Parent = vp
		vp.Visible = true
		if self.Img then self.Img.Visible = false end
		local cf, size
		if clone:IsA("Model") then
			cf, size = clone:GetBoundingBox()
		else
			cf, size = clone.CFrame, clone.Size
		end
		self.Model, self.Pivot, self.Center = clone, cf.Rotation, cf.Position
		local fov = math.rad(cam.FieldOfView)
		self.Dist = (math.max(size.Y, size.X) / 2) / math.tan(fov / 2) * 1.25 + size.Z / 2
		self:_update()
	end

	-- Flat avatar picture (always correct). Used automatically if the 3D rig can't be built.
	function P:ShowImage(plr)
		plr = plr or Players.LocalPlayer
		if self.Model then self.Model:Destroy() self.Model = nil end
		vp.Visible = false
		if not self.Img then
			self.Img = create("ImageLabel", {
				Parent = holder, Size = UDim2.fromScale(0.9, 0.9), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5), ScaleType = Enum.ScaleType.Fit,
			})
		end
		self.Img.Visible = true
		task.spawn(function()
			local ok, img = pcall(Players.GetUserThumbnailAsync, Players, plr.UserId, Enum.ThumbnailType.AvatarThumbnail, Enum.ThumbnailSize.Size420x420)
			if ok and self.Img and self.Img.Parent then self.Img.Image = img end
		end)
	end

	-- Builds a fresh rig from the player's outfit (default pose, never the walking pose).
	-- Roblox only welds accessories correctly once the rig lives in the real DataModel, so it is
	-- assembled out of sight in workspace first, then copied into the viewport.
	function P:SetPlayer(plr)
		plr = plr or Players.LocalPlayer
		self.Loading = (self.Loading or 0) + 1
		local token = self.Loading
		task.spawn(function()
			local built
			pcall(function()
				local char = plr.Character or plr.CharacterAdded:Wait()
				local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
				local desc
				if hum then
					local ok, d = pcall(function() return hum:GetAppliedDescription() end)
					if ok then desc = d end
				end
				if not desc then desc = Players:GetHumanoidDescriptionFromUserId(plr.UserId) end
				local rig = Players:CreateHumanoidModelFromDescription(desc, hum and hum.RigType or Enum.HumanoidRigType.R15)
				local ok2, copy = pcall(function()
					local root = rig:FindFirstChild("HumanoidRootPart")
					if root then root.Anchored = true end
					rig:PivotTo(CFrame.new(0, 5000, 0)) -- far away, out of sight
					rig.Parent = workspace
					task.wait(0.35) -- let accessories weld / solve inside the DataModel
					return rig:Clone()
				end)
				pcall(function() rig:Destroy() end)
				if ok2 then built = copy end
			end)
			if token ~= self.Loading then
				if built then built:Destroy() end
				return
			end
			if built then
				self:SetModel(built, true)
			else
				self:ShowImage(plr)
			end
		end)
	end

	function P:_update()
		if not self.Model then return end
		local frame = CFrame.new(self.Center) * self.Pivot * CFrame.Angles(0, self.Yaw, 0)
		cam.CFrame = CFrame.lookAt((frame * CFrame.new(0, 0, -self.Dist)).Position, self.Center)
	end

	table.insert(window.Conns, RunService.RenderStepped:Connect(function(dt)
		if P.Spin and P.Model and holder.Visible and window.Main.Visible and window.Current and window.Current.Frame.Visible then
			P.Yaw = P.Yaw + dt * 0.6
			P:_update()
		end
	end))
	return P
end

--// Page -----------------------------------------------------------------------
local function newColumn(parent)
	local col = create("ScrollingFrame", {
		Parent = parent, BackgroundTransparency = 1, ScrollBarThickness = Touch and 0 or 2, ScrollBarImageColor3 = K.Text,
		ScrollBarImageTransparency = 0.7, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	})
	list(col, 10)
	pad(col, 0, Touch and 0 or 4, 12, 0)
	return col
end

local function newPage(window, name, opts)
	opts = opts or {}
	local frame = create("Frame", { Parent = window.Body, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local pg = setmetatable({ Window = window, Name = name, Frame = frame, _gn = 0 }, Page)
	local two = opts.Columns == 2 or (opts.Columns == nil and not opts.Preview and window.PanelWidth >= 560)
	pg.Left = newColumn(frame)
	pg.Left.Position = UDim2.fromOffset(10, 0)
	if opts.Preview then
		local lw = opts.LeftWidth or 200
		pg.Left.Size = UDim2.new(0, lw, 1, -8)
		pg.Right = pg.Left
		pg.Preview = newPreview(window, frame)
		pg.Preview.Frame.Position = UDim2.new(0, lw + 20, 0, 0)
		pg.Preview.Frame.Size = UDim2.new(1, -(lw + 30), 1, -8)
	elseif two then
		pg.Left.Size = UDim2.new(0.5, -15, 1, -8)
		pg.Right = newColumn(frame)
		pg.Right.Position = UDim2.new(0.5, 5, 0, 0)
		pg.Right.Size = UDim2.new(0.5, -15, 1, -8)
	else
		pg.Left.Size = UDim2.new(1, -20, 1, -8)
		pg.Right = pg.Left
	end
	return pg
end

-- side: "Left" (default) or "Right"
function Page:AddGroup(title, side)
	local col = (side == "Right" and self.Right) or self.Left
	local g = newGroup(self.Window, col, title)
	self._gn = self._gn + 1
	g.Card.LayoutOrder = self._gn
	return g
end

--// Tab / Section --------------------------------------------------------------
function Tab:_ensureDefault()
	if #self.Pages > 0 then return self.Pages[1] end
	local pg = newPage(self.Window, self.Name, self.Opts)
	pg.Tab = self
	table.insert(self.Pages, pg)
	self.Window:_autoSelect(self, pg)
	return pg
end

function Tab:AddGroup(title, side) return self:_ensureDefault():AddGroup(title, side) end
function Tab:GetPage() return self:_ensureDefault() end

function Tab:AddSubTab(name, opts)
	local win = self.Window
	opts = opts or {}
	local pg = newPage(win, name, opts)
	pg.Tab = self
	table.insert(self.Pages, pg)

	local b = create("TextButton", {
		Parent = self.SubHolder, Size = UDim2.new(1, 0, 0, Touch and 32 or 26), BackgroundColor3 = K.Tint, BackgroundTransparency = 1,
		LayoutOrder = #self.Pages,
	})
	corner(b, 6)
	local icon = makeIcon(b, opts.Icon, 13, UDim2.new(0, 9, 0.5, 0))
	local lbl = create("TextLabel", {
		Parent = b, Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(icon and 28 or 10, 0), Text = name, TextSize = 12,
		TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left,
	})
	pg.SubButton, pg.SubLabel, pg.SubIcon = b, lbl, icon
	b.MouseButton1Click:Connect(function() win:Select(self, pg) end)
	b.MouseEnter:Connect(function() if win.Current ~= pg then tween(lbl, { TextColor3 = Theme.Text }, 0.1) end end)
	b.MouseLeave:Connect(function() if win.Current ~= pg then tween(lbl, { TextColor3 = Theme.Dim }, 0.1) end end)
	win:_autoSelect(self, pg)
	return pg
end

function Section:AddTab(opts)
	if type(opts) == "string" then opts = { Name = opts } end
	local win = self.Window
	local tab = setmetatable({ Window = win, Name = opts.Name, Opts = opts, Pages = {} }, Tab)
	self.N = (self.N or 0) + 1

	local btn = create("TextButton", {
		Parent = self.Holder, Size = UDim2.new(1, 0, 0, Touch and 36 or 30), BackgroundColor3 = K.Tint, BackgroundTransparency = 1,
		LayoutOrder = self.N * 2,
	})
	corner(btn, 7)
	tab.Button = btn
	tab.Icon = makeIcon(btn, opts.Icon, 14, UDim2.new(0, 10, 0.5, 0))
	tab.Label = create("TextLabel", {
		Parent = btn, Size = UDim2.new(1, -32, 1, 0), Position = UDim2.fromOffset(tab.Icon and 32 or 12, 0), Text = opts.Name,
		TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left,
	})
	tab.SubHolder = create("Frame", {
		Parent = self.Holder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		Visible = false, LayoutOrder = self.N * 2 + 1,
	})
	list(tab.SubHolder, 2)
	pad(tab.SubHolder, 2, 0, 2, 12)

	btn.MouseButton1Click:Connect(function()
		if #tab.Pages == 0 then tab:_ensureDefault() end
		win:Select(tab, tab.ActivePage or tab.Pages[1])
	end)
	btn.MouseEnter:Connect(function() if win.CurrentTab ~= tab then tween(tab.Label, { TextColor3 = Theme.Text }, 0.1) end end)
	btn.MouseLeave:Connect(function() if win.CurrentTab ~= tab then tween(tab.Label, { TextColor3 = Theme.Dim }, 0.1) end end)

	table.insert(win.Tabs, tab)
	return tab
end

--// Window ---------------------------------------------------------------------
function Window:_autoSelect(tab, page)
	if not self.Current then self:Select(tab, page) end
end

function Window:_paint(animate)
	local t = animate and 0.12 or 0
	for _, tab in ipairs(self.Tabs) do
		local sel = tab == self.CurrentTab
		tween(tab.Button, { BackgroundTransparency = sel and 0.88 or 1, BackgroundColor3 = Theme.Tint }, t)
		tab.Label.TextColor3 = sel and Theme.Text or Theme.Dim
		if tab.Icon then tab.Icon.ImageColor3 = sel and Theme.Accent or Theme.Dim end
		tab.SubHolder.Visible = sel and (tab.Pages[1] ~= nil and tab.Pages[1].SubButton ~= nil)
		for _, pg in ipairs(tab.Pages) do
			local psel = pg == self.Current
			pg.Frame.Visible = psel
			if pg.SubButton then
				tween(pg.SubButton, { BackgroundTransparency = psel and 0.9 or 1, BackgroundColor3 = Theme.Tint }, t)
				pg.SubLabel.TextColor3 = psel and Theme.Text or Theme.Dim
				if pg.SubIcon then pg.SubIcon.ImageColor3 = psel and Theme.Accent or Theme.Dim end
			end
		end
	end
end

function Window:Select(tab, page)
	self:_closePopup()
	tab.ActivePage = page
	self.Current, self.CurrentTab = page, tab
	self:_paint(true)
end

function Window:AddSection(name)
	local sec = setmetatable({ Window = self }, Section)
	self._navOrder = self._navOrder + 1
	local holder = create("Frame", {
		Parent = self.Nav, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		LayoutOrder = self._navOrder,
	})
	list(holder, 2)
	create("TextLabel", {
		Parent = holder, Size = UDim2.new(1, 0, 0, 18), Text = name, TextSize = 11, FontFace = FontBold,
		TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = -1,
	})
	sec.Holder = holder
	return sec
end

function Window:SetVisible(v)
	self.Main.Visible = v
	if self.Blur then self.Blur.Enabled = v end
	if not v then self:_closePopup() end
end
function Window:Toggle() self:SetVisible(not self.Main.Visible) end
function Window:SetKey(k) self.Key = k end

function Window:_updateScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	local fit = math.min(1, (vp.X - 12) / self.BaseSize.X, (vp.Y - 12) / self.BaseSize.Y)
	self.Scale = math.max(0.35, fit) * self.UserScale
	self.UIScale.Scale = self.Scale
	self.Root.Size = UDim2.fromScale(1 / self.Scale, 1 / self.Scale)
end

function Window:SetScale(n)
	self.UserScale = math.clamp(n, 0.5, 1.6)
	self:_updateScale()
	if self.Popup and self.PopupPlace then
		task.spawn(function()
			RunService.RenderStepped:Wait()
			if self.Popup and self.PopupPlace then self.PopupPlace() end
		end)
	end
end

function Window:SetCurrentConfig(name)
	self.CurrentConfig = name
	self.CfgLabel.Text = name or "No Config"
	self.CfgLabel.TextColor3 = name and Theme.Text or Theme.Dim
	for _, fn in ipairs(self.ConfigListeners) do pcall(fn, name) end
end

function Window:LoadAutoload()
	local n = Jade:GetAutoload()
	if n and Jade:LoadConfig(n) then
		self:SetCurrentConfig(n)
		self:Notify({ Title = "Config", Text = "Autoloaded " .. n })
		return true
	end
	return false
end

function Window:Notify(o)
	o = o or {}
	local N = Jade.Notifications
	if not N.Enabled and not o.Force then return end
	local dur = o.Duration or N.Duration
	local style = o.Style or N.Style

	local card = create("Frame", {
		Parent = self.Notes, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = K.Popup, BackgroundTransparency = 1,
	})
	corner(card, 8)
	local s = stroke(card, 1)
	pad(card, 8, 10)
	list(card, 4)

	local fades = {}
	local function label(props)
		props.Parent = card
		props.TextTransparency = 1
		props.TextXAlignment = Enum.TextXAlignment.Left
		local l = create("TextLabel", props)
		table.insert(fades, l)
		return l
	end
	if style == "Compact" then
		label({
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 12, TextWrapped = true, LayoutOrder = 1,
			Text = (o.Title and (o.Title .. "  ·  ") or "") .. (o.Text or ""),
		})
	else
		label({ Size = UDim2.new(1, 0, 0, 16), Text = o.Title or "Jade", FontFace = FontBold, LayoutOrder = 1 })
		label({
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = o.Text or "", TextColor3 = K.Dim,
			TextSize = 12, TextWrapped = true, LayoutOrder = 2,
		})
	end
	local barFill
	if style == "Time" then
		local bar = create("Frame", {
			Parent = card, Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = K.Tint, BackgroundTransparency = 0.88, LayoutOrder = 3,
		})
		corner(bar, 2)
		barFill = create("Frame", { Parent = bar, Size = UDim2.fromScale(1, 1), BackgroundColor3 = K.Accent })
		corner(barFill, 2)
	end

	tween(card, { BackgroundTransparency = 0.05 }, 0.2)
	tween(s, { Transparency = 0.88 }, 0.2)
	for _, l in ipairs(fades) do tween(l, { TextTransparency = 0 }, 0.2) end
	if barFill then
		TweenService:Create(barFill, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	end

	task.delay(dur, function()
		if not card.Parent then return end
		tween(card, { BackgroundTransparency = 1 }, 0.25)
		tween(s, { Transparency = 1 }, 0.25)
		for _, l in ipairs(fades) do tween(l, { TextTransparency = 1 }, 0.25) end
		task.wait(0.3)
		card:Destroy()
	end)
end

--// Built-in Notifications tab ---------------------------------------------------
function Window:AddNotificationsTab(section, opts)
	opts = opts or {}
	local tab = section:AddTab({ Name = opts.Name or "Notifications", Icon = opts.Icon })
	local win = self
	local N = Jade.Notifications

	local g = tab:AddGroup("Notifications")
	g:AddSlider("Duration", {
		Flag = "jade_notif_duration", Min = 1, Max = 15, Increment = 1, Default = N.Duration, Suffix = "s",
		Callback = function(v) N.Duration = v end,
	})
	g:AddDropdown("Style", {
		Flag = "jade_notif_style", Options = { "Normal", "Time", "Compact" }, Default = N.Style,
		Callback = function(v) N.Style = v end,
	})
	g:AddButton("Notification Test", function()
		win:Notify({ Title = "Notification Test", Text = "This is how your notifications look." })
	end)
	g:AddToggle("Enable Notifications", {
		Flag = "jade_notif_enabled", Default = N.Enabled,
		Callback = function(v) N.Enabled = v end,
	})
	return tab
end

function Window:Unload()
	self:_closePopup()
	for _, c in ipairs(self.Conns) do c:Disconnect() end
	if self.Blur then self.Blur:Destroy() end
	self.Gui:Destroy()
	for i, w in ipairs(Jade.Windows) do if w == self then table.remove(Jade.Windows, i) break end end
end

--// Built-in Theme tab ----------------------------------------------------------
function Window:AddThemeTab(section, opts)
	opts = opts or {}
	local tab = section:AddTab({ Name = opts.Name or "Theme", Icon = opts.Icon })
	local win = self

	local g1 = tab:AddGroup("Presets")
	g1:AddDropdown("Theme", {
		Options = Jade.ThemeOrder, Default = Jade.CurrentTheme,
		Callback = function(v) Jade:SetTheme(v) end,
	})
	g1:AddButton("Reset to default", function() Jade:SetTheme("Jade") end)

	local g2 = tab:AddGroup("Colors")
	local pickers = {}
	for _, key in ipairs({ "Accent", "Window", "Panel", "Popup", "Text", "Dim" }) do
		pickers[key] = g2:AddColorPicker(key, {
			Default = Theme[key], Callback = function(c) Jade:SetThemeColor(key, c) end,
		})
	end
	table.insert(themeListeners, function()
		for key, p in pairs(pickers) do
			if p.Button.Parent then p:Set(Theme[key], nil, true) end
		end
	end)

	local g3 = tab:AddGroup("Window")
	g3:AddSlider("Transparency", {
		Min = 0, Max = 0.6, Increment = 0.01, Decimals = 2, Default = Theme.WindowT,
		Callback = function(v)
			Theme.WindowT = v
			Jade:_applyTheme()
		end,
	})
	g3:AddSlider("UI scale", {
		Min = 0.6, Max = 1.4, Increment = 0.05, Decimals = 2, Default = win.UserScale,
		Callback = function(v) win:SetScale(v) end,
	})
	return tab
end

--// Built-in Config tab ---------------------------------------------------------
function Window:AddConfigTab(section, opts)
	opts = opts or {}
	local tab = section:AddTab({ Name = opts.Name or "Config", Icon = opts.Icon })
	local win = self

	local g = tab:AddGroup("Configs")
	local nameBox = g:AddTextbox("Name", { Placeholder = "config name" })
	local dd = g:AddDropdown("Saved", {
		Options = Jade:ListConfigs(),
		Callback = function(v) if v then nameBox:Set(v, true) end end,
	})
	local function target()
		local n = cleanName(nameBox:Get())
		if n == "" then n = dd:Get() or "" end
		return n
	end
	local function refresh()
		dd:SetOptions(Jade:ListConfigs())
	end
	g:AddButton("Save / Create", function()
		local n = target()
		if Jade:SaveConfig(n) then
			refresh()
			win:SetCurrentConfig(n)
			win:Notify({ Title = "Config", Text = "Saved " .. n })
		else
			win:Notify({ Title = "Config", Text = "Enter a name first" })
		end
	end)
	g:AddButton("Load", function()
		local n = target()
		if n ~= "" and Jade:LoadConfig(n) then
			win:SetCurrentConfig(n)
			win:Notify({ Title = "Config", Text = "Loaded " .. n })
		else
			win:Notify({ Title = "Config", Text = "Could not load '" .. n .. "'" })
		end
	end)
	g:AddButton("Delete", function()
		local n = target()
		if n ~= "" then
			Jade:DeleteConfig(n)
			if win.CurrentConfig == n then win:SetCurrentConfig(nil) end
			refresh()
			win:Notify({ Title = "Config", Text = "Deleted " .. n })
		end
	end)
	g:AddButton("Refresh list", refresh)

	local g2 = tab:AddGroup("Options")
	g2:AddToggle("Save theme with config", { Default = Jade.IncludeTheme, Callback = function(v) Jade.IncludeTheme = v end })
	local autoLbl = g2:AddLabel("Autoload: " .. (Jade:GetAutoload() or "none"))
	g2:AddButton("Set selected as autoload", function()
		local n = target()
		if n ~= "" then
			Jade:SetAutoload(n)
			autoLbl:SetText("Autoload: " .. n)
		end
	end)
	g2:AddButton("Clear autoload", function()
		Jade:SetAutoload(nil)
		autoLbl:SetText("Autoload: none")
	end)

	table.insert(win.ConfigListeners, function() refresh() end)
	return tab
end

--// Built-in Toggle button tab ----------------------------------------------------
function Window:AddToggleButtonTab(section, opts)
	opts = opts or {}
	local tab = section:AddTab({ Name = opts.Name or "Toggle button", Icon = opts.Icon })
	local tb = self.ToggleButton

	local g = tab:AddGroup("Toggle button")
	g:AddToggle("Show button", {
		Flag = "jade_tb_show", Default = tb.Show,
		Callback = function(v) tb.Show = v tb:Apply() end,
	})
	if self.LogoImage then
		g:AddToggle("Use icon", {
			Flag = "jade_tb_icon", Default = tb.UseIcon,
			Callback = function(v) tb.UseIcon = v tb:Apply() end,
		})
	end
	g:AddTextbox("Button text", {
		Flag = "jade_tb_text", Default = tb.Text,
		Callback = function(v) tb.Text = v tb:Apply() end,
	})
	g:AddSlider("Width", {
		Flag = "jade_tb_w", Min = 40, Max = 220, Default = tb.W, Suffix = "px",
		Callback = function(v) tb.W = v tb:Apply() end,
	})
	g:AddSlider("Height", {
		Flag = "jade_tb_h", Min = 16, Max = 80, Default = tb.H, Suffix = "px",
		Callback = function(v) tb.H = v tb:Apply() end,
	})
	g:AddSlider("Text size", {
		Flag = "jade_tb_ts", Min = 8, Max = 32, Default = tb.TextSize,
		Callback = function(v) tb.TextSize = v tb:Apply() end,
	})
	g:AddSlider("Transparency", {
		Flag = "jade_tb_tr", Min = 0, Max = 1, Increment = 0.05, Decimals = 2, Default = tb.Transparency,
		Callback = function(v) tb.Transparency = v tb:Apply() end,
	})
	g:AddToggle("Custom color", {
		Flag = "jade_tb_custom", Default = tb.CustomColor, Color = tb.Color, ColorFlag = "jade_tb_color",
		Callback = function(v) tb.CustomColor = v tb:Apply() end,
		ColorCallback = function(c) tb.Color = c tb:Apply() end,
	})
	g:AddButton("Reset position", function() tb:ResetPosition() end)
	return tab
end

--// CreateWindow ---------------------------------------------------------------
function Jade:CreateWindow(opts)
	opts = opts or {}
	if opts.ConfigFolder then Jade.ConfigFolder = opts.ConfigFolder end
	local size = opts.Size or UDim2.fromOffset(520, 350)
	local W, H = size.X.Offset, size.Y.Offset
	local SIDE = W >= 700 and 190 or 140

	local win = setmetatable({
		Tabs = {}, Conns = {}, _navOrder = 0, Key = opts.ToggleKey or Enum.KeyCode.Insert,
		BaseSize = Vector2.new(W, H), UserScale = opts.Scale or 1, Scale = 1, PanelWidth = W - SIDE - 12,
		ConfigListeners = {},
	}, Window)
	table.insert(Jade.Windows, win)

	local gui = create("ScreenGui", {
		Name = opts.Name or "Jade", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000,
	})
	if typeof(protect_gui) == "function" then pcall(protect_gui, gui) end
	gui.Parent = guiParent()
	win.Gui = gui

	-- Root: UIScale'd full-screen frame (size 1/scale so it still fills the screen)
	local root = create("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	win.Root = root
	win.UIScale = create("UIScale", { Parent = root })

	local useBlur = opts.Blur
	if useBlur == nil then useBlur = not Touch end
	if useBlur then
		win.Blur = create("BlurEffect", { Size = opts.BlurSize or 12, Parent = Lighting })
	end

	local main = create("Frame", {
		Parent = root, Size = size, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = K.Window, BackgroundTransparency = K.WindowT, Active = true,
	})
	corner(main, 12)
	stroke(main, 0.9)
	win.Main = main

	--// Sidebar
	local side = create("Frame", { Parent = main, Size = UDim2.new(0, SIDE, 1, 0), BackgroundTransparency = 1 })
	local head = create("Frame", { Parent = side, Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1 })
	-- Logo / Icon (or an image id passed as Title) replaces the title text
	local logoImg = resolveImage(opts.Logo) or resolveImage(opts.Icon) or resolveImage(opts.Title)
	win.LogoImage = logoImg
	if logoImg then
		create("ImageLabel", {
			Parent = head, Image = logoImg, Size = UDim2.fromOffset(opts.LogoSize or 44, opts.LogoSize or 44),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ScaleType = Enum.ScaleType.Fit,
		})
	else
		create("TextLabel", { Parent = head, Size = UDim2.fromScale(1, 1), Text = tostring(opts.Title or "Jade"), TextSize = 19, FontFace = FontBold })
	end

	win.Nav = create("ScrollingFrame", {
		Parent = side, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 1, -52 - 58),
		BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	list(win.Nav, 6)

	-- Profile chip: always shows the player who executed the script
	local prof = opts.Profile or {}
	local me = Players.LocalPlayer
	local chip = create("TextButton", {
		Parent = side, Size = UDim2.new(1, -16, 0, 44), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
		BackgroundColor3 = K.Tint, BackgroundTransparency = 0.94,
	})
	corner(chip, 9)
	local chipAv = create("ImageLabel", {
		Parent = chip, Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
		BackgroundColor3 = K.Tint, BackgroundTransparency = 0.9, Image = prof.Avatar or "",
	})
	corner(chipAv, 14)
	if not prof.Avatar then
		task.spawn(function()
			local ok, img = pcall(Players.GetUserThumbnailAsync, Players, me.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			if ok and chipAv.Parent then chipAv.Image = img end
		end)
	end
	local textX = 44
	create("TextLabel", {
		Parent = chip, Size = UDim2.new(1, -textX - 22, 0, 16), Position = UDim2.fromOffset(textX, 6), Text = prof.Name or me.DisplayName,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	create("TextLabel", {
		Parent = chip, Size = UDim2.new(1, -textX - 22, 0, 14), Position = UDim2.fromOffset(textX, 23), Text = prof.Subtitle or (me.AccountAge .. " days"),
		TextColor3 = K.Dim, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local pc = chevron(chip, "Dim")
	pc.Position = UDim2.new(1, -14, 0.5, 0)
	pc.Rotation = -90
	-- Profile popup: avatar, ids, interface scale, menu key, unload
	local lp = Players.LocalPlayer
	chip.MouseButton1Click:Connect(function()
		if prof.Callback then task.spawn(prof.Callback) end
		if win.Popup and win.PopupOwner == chip then win:_closePopup() return end
		local pop = win:_popup(chip, 236, nil, false)
		win.PopupOwner = chip
		pad(pop, 14)
		list(pop, 8)
		local order = 0
		local function nextOrder()
			order = order + 1
			return order
		end
		local function divider()
			create("Frame", {
				Parent = pop, Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = K.Tint, BackgroundTransparency = 0.92,
				LayoutOrder = nextOrder(),
			})
		end
		local function info(label, value)
			local r = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, LayoutOrder = nextOrder() })
			create("TextLabel", { Parent = r, Size = UDim2.new(0.5, 0, 1, 0), Text = label, TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left })
			create("TextLabel", {
				Parent = r, Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromScale(0.5, 0), Text = tostring(value),
				TextXAlignment = Enum.TextXAlignment.Right,
			})
		end

		-- header
		local head2 = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, LayoutOrder = nextOrder() })
		local av = create("ImageLabel", {
			Parent = head2, Size = UDim2.fromOffset(40, 40), BackgroundColor3 = K.Tint, BackgroundTransparency = 0.9,
		})
		corner(av, 20)
		task.spawn(function()
			if prof.Avatar then av.Image = prof.Avatar return end
			local ok, img = pcall(Players.GetUserThumbnailAsync, Players, lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			if ok and av:IsDescendantOf(win.Gui) then av.Image = img end
		end)
		create("TextLabel", {
			Parent = head2, Position = UDim2.fromOffset(52, 2), Size = UDim2.new(1, -52, 0, 18), Text = prof.DisplayName or lp.DisplayName,
			TextSize = 14, FontFace = FontBold, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		create("TextLabel", {
			Parent = head2, Position = UDim2.fromOffset(52, 21), Size = UDim2.new(1, -52, 0, 16), Text = "@" .. lp.Name,
			TextColor3 = K.Dim, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		divider()

		-- identity
		info("User ID", lp.UserId)
		info("Account age", lp.AccountAge .. " days")
		for _, r in ipairs(prof.Extra or {}) do info(r[1], r[2]) end
		divider()

		-- interface scale (applied on release so the popup doesn't move under your finger)
		local block = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = nextOrder() })
		create("TextLabel", {
			Parent = block, Size = UDim2.new(0.6, 0, 0, 22), Text = "Interface scale", TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local pct = create("TextLabel", {
			Parent = block, Size = UDim2.new(0.4, 0, 0, 22), Position = UDim2.fromScale(0.6, 0), TextXAlignment = Enum.TextXAlignment.Right,
		})
		local hit = create("Frame", { Parent = block, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 24), BackgroundTransparency = 1 })
		local track = create("Frame", {
			Parent = hit, Size = UDim2.new(1, 0, 0, 5), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = K.Tint, BackgroundTransparency = 0.88,
		})
		corner(track, 3)
		local fill = create("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = K.Accent })
		corner(fill, 3)
		local ks = Touch and 20 or 14
		local knob = create("Frame", {
			Parent = track, Size = UDim2.fromOffset(ks, ks), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = K.Text,
		})
		corner(knob, ks / 2)
		local MIN, MAX = 0.5, 1.5
		local cur = win.UserScale
		local function show(v)
			local a = math.clamp((v - MIN) / (MAX - MIN), 0, 1)
			fill.Size = UDim2.fromScale(a, 1)
			knob.Position = UDim2.fromScale(a, 0.5)
			pct.Text = math.floor(v * 100 + 0.5) .. "%"
		end
		show(cur)
		dragify(hit, function(i)
			local a = math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
			cur = tonumber(string.format("%.2f", math.floor((MIN + (MAX - MIN) * a) / 0.05 + 0.5) * 0.05))
			show(cur)
		end, function() win:SetScale(cur) end)

		-- menu key (desktop only)
		if not Touch then
			local kr = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = nextOrder() })
			create("TextLabel", { Parent = kr, Size = UDim2.new(0.5, 0, 1, 0), Text = "Menu toggle", TextColor3 = K.Dim, TextXAlignment = Enum.TextXAlignment.Left })
			local kb = create("TextButton", {
				Parent = kr, Size = UDim2.fromOffset(84, 24), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5),
				BackgroundColor3 = K.Tint, BackgroundTransparency = K.ControlT, Text = keyName(win.Key), TextColor3 = K.Dim, TextSize = 12,
			})
			corner(kb, 6)
			kb.MouseButton1Click:Connect(function()
				kb.Text = "..."
				Jade.Listening = true
				local c
				c = UIS.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.Keyboard then
						c:Disconnect()
						task.defer(function() Jade.Listening = false end)
						if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Backspace then
							win.Key = input.KeyCode
						end
						kb.Text = keyName(win.Key)
					end
				end)
			end)
		end

		-- unload
		local ub = create("TextButton", {
			Parent = pop, Size = UDim2.new(1, 0, 0, Touch and 38 or 32), Text = "Unload", BackgroundColor3 = K.Tint,
			BackgroundTransparency = K.ControlT, LayoutOrder = nextOrder(),
		})
		corner(ub, 8)
		ub.MouseButton1Click:Connect(function() win:Unload() end)
	end)

	--// Panel
	local panel = create("Frame", {
		Parent = main, Position = UDim2.fromOffset(SIDE, 8), Size = UDim2.new(1, -SIDE - 8, 1, -16),
		BackgroundColor3 = K.Panel, BackgroundTransparency = K.PanelT, ClipsDescendants = true, Active = true,
	})
	corner(panel, 10)
	win.Panel = panel

	local TOP = 44
	local top = create("Frame", { Parent = panel, Size = UDim2.new(1, 0, 0, TOP), BackgroundTransparency = 1 })
	win.Body = create("Frame", { Parent = panel, Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(1, 0, 1, -TOP), BackgroundTransparency = 1 })

	local barH = Touch and 32 or 28
	local cfg = create("Frame", {
		Parent = top, Position = UDim2.fromOffset(10, (TOP - barH) / 2), Size = UDim2.fromOffset(150, barH),
		BackgroundColor3 = K.Tint, BackgroundTransparency = K.ControlT,
	})
	corner(cfg, 8)
	local saveBtn = create("TextButton", { Parent = cfg, Size = UDim2.fromOffset(30, barH), Text = "↓", TextSize = 15 })
	create("Frame", { Parent = cfg, Position = UDim2.fromOffset(30, 6), Size = UDim2.new(0, 1, 1, -12), BackgroundColor3 = K.Tint, BackgroundTransparency = 0.9 })
	local nameBtn = create("TextButton", { Parent = cfg, Position = UDim2.fromOffset(31, 0), Size = UDim2.new(1, -31, 1, 0) })
	win.CfgLabel = create("TextLabel", {
		Parent = nameBtn, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -28, 1, 0), Text = "No Config", TextColor3 = Theme.Dim,
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local cc = chevron(nameBtn, "Dim")
	cc.Position = UDim2.new(1, -14, 0.5, 0)
	onTheme(cfg, function() win.CfgLabel.TextColor3 = win.CurrentConfig and Theme.Text or Theme.Dim end)


	--// Overlay (popups / notifications / blocker)
	win.Overlay = create("Frame", { Parent = root, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10 })
	win.Blocker = create("TextButton", { Parent = win.Overlay, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 1 })
	win.Blocker.MouseButton1Click:Connect(function() win:_closePopup() end)
	win.Notes = create("Frame", {
		Parent = win.Overlay, Size = UDim2.fromOffset(230, 0), AutomaticSize = Enum.AutomaticSize.Y, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12), BackgroundTransparency = 1, ZIndex = 5,
	})
	list(win.Notes, 6, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

	--// Config bar popups
	nameBtn.MouseButton1Click:Connect(function()
		if win.Popup and win.PopupOwner == nameBtn then win:_closePopup() return end
		local pop = win:_popup(cfg, 150, nil, false)
		win.PopupOwner = nameBtn
		pad(pop, 4)
		list(pop, 2)
		local names = Jade:ListConfigs()
		if #names == 0 then
			create("TextLabel", { Parent = pop, Size = UDim2.new(1, 0, 0, 26), Text = "No saved configs", TextColor3 = K.Dim, TextSize = 12 })
		end
		for i, n in ipairs(names) do
			local b = create("TextButton", { Parent = pop, Size = UDim2.new(1, 0, 0, Touch and 32 or 26), LayoutOrder = i, BackgroundColor3 = K.Tint, BackgroundTransparency = 1 })
			corner(b, 6)
			create("TextLabel", {
				Parent = b, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), Text = n, TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			})
			b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.92 }, 0.1) end)
			b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.1) end)
			b.MouseButton1Click:Connect(function()
				if Jade:LoadConfig(n) then
					win:SetCurrentConfig(n)
					win:Notify({ Title = "Config", Text = "Loaded " .. n })
				else
					win:Notify({ Title = "Config", Text = "Could not load " .. n })
				end
				win:_closePopup()
			end)
		end
	end)

	saveBtn.MouseButton1Click:Connect(function()
		if win.Popup and win.PopupOwner == saveBtn then win:_closePopup() return end
		local pop = win:_popup(cfg, 220, nil, false)
		win.PopupOwner = saveBtn
		local g = newGroup(win, pop)
		local nameBox = g:AddTextbox("Name", { Default = win.CurrentConfig or "", Placeholder = "config name" })
		g:AddButton("Save", function()
			local n = cleanName(nameBox:Get())
			if Jade:SaveConfig(n) then
				win:SetCurrentConfig(n)
				win:Notify({ Title = "Config", Text = "Saved " .. n })
				win:_closePopup()
			end
		end)
		g:AddButton("Delete current", function()
			if win.CurrentConfig then
				Jade:DeleteConfig(win.CurrentConfig)
				win:SetCurrentConfig(nil)
				win:_closePopup()
			end
		end)
	end)


	--// Window dragging (header + top bar). Pixel delta / scale = virtual offset.
	local function draggable(handle)
		handle.InputBegan:Connect(function(input)
			if not isPress(input) then return end
			local start, origin = input.Position, main.Position
			local mc, ec
			mc = UIS.InputChanged:Connect(function(i)
				if isMove(i) then
					local d = (i.Position - start) / win.Scale
					main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
				end
			end)
			ec = UIS.InputEnded:Connect(function(i)
				if isPress(i) then mc:Disconnect() ec:Disconnect() end
			end)
		end)
	end
	draggable(head)
	draggable(top)

	--// Theme / selection repaint
	onTheme(main, function() win:_paint(false) end)

	--// Auto scale to the screen (mobile / small windows)
	win:_updateScale()
	local function watchCamera()
		local cam = workspace.CurrentCamera
		if cam then
			table.insert(win.Conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() win:_updateScale() end))
		end
	end
	watchCamera()
	table.insert(win.Conns, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCamera()
		win:_updateScale()
	end))

	--// Toggle key (desktop)
	table.insert(win.Conns, UIS.InputBegan:Connect(function(input)
		if input.KeyCode == win.Key and not Jade.Listening and not UIS:GetFocusedTextBox() then
			win:Toggle()
		end
	end))

	--// Toggle button: draggable, tap to open/close. Shows your icon (Logo) or text.
	--// Visible on touch devices by default; configurable from the "Toggle button" tab.
	local showDefault = opts.MobileButton
	if showDefault == nil then showDefault = Touch end
	local tb = {
		Show = showDefault, Text = tostring(opts.Title or "Jade"), W = 92, H = Touch and 30 or 24, TextSize = 14,
		Transparency = 0, CustomColor = false, Color = Color3.fromRGB(0, 0, 0), UseIcon = win.LogoImage ~= nil,
	}
	local home = UDim2.new(0, 14, 0.5, 0)
	local btn = create("TextButton", {
		Parent = root, AnchorPoint = Vector2.new(0, 0.5), Position = home, Size = UDim2.fromOffset(tb.W, tb.H),
		BackgroundColor3 = Theme.Window, BackgroundTransparency = 0, Text = tb.Text, TextSize = tb.TextSize,
		FontFace = FontBold, ZIndex = 20, Visible = tb.Show,
	})
	corner(btn, 6)
	local bstroke = create("UIStroke", { Parent = btn, Color = Theme.Tint, Transparency = 0.7, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local bimg = create("ImageLabel", {
		Parent = btn, Image = win.LogoImage or "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 21,
	})
	tb.Button = btn

	function tb:Apply()
		btn.Visible = self.Show
		btn.Size = UDim2.fromOffset(self.W, self.H)
		btn.TextSize = self.TextSize
		btn.BackgroundTransparency = self.Transparency
		local bg = self.CustomColor and self.Color or Theme.Window
		btn.BackgroundColor3 = bg
		local lum = bg.R * 0.299 + bg.G * 0.587 + bg.B * 0.114
		local fg = self.CustomColor and (lum > 0.6 and BLACK or WHITE) or Theme.Text
		btn.TextColor3 = fg
		bstroke.Color = self.CustomColor and fg or Theme.Tint
		local useImg = self.UseIcon and win.LogoImage ~= nil
		bimg.Visible = useImg
		btn.Text = useImg and "" or self.Text
		local sz = math.max(8, math.min(self.H, self.W) - 8)
		bimg.Size = UDim2.fromOffset(sz, sz)
	end
	function tb:ResetPosition() btn.Position = home end
	function tb:SetShow(v) self.Show = v self:Apply() end
	tb:Apply()
	onTheme(btn, function() tb:Apply() end)
	win.ToggleButton = tb
	win.MobileButton = btn

	btn.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		local start, origin, moved = input.Position, btn.Position, false
		local mc, ec
		mc = UIS.InputChanged:Connect(function(i)
			if isMove(i) then
				local d = (i.Position - start) / win.Scale
				if d.Magnitude * win.Scale > 8 then moved = true end
				if moved then
					btn.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
				end
			end
		end)
		ec = UIS.InputEnded:Connect(function(i)
			if isPress(i) then
				mc:Disconnect()
				ec:Disconnect()
				if not moved then win:Toggle() end
			end
		end)
	end)

	return win
end

return Jade
