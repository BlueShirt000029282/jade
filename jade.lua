--[[
	Jade UI Library  -  Luau / Roblox
	Port of the Jade ImGui "Modern" dock layout.

	Window
	 ├─ Sidebar: logo, sections, tabs (with sub-tabs), profile chip
	 └─ Panel:   config bar + gear, scrolling two-column pages (or page + 3D preview)

	Elements: Toggle (+color swatch), Slider, Dropdown (single/multi), Segmented,
	          ColorPicker, Keybind, Textbox, Button, Label
]]

local Jade = {
	Version = "1.0.0",
	Flags = {},    -- Flags[flag]   = current value
	Options = {},  -- Options[flag] = element object
	Icons = {},    -- Icons["Eye"]  = "rbxassetid://123"  (optional, used by Icon = "Eye")
	ConfigFolder = "Jade",
}

--// Services
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")

--// Theme (values taken from the ImGui DefaultTune)
local Theme = {
	Window = Color3.fromRGB(19, 19, 24),
	WindowT = 0.12,
	Panel = Color3.fromRGB(27, 27, 31),
	Popup = Color3.fromRGB(30, 30, 36),
	Text = Color3.fromRGB(244, 244, 247),
	Dim = Color3.fromRGB(157, 157, 168),
	Accent = Color3.fromRGB(233, 233, 238),
	OnAccent = Color3.fromRGB(19, 19, 24),
	CardT = 0.965, -- white @ 3.5%
	ControlT = 0.92, -- white @ 8%
	BorderT = 0.92,
}

local FontSemi = Font.new("rbxasset://fonts/families/Inter.json", Enum.FontWeight.SemiBold)
local FontBold = Font.new("rbxasset://fonts/families/Inter.json", Enum.FontWeight.Bold)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

--// Helpers --------------------------------------------------------------------
local function create(class, props, children)
	local inst = Instance.new(class)
	if class == "TextButton" or class == "TextLabel" or class == "TextBox" then
		inst.FontFace = FontSemi
		inst.TextSize = 13
		inst.BackgroundTransparency = 1
		inst.TextColor3 = Theme.Text
		if class == "TextButton" then
			inst.AutoButtonColor = false
			inst.Text = ""
		elseif class == "TextBox" then
			inst.ClearTextOnFocus = false
		end
	elseif class == "ImageLabel" or class == "ImageButton" then
		inst.BackgroundTransparency = 1
	end
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	inst.Parent = parent
	return inst
end

local function corner(inst, r)
	return create("UICorner", { CornerRadius = UDim.new(0, r), Parent = inst })
end

local function stroke(inst, transparency, color)
	return create("UIStroke", {
		Color = color or WHITE,
		Transparency = transparency or Theme.BorderT,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

local function pad(inst, t, r, b, l)
	return create("UIPadding", {
		PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t), PaddingLeft = UDim.new(0, l or r or t),
		Parent = inst,
	})
end

local function list(inst, padding, dir, halign, valign)
	return create("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = dir or Enum.FillDirection.Vertical,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = inst,
	})
end

local function tween(inst, props, t)
	local tw = TweenService:Create(inst, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- Calls cb(input) on press and while dragging.
local function dragify(frame, cb, onEnd)
	frame.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		cb(input)
		local moveC, endC
		moveC = UIS.InputChanged:Connect(function(i)
			if isMove(i) then cb(i) end
		end)
		endC = UIS.InputEnded:Connect(function(i)
			if isPress(i) then
				moveC:Disconnect()
				endC:Disconnect()
				if onEnd then onEnd() end
			end
		end)
	end)
end

local function chevron(parent, color)
	local holder = create("Frame", {
		Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
	})
	local function arm(rot, dx)
		local f = create("Frame", {
			Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, dx, 0.5, 0),
			Size = UDim2.fromOffset(6, 1.5), Rotation = rot, BackgroundColor3 = color or Theme.Dim,
		})
		corner(f, 1)
	end
	arm(45, -2)
	arm(-45, 2)
	return holder
end

local function makeIcon(parent, icon, color, size, pos)
	if not icon then return nil end
	icon = Jade.Icons[icon] or icon
	if type(icon) == "number" then icon = "rbxassetid://" .. icon end
	return create("ImageLabel", {
		Parent = parent, Image = icon, ImageColor3 = color,
		Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = Vector2.new(0, 0.5),
	})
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

local function keyName(k)
	if not k then return "None" end
	return k.Name
end

-- accent-bound objects so SetAccent can restyle live
local accentBinds = {}
local function bindAccent(inst, fn)
	table.insert(accentBinds, { inst = inst, fn = fn })
end

function Jade:SetAccent(color)
	Theme.Accent = color
	for i = #accentBinds, 1, -1 do
		local b = accentBinds[i]
		if b.inst.Parent == nil then
			table.remove(accentBinds, i)
		else
			b.fn(color)
		end
	end
end

--// Config ---------------------------------------------------------------------
local hasFS = typeof(writefile) == "function" and typeof(readfile) == "function"
	and typeof(isfolder) == "function" and typeof(makefolder) == "function"
local memConfigs = {}

local function cfgPath(name)
	return Jade.ConfigFolder .. "/" .. name .. ".json"
end

function Jade:Serialize()
	local out = {}
	for flag, obj in pairs(Jade.Options) do
		if obj.Serialize then out[flag] = obj:Serialize() end
	end
	return HttpService:JSONEncode(out)
end

function Jade:Deserialize(json)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(data) ~= "table" then return false end
	for flag, v in pairs(data) do
		local obj = Jade.Options[flag]
		if obj and obj.Load then pcall(obj.Load, obj, v) end
	end
	return true
end

function Jade:ListConfigs()
	local out = {}
	if hasFS and typeof(listfiles) == "function" then
		if not isfolder(Jade.ConfigFolder) then makefolder(Jade.ConfigFolder) end
		for _, path in ipairs(listfiles(Jade.ConfigFolder)) do
			local n = path:match("([^/\\]+)%.json$")
			if n then table.insert(out, n) end
		end
	else
		for n in pairs(memConfigs) do table.insert(out, n) end
	end
	table.sort(out)
	return out
end

function Jade:SaveConfig(name)
	if not name or name == "" then return false end
	local json = Jade:Serialize()
	if hasFS then
		if not isfolder(Jade.ConfigFolder) then makefolder(Jade.ConfigFolder) end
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

--// Forward declarations -------------------------------------------------------
local Window, Section, Tab, Page, Group = {}, {}, {}, {}, {}
Window.__index, Section.__index, Tab.__index, Page.__index, Group.__index = Window, Section, Tab, Page, Group

local newGroup

--// Window popups --------------------------------------------------------------
function Window:_closePopup()
	if self.Popup then
		self.Popup:Destroy()
		self.Popup = nil
	end
	for _, c in ipairs(self.PopupConns) do c:Disconnect() end
	self.PopupConns = {}
	self.Blocker.Visible = false
end

-- Opens a popup under `anchor`. width required; height optional (auto when nil).
function Window:_popup(anchor, width, height, alignRight)
	self:_closePopup()
	self.Blocker.Visible = true
	local pop = create("Frame", {
		Parent = self.Overlay, BackgroundColor3 = Theme.Popup, ZIndex = 2,
		Size = UDim2.fromOffset(width, height or 0),
		AutomaticSize = height and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
	})
	corner(pop, 8)
	stroke(pop, 0.88)
	self.Popup = pop

	local function place()
		local ov = self.Overlay.AbsoluteSize
		local ap, as = anchor.AbsolutePosition, anchor.AbsoluteSize
		local sz = pop.AbsoluteSize
		local x = alignRight and (ap.X + as.X - width) or ap.X
		local y = ap.Y + as.Y + 6
		if y + sz.Y > ov.Y - 8 then y = math.max(8, ap.Y - sz.Y - 6) end
		x = math.clamp(x, 8, math.max(8, ov.X - width - 8))
		pop.Position = UDim2.fromOffset(x, y)
	end
	place()
	task.spawn(function()
		RunService.RenderStepped:Wait()
		if pop.Parent then place() end
	end)
	return pop
end

--// Color popup ----------------------------------------------------------------
function Window:_colorPopup(anchor, obj)
	local pop = self:_popup(anchor, 204, nil, true)
	pad(pop, 10)
	list(pop, 8)

	local h, s, v = obj.Value:ToHSV()
	local alpha = obj.Alpha

	local svBox = create("Frame", {
		Parent = pop, Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = Color3.fromHSV(h, 1, 1), LayoutOrder = 1,
	})
	corner(svBox, 6)
	local white = create("Frame", { Parent = svBox, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE })
	corner(white, 6)
	create("UIGradient", {
		Parent = white,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
	local black = create("Frame", { Parent = svBox, Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK })
	corner(black, 6)
	create("UIGradient", {
		Parent = black, Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
	})
	local svKnob = create("Frame", {
		Parent = svBox, Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1, ZIndex = 3,
	})
	corner(svKnob, 5)
	stroke(svKnob, 0, WHITE)

	local hueBar = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = WHITE, LayoutOrder = 2 })
	corner(hueBar, 6)
	local seq = {}
	for i = 0, 6 do
		table.insert(seq, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(math.min(i / 6, 0.999), 1, 1)))
	end
	create("UIGradient", { Parent = hueBar, Color = ColorSequence.new(seq) })
	local hueKnob = create("Frame", {
		Parent = hueBar, Size = UDim2.fromOffset(6, 16), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE,
	})
	corner(hueKnob, 3)
	stroke(hueKnob, 0.5, BLACK)

	local alphaBar, alphaKnob, alphaGrad
	if obj.HasAlpha then
		alphaBar = create("Frame", { Parent = pop, Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = Color3.fromRGB(60, 60, 66), LayoutOrder = 3 })
		corner(alphaBar, 6)
		local fill = create("Frame", { Parent = alphaBar, Size = UDim2.fromScale(1, 1), BackgroundColor3 = obj.Value })
		corner(fill, 6)
		alphaGrad = create("UIGradient", {
			Parent = fill,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		})
		alphaKnob = create("Frame", {
			Parent = alphaBar, Size = UDim2.fromOffset(6, 16), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0.5), BackgroundColor3 = WHITE, ZIndex = 3,
		})
		corner(alphaKnob, 3)
		stroke(alphaKnob, 0.5, BLACK)
		obj._alphaFill = fill
	end

	local hex = create("TextBox", {
		Parent = pop, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = Theme.ControlT, BackgroundColor3 = WHITE,
		TextSize = 12, LayoutOrder = 4, PlaceholderText = "#FFFFFF",
	})
	corner(hex, 6)

	local function refresh(push)
		local c = Color3.fromHSV(h, s, v)
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svKnob.Position = UDim2.fromScale(s, 1 - v)
		hueKnob.Position = UDim2.fromScale(h, 0.5)
		hex.Text = "#" .. c:ToHex():upper()
		if obj._alphaFill then
			obj._alphaFill.BackgroundColor3 = c
			alphaKnob.Position = UDim2.fromScale(alpha, 0.5)
		end
		if push then obj:Set(c, alpha) end
	end
	refresh(false)

	local function rel(frame, input)
		local p = frame.AbsolutePosition
		local sz = frame.AbsoluteSize
		return math.clamp((input.Position.X - p.X) / sz.X, 0, 1), math.clamp((input.Position.Y - p.Y) / sz.Y, 0, 1)
	end
	dragify(svBox, function(i)
		local x, y = rel(svBox, i)
		s, v = x, 1 - y
		refresh(true)
	end)
	dragify(hueBar, function(i)
		h = math.min(rel(hueBar, i), 0.999)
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
		if ok and c then
			h, s, v = c:ToHSV()
		end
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
		Parent = parent, Size = UDim2.fromOffset(30, 14), BackgroundColor3 = obj.Value,
		LayoutOrder = opts.LayoutOrder or 1,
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
	function obj:Serialize()
		return { r = self.Value.R, g = self.Value.G, b = self.Value.B, a = self.Alpha }
	end
	function obj:Load(d)
		self:Set(Color3.new(d.r, d.g, d.b), d.a)
	end

	btn.MouseButton1Click:Connect(function()
		if window.Popup and window.PopupOwner == obj then
			window:_closePopup()
			return
		end
		window:_colorPopup(btn, obj)
		window.PopupOwner = obj
	end)

	obj:Set(obj.Value, obj.Alpha, true)
	if opts.Flag then Jade.Options[opts.Flag] = obj end
	return obj
end

--// Group (card) ---------------------------------------------------------------
function newGroup(window, parent, title)
	local card = create("Frame", {
		Parent = parent, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = WHITE, BackgroundTransparency = Theme.CardT,
	})
	corner(card, 10)
	stroke(card, Theme.BorderT)
	list(card, 0)
	local g = setmetatable({ Window = window, Card = card, _order = 0, _rows = 0 }, Group)
	if title and title ~= "" then
		g._order += 1
		local head = create("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = g._order })
		create("TextLabel", {
			Parent = head, Size = UDim2.new(1, -32, 1, 0), Position = UDim2.fromOffset(16, 2), Text = title,
			TextColor3 = Theme.Dim, TextSize = 12, FontFace = FontBold, TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	return g
end

-- Creates a row. Returns row, right (a right-aligned horizontal container)
function Group:_row(name, height)
	self._order += 1
	self._rows += 1
	local row = create("Frame", {
		Parent = self.Card, Size = UDim2.new(1, 0, 0, height or 42), BackgroundTransparency = 1, LayoutOrder = self._order,
	})
	if self._rows > 1 then
		create("Frame", {
			Parent = row, Size = UDim2.new(1, -28, 0, 1), Position = UDim2.fromOffset(14, 0),
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.94,
		})
	end
	local label
	if name then
		label = create("TextLabel", {
			Parent = row, Size = UDim2.new(0.5, -16, 1, 0), Position = UDim2.fromOffset(16, 0), Text = name,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local right = create("Frame", {
		Parent = row, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
	})
	list(right, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	return row, right, label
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

--// Toggle
function Group:AddToggle(name, opts)
	opts = opts or {}
	local win = self.Window
	local _, right = self:_row(name)
	local obj = { Type = "Toggle", Value = opts.Default == true, Callback = opts.Callback }

	if opts.Color then
		obj.Swatch = makeSwatch(win, right, {
			Default = opts.Color, Alpha = opts.ColorAlpha, AllowAlpha = opts.AllowAlpha, Callback = opts.ColorCallback,
			Flag = opts.Flag and (opts.ColorFlag or (opts.Flag .. "_Color")) or opts.ColorFlag,
			AlphaFlag = opts.Flag and (opts.Flag .. "_Alpha") or nil, LayoutOrder = 1,
		})
	end

	local track = create("TextButton", {
		Parent = right, Size = UDim2.fromOffset(38, 20), BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.88, LayoutOrder = 2,
	})
	corner(track, 10)
	local knob = create("Frame", {
		Parent = track, Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = WHITE,
	})
	corner(knob, 7)

	local function render(animate)
		local t = animate and 0.15 or 0
		local on = obj.Value
		tween(track, {
			BackgroundColor3 = on and Theme.Accent or WHITE,
			BackgroundTransparency = on and 0 or 0.88,
		}, t)
		tween(knob, {
			Position = UDim2.new(0, on and 21 or 3, 0.5, 0),
			BackgroundColor3 = on and Theme.OnAccent or WHITE,
		}, t)
	end
	render(false)
	bindAccent(track, function() render(false) end)

	function obj:Set(v, silent)
		self.Value = v == true
		render(true)
		if not silent then fire(self, self.Value) else if self.Flag then Jade.Flags[self.Flag] = self.Value end end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(d == true) end

	track.MouseButton1Click:Connect(function() obj:Set(not obj.Value) end)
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
	local row = self:_row(nil, 52)
	local obj = { Type = "Slider", Value = math.clamp(opts.Default or min, min, max), Callback = opts.Callback }

	create("TextLabel", {
		Parent = row, Size = UDim2.new(0.6, -16, 0, 26), Position = UDim2.fromOffset(16, 4), Text = name,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local valueLbl = create("TextLabel", {
		Parent = row, Size = UDim2.new(0.4, -16, 0, 26), Position = UDim2.new(0.6, 0, 0, 4), TextColor3 = Theme.Dim,
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12,
	})
	local hit = create("Frame", { Parent = row, Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 28), BackgroundTransparency = 1 })
	local track = create("Frame", {
		Parent = hit, Size = UDim2.new(1, 0, 0, 4), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.88,
	})
	corner(track, 2)
	local fill = create("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent })
	corner(fill, 2)
	bindAccent(fill, function(c) fill.BackgroundColor3 = c end)
	local knob = create("Frame", {
		Parent = track, Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE,
	})
	corner(knob, 6)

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
		if not silent then fire(self, self.Value) elseif self.Flag then Jade.Flags[self.Flag] = self.Value end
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
	local _, right = self:_row(name)
	local obj = { Type = "Dropdown", Callback = opts.Callback, Options = options, Multi = multi }
	if multi then
		obj.Value = {}
		for _, d in ipairs(opts.Default or {}) do obj.Value[d] = true end
	else
		obj.Value = opts.Default or options[1]
	end

	local box = create("TextButton", {
		Parent = right, Size = UDim2.fromOffset(124, 26), BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT,
	})
	corner(box, 6)
	local txt = create("TextLabel", {
		Parent = box, Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(10, 0), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chev = chevron(box, Theme.Dim)
	chev.Position = UDim2.new(1, -14, 0.5, 0)

	local function display()
		if multi then
			local t = {}
			for _, o in ipairs(obj.Options) do if obj.Value[o] then table.insert(t, o) end end
			txt.Text = #t > 0 and table.concat(t, ", ") or "None"
		else
			txt.Text = tostring(obj.Value or "None")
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
		if not silent then fire(self, self.Value) elseif self.Flag then Jade.Flags[self.Flag] = self.Value end
	end
	function obj:Get() return self.Value end
	function obj:SetOptions(list2)
		self.Options = list2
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

	local function open()
		local pop = win:_popup(box, box.AbsoluteSize.X, nil, true)
		win.PopupOwner = obj
		pad(pop, 4)
		list(pop, 2)
		for i, o in ipairs(obj.Options) do
			local b = create("TextButton", {
				Parent = pop, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = i, BackgroundColor3 = WHITE, BackgroundTransparency = 1,
			})
			corner(b, 6)
			local lbl = create("TextLabel", {
				Parent = b, Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(10, 0), Text = tostring(o), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			local function selected()
				if multi then return obj.Value[o] == true end
				return obj.Value == o
			end
			local tick = create("Frame", {
				Parent = b, Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				BackgroundColor3 = Theme.Accent, Visible = selected(),
			})
			corner(tick, 3)
			b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.92 }, 0.1) end)
			b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.1) end)
			b.MouseButton1Click:Connect(function()
				if multi then
					local nv = table.clone(obj.Value)
					nv[o] = not nv[o] or nil
					obj:Set(nv)
					tick.Visible = selected()
				else
					obj:Set(o)
					win:_closePopup()
				end
			end)
		end
	end
	box.MouseButton1Click:Connect(open)
	register(obj, opts)
	return obj
end

--// Segmented
function Group:AddSegmented(name, opts)
	opts = opts or {}
	local options = opts.Options or {}
	local row = self:_row(nil, name and 64 or 42)
	local obj = { Type = "Segmented", Value = opts.Default or options[1], Callback = opts.Callback }
	local top = 8
	if name then
		create("TextLabel", {
			Parent = row, Size = UDim2.new(1, -32, 0, 24), Position = UDim2.fromOffset(16, 6), Text = name,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		top = 32
	end
	local bar = create("Frame", {
		Parent = row, Size = UDim2.new(1, -32, 0, 26), Position = UDim2.fromOffset(16, name and top or 8),
		BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT,
	})
	corner(bar, 7)
	pad(bar, 2)
	list(bar, 2, Enum.FillDirection.Horizontal)
	local buttons = {}
	local function render()
		for o, b in pairs(buttons) do
			local on = obj.Value == o
			tween(b, { BackgroundTransparency = on and 0 or 1, BackgroundColor3 = on and Theme.Accent or WHITE }, 0.12)
			b.TextColor3 = on and Theme.OnAccent or Theme.Dim
		end
	end
	for i, o in ipairs(options) do
		local b = create("TextButton", {
			Parent = bar, Size = UDim2.new(1 / #options, -2 * (#options - 1) / #options, 1, 0), LayoutOrder = i,
			Text = tostring(o), TextSize = 12, BackgroundColor3 = WHITE,
		})
		corner(b, 5)
		buttons[o] = b
		b.MouseButton1Click:Connect(function() obj:Set(o) end)
	end
	function obj:Set(v, silent)
		self.Value = v
		render()
		if not silent then fire(self, v) elseif self.Flag then Jade.Flags[self.Flag] = v end
	end
	function obj:Get() return self.Value end
	function obj:Serialize() return self.Value end
	function obj:Load(d) self:Set(d) end
	bindAccent(bar, render)
	render()
	register(obj, opts)
	return obj
end

--// ColorPicker row
function Group:AddColorPicker(name, opts)
	opts = opts or {}
	local _, right = self:_row(name)
	local sw = makeSwatch(self.Window, right, {
		Default = opts.Default, Alpha = opts.Alpha, AllowAlpha = opts.AllowAlpha, Callback = opts.Callback,
		Flag = opts.Flag, AlphaFlag = opts.Flag and (opts.Flag .. "_Alpha") or nil,
	})
	return sw
end

--// Keybind
function Group:AddKeybind(name, opts)
	opts = opts or {}
	local win = self.Window
	local _, right = self:_row(name)
	local obj = { Type = "Keybind", Value = opts.Default, Mode = opts.Mode or "Toggle", State = false, Callback = opts.Callback }
	local btn = create("TextButton", {
		Parent = right, Size = UDim2.fromOffset(84, 24), BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT,
		Text = keyName(obj.Value), TextColor3 = Theme.Dim, TextSize = 12,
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
		Parent = right, Size = UDim2.fromOffset(124, 26), BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT,
		Text = obj.Value, PlaceholderText = opts.Placeholder or "", PlaceholderColor3 = Theme.Dim, TextSize = 12,
		ClipsDescendants = true,
	})
	corner(box, 6)
	function obj:Set(v, silent)
		self.Value = tostring(v)
		box.Text = self.Value
		if not silent then fire(self, self.Value) elseif self.Flag then Jade.Flags[self.Flag] = self.Value end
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
	local row = self:_row(nil, 42)
	local btn = create("TextButton", {
		Parent = row, Size = UDim2.new(1, -32, 0, 28), Position = UDim2.fromOffset(16, 7), Text = name,
		BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT, TextSize = 13,
	})
	corner(btn, 7)
	btn.MouseEnter:Connect(function() tween(btn, { BackgroundTransparency = 0.86 }, 0.1) end)
	btn.MouseLeave:Connect(function() tween(btn, { BackgroundTransparency = Theme.ControlT }, 0.1) end)
	btn.MouseButton1Click:Connect(function()
		if callback then task.spawn(callback) end
	end)
	return { Button = btn, SetText = function(_, t) btn.Text = t end }
end

--// Label
function Group:AddLabel(text)
	local row = self:_row(nil, 32)
	local lbl = create("TextLabel", {
		Parent = row, Size = UDim2.new(1, -32, 1, 0), Position = UDim2.fromOffset(16, 0), Text = text,
		TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 12,
	})
	return { Label = lbl, SetText = function(_, t) lbl.Text = t end }
end

--// Preview (ViewportFrame) ----------------------------------------------------
local function newPreview(window, parent)
	local holder = create("Frame", { Parent = parent, BackgroundTransparency = 1 })
	local vp = create("ViewportFrame", {
		Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 160), LightColor = WHITE, LightDirection = Vector3.new(-0.3, -0.6, -0.7),
	})
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vp
	vp.CurrentCamera = cam

	local P = { Frame = holder, Viewport = vp, Camera = cam, Yaw = 0, Spin = true, Model = nil, Center = Vector3.zero, Dist = 10 }

	function P:SetModel(model)
		if self.Model then self.Model:Destroy() self.Model = nil end
		if not model then return end
		local ok, clone = pcall(function() return model:Clone() end)
		if not ok or not clone then return end
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BaseScript") then d:Destroy() end
		end
		clone.Parent = vp
		local cf, size
		if clone:IsA("Model") then cf, size = clone:GetBoundingBox() else cf, size = clone.CFrame, clone.Size end
		self.Model, self.Pivot, self.Center = clone, cf.Rotation, cf.Position
		local fov = math.rad(cam.FieldOfView)
		self.Dist = (math.max(size.Y, size.X) / 2) / math.tan(fov / 2) * 1.25 + size.Z / 2
		self:_update()
	end

	function P:SetPlayer(plr)
		plr = plr or Players.LocalPlayer
		local char = plr.Character or plr.CharacterAdded:Wait()
		local prev = char.Archivable
		char.Archivable = true
		self:SetModel(char)
		char.Archivable = prev
	end

	function P:_update()
		if not self.Model then return end
		local frame = CFrame.new(self.Center) * self.Pivot * CFrame.Angles(0, self.Yaw, 0)
		cam.CFrame = CFrame.lookAt((frame * CFrame.new(0, 0, -self.Dist)).Position, self.Center)
	end

	table.insert(window.Conns, RunService.RenderStepped:Connect(function(dt)
		if P.Spin and P.Model and holder.Visible and window.Main.Visible and window.Current and window.Current.Frame.Visible then
			P.Yaw += dt * 0.6
			P:_update()
		end
	end))
	return P
end

--// Page -----------------------------------------------------------------------
local function newColumn(parent)
	local col = create("ScrollingFrame", {
		Parent = parent, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
		ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.7, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	list(col, 14)
	pad(col, 0, 6, 14, 0)
	return col
end

local function newPage(window, name, opts)
	opts = opts or {}
	local frame = create("Frame", { Parent = window.Body, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local pg = setmetatable({ Window = window, Name = name, Frame = frame }, Page)
	pg.Left = newColumn(frame)
	if opts.Preview then
		pg.Left.Position = UDim2.fromOffset(14, 0)
		pg.Left.Size = UDim2.new(0, opts.LeftWidth or 252, 1, -14)
		pg.Preview = newPreview(window, frame)
		pg.Preview.Frame.Position = UDim2.new(0, (opts.LeftWidth or 252) + 30, 0, 0)
		pg.Preview.Frame.Size = UDim2.new(1, -((opts.LeftWidth or 252) + 44), 1, -14)
	else
		pg.Left.Position = UDim2.fromOffset(14, 0)
		pg.Left.Size = UDim2.new(0.5, -21, 1, -14)
		pg.Right = newColumn(frame)
		pg.Right.Position = UDim2.new(0.5, 7, 0, 0)
		pg.Right.Size = UDim2.new(0.5, -21, 1, -14)
	end
	return pg
end

-- side: "Left" (default) or "Right"
function Page:AddGroup(title, side)
	local col = (side == "Right" and self.Right) or self.Left
	return newGroup(self.Window, col, title)
end

--// Tab / Section --------------------------------------------------------------
function Tab:_style(selected)
	tween(self.Button, { BackgroundTransparency = selected and 0.88 or 1 }, 0.12)
	local c = selected and Theme.Text or Theme.Dim
	self.Label.TextColor3 = c
	if self.Icon then self.Icon.ImageColor3 = selected and Theme.Accent or Theme.Dim end
end

function Tab:_ensureDefault()
	if #self.Pages > 0 then return self.Pages[1] end
	local pg = newPage(self.Window, self.Name, self.Opts)
	pg.Tab = self
	table.insert(self.Pages, pg)
	self.Window:_autoSelect(self, pg)
	return pg
end

function Tab:AddGroup(title, side)
	return self:_ensureDefault():AddGroup(title, side)
end

-- shortcut used for tabs with a preview but no sub-tabs
function Tab:GetPage() return self:_ensureDefault() end

function Tab:AddSubTab(name, opts)
	local win = self.Window
	local pg = newPage(win, name, opts)
	pg.Tab = self
	table.insert(self.Pages, pg)

	local b = create("TextButton", {
		Parent = self.SubHolder, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = WHITE, BackgroundTransparency = 1,
		LayoutOrder = #self.Pages,
	})
	corner(b, 7)
	local hasIcon = opts and opts.Icon
	local icon = makeIcon(b, opts and opts.Icon, Theme.Dim, 14, UDim2.new(0, 10, 0.5, 0))
	local lbl = create("TextLabel", {
		Parent = b, Size = UDim2.new(1, -34, 1, 0), Position = UDim2.fromOffset(hasIcon and 32 or 12, 0), Text = name, TextSize = 13,
		TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left,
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

	local btn = create("TextButton", {
		Parent = self.Holder, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = WHITE, BackgroundTransparency = 1,
	})
	corner(btn, 7)
	tab.Button = btn
	tab.Icon = makeIcon(btn, opts.Icon, Theme.Dim, 16, UDim2.new(0, 12, 0.5, 0))
	tab.Label = create("TextLabel", {
		Parent = btn, Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(opts.Icon and 38 or 14, 0), Text = opts.Name,
		TextSize = 14, TextColor3 = Theme.Dim, TextXAlignment = Enum.TextXAlignment.Left,
	})
	tab.SubHolder = create("Frame", {
		Parent = self.Holder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		Visible = false,
	})
	list(tab.SubHolder, 2)
	pad(tab.SubHolder, 2, 0, 2, 14)

	btn.MouseButton1Click:Connect(function()
		if #tab.Pages > 0 then win:Select(tab, tab.ActivePage or tab.Pages[1]) end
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

function Window:Select(tab, page)
	self:_closePopup()
	for _, t in ipairs(self.Tabs) do
		t:_style(t == tab)
		t.SubHolder.Visible = (t == tab) and t.Pages[1] ~= nil and t.Pages[1].SubButton ~= nil
		for _, pg in ipairs(t.Pages) do
			local sel = pg == page
			pg.Frame.Visible = sel
			if pg.SubButton then
				tween(pg.SubButton, { BackgroundTransparency = sel and 0.9 or 1 }, 0.12)
				pg.SubLabel.TextColor3 = sel and Theme.Text or Theme.Dim
				if pg.SubIcon then pg.SubIcon.ImageColor3 = sel and Theme.Accent or Theme.Dim end
			end
		end
	end
	tab.ActivePage = page
	self.Current, self.CurrentTab = page, tab
end

function Window:AddSection(name)
	local sec = setmetatable({ Window = self }, Section)
	self._navOrder += 1
	local holder = create("Frame", {
		Parent = self.Nav, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		LayoutOrder = self._navOrder,
	})
	list(holder, 3)
	create("TextLabel", {
		Parent = holder, Size = UDim2.new(1, 0, 0, 22), Text = name, TextSize = 12, FontFace = FontBold,
		TextColor3 = Color3.fromRGB(190, 190, 198), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = -1,
	}).Position = UDim2.fromOffset(2, 0)
	sec.Holder = holder
	return sec
end

function Window:SetVisible(v)
	self.Main.Visible = v
	if self.Blur then self.Blur.Enabled = v end
	if not v then self:_closePopup() end
end

function Window:Toggle() self:SetVisible(not self.Main.Visible) end

function Window:Notify(o)
	o = o or {}
	local card = create("Frame", {
		Parent = self.Notes, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Popup, BackgroundTransparency = 1,
	})
	corner(card, 8)
	local s = stroke(card, 1)
	pad(card, 10, 12)
	list(card, 2)
	local t1 = create("TextLabel", {
		Parent = card, Size = UDim2.new(1, 0, 0, 16), Text = o.Title or "Jade", FontFace = FontBold,
		TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1, LayoutOrder = 1,
	})
	local t2 = create("TextLabel", {
		Parent = card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = o.Text or "",
		TextColor3 = Theme.Dim, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 1, LayoutOrder = 2,
	})
	tween(card, { BackgroundTransparency = 0.05 }, 0.2)
	tween(s, { Transparency = 0.88 }, 0.2)
	tween(t1, { TextTransparency = 0 }, 0.2)
	tween(t2, { TextTransparency = 0 }, 0.2)
	task.delay(o.Duration or 4, function()
		if not card.Parent then return end
		tween(card, { BackgroundTransparency = 1 }, 0.25)
		tween(s, { Transparency = 1 }, 0.25)
		tween(t1, { TextTransparency = 1 }, 0.25)
		tween(t2, { TextTransparency = 1 }, 0.25)
		task.wait(0.3)
		card:Destroy()
	end)
end

function Window:Unload()
	self:_closePopup()
	for _, c in ipairs(self.Conns) do c:Disconnect() end
	if self.Blur then self.Blur:Destroy() end
	self.Gui:Destroy()
	for i, w in ipairs(Jade.Windows) do if w == self then table.remove(Jade.Windows, i) break end end
end

function Jade:CreateWindow(opts)
	opts = opts or {}
	if opts.ConfigFolder then Jade.ConfigFolder = opts.ConfigFolder end
	local win = setmetatable({
		Tabs = {}, Conns = {}, PopupConns = {}, _navOrder = 0, Key = opts.ToggleKey or Enum.KeyCode.Insert,
	}, Window)
	table.insert(Jade.Windows, win)

	local size = opts.Size or UDim2.fromOffset(780, 580)
	local gui = create("ScreenGui", {
		Name = opts.Name or "Jade", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000,
	})
	if typeof(protect_gui) == "function" then pcall(protect_gui, gui) end
	gui.Parent = guiParent()
	win.Gui = gui

	if opts.Blur ~= false then
		win.Blur = create("BlurEffect", { Size = opts.BlurSize or 12, Parent = Lighting })
	end

	local main = create("Frame", {
		Parent = gui, Size = size, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window, BackgroundTransparency = Theme.WindowT,
	})
	corner(main, 14)
	stroke(main, 0.9)
	win.Main = main

	--// Sidebar
	local side = create("Frame", { Parent = main, Size = UDim2.new(0, 214, 1, 0), BackgroundTransparency = 1 })
	local head = create("Frame", { Parent = side, Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1 })
	if opts.Logo then
		create("ImageLabel", {
			Parent = head, Image = opts.Logo, Size = UDim2.fromOffset(56, 56), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), ScaleType = Enum.ScaleType.Fit,
		})
	else
		create("TextLabel", {
			Parent = head, Size = UDim2.fromScale(1, 1), Text = opts.Title or "Jade", TextSize = 22, FontFace = FontBold,
		})
	end

	win.Nav = create("ScrollingFrame", {
		Parent = side, Position = UDim2.fromOffset(10, 74), Size = UDim2.new(1, -20, 1, -74 - 72),
		BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	list(win.Nav, 8)

	-- profile chip
	local prof = opts.Profile or {}
	local chip = create("TextButton", {
		Parent = side, Size = UDim2.new(1, -20, 0, 48), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -12),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.94,
	})
	corner(chip, 10)
	local textX = 14
	if prof.Avatar then
		local av = create("ImageLabel", {
			Parent = chip, Image = prof.Avatar, Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
		})
		corner(av, 15)
		textX = 48
	end
	create("TextLabel", {
		Parent = chip, Size = UDim2.new(1, -textX - 30, 0, 18), Position = UDim2.fromOffset(textX, 8), Text = prof.Name or Players.LocalPlayer.Name,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	create("TextLabel", {
		Parent = chip, Size = UDim2.new(1, -textX - 30, 0, 14), Position = UDim2.fromOffset(textX, 25), Text = prof.Subtitle or "",
		TextColor3 = Theme.Dim, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local pc = chevron(chip, Theme.Dim)
	pc.Position = UDim2.new(1, -18, 0.5, 0)
	pc.Rotation = -90
	chip.MouseButton1Click:Connect(function()
		if prof.Callback then task.spawn(prof.Callback) end
	end)

	--// Panel
	local panel = create("Frame", {
		Parent = main, Position = UDim2.fromOffset(214, 12), Size = UDim2.new(1, -226, 1, -24), BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.05, ClipsDescendants = true,
	})
	corner(panel, 12)
	win.Panel = panel

	local top = create("Frame", { Parent = panel, Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 })
	win.Body = create("Frame", { Parent = panel, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -56), BackgroundTransparency = 1 })

	-- config bar
	local cfg = create("Frame", {
		Parent = top, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(168, 30),
		BackgroundColor3 = WHITE, BackgroundTransparency = Theme.CardT + 0.005,
	})
	corner(cfg, 8)
	stroke(cfg, 0.9)
	local saveBtn = create("TextButton", { Parent = cfg, Size = UDim2.fromOffset(32, 30), Text = "↓", TextColor3 = Theme.Text, TextSize = 15 })
	create("Frame", { Parent = cfg, Position = UDim2.fromOffset(32, 6), Size = UDim2.new(0, 1, 1, -12), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9 })
	local nameBtn = create("TextButton", { Parent = cfg, Position = UDim2.fromOffset(33, 0), Size = UDim2.new(1, -33, 1, 0) })
	local cfgLabel = create("TextLabel", {
		Parent = nameBtn, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -34, 1, 0), Text = "No Config", TextColor3 = Theme.Dim,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local cc = chevron(nameBtn, Theme.Dim)
	cc.Position = UDim2.new(1, -16, 0.5, 0)

	local gear = create("TextButton", {
		Parent = top, Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 13),
		BackgroundColor3 = WHITE, BackgroundTransparency = Theme.ControlT, Text = "⚙", TextSize = 16, TextColor3 = Theme.Dim,
	})
	corner(gear, 15)

	--// Overlay layer (popups / notifications)
	win.Overlay = create("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10 })
	win.Blocker = create("TextButton", { Parent = win.Overlay, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 1 })
	win.Blocker.MouseButton1Click:Connect(function() win:_closePopup() end)
	win.Notes = create("Frame", {
		Parent = win.Overlay, Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1, ZIndex = 5,
	})
	list(win.Notes, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

	--// Config + settings popups
	local currentConfig
	local function setConfig(n)
		currentConfig = n
		cfgLabel.Text = n or "No Config"
		cfgLabel.TextColor3 = n and Theme.Text or Theme.Dim
	end

	nameBtn.MouseButton1Click:Connect(function()
		if win.PopupOwner == nameBtn and win.Popup then win:_closePopup() return end
		local pop = win:_popup(cfg, 168, nil, false)
		win.PopupOwner = nameBtn
		pad(pop, 4)
		list(pop, 2)
		local names = Jade:ListConfigs()
		if #names == 0 then
			create("TextLabel", { Parent = pop, Size = UDim2.new(1, 0, 0, 26), Text = "No saved configs", TextColor3 = Theme.Dim, TextSize = 12 })
		end
		for i, n in ipairs(names) do
			local b = create("TextButton", { Parent = pop, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i, BackgroundColor3 = WHITE, BackgroundTransparency = 1 })
			corner(b, 6)
			create("TextLabel", {
				Parent = b, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), Text = n, TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			})
			b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.92 }, 0.1) end)
			b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.1) end)
			b.MouseButton1Click:Connect(function()
				if Jade:LoadConfig(n) then
					setConfig(n)
					win:Notify({ Title = "Config", Text = "Loaded " .. n })
				else
					win:Notify({ Title = "Config", Text = "Could not load " .. n })
				end
				win:_closePopup()
			end)
		end
	end)

	saveBtn.MouseButton1Click:Connect(function()
		if win.PopupOwner == saveBtn and win.Popup then win:_closePopup() return end
		local pop = win:_popup(cfg, 230, nil, false)
		win.PopupOwner = saveBtn
		local g = newGroup(win, pop)
		local nameBox = g:AddTextbox("Name", { Default = currentConfig or "", Placeholder = "config name" })
		g:AddButton("Save", function()
			local n = nameBox:Get():gsub("[^%w_%- ]", "")
			if Jade:SaveConfig(n) then
				setConfig(n)
				win:Notify({ Title = "Config", Text = "Saved " .. n })
				win:_closePopup()
			end
		end)
		g:AddButton("Delete current", function()
			if currentConfig then
				Jade:DeleteConfig(currentConfig)
				setConfig(nil)
				win:_closePopup()
			end
		end)
	end)

	gear.MouseButton1Click:Connect(function()
		if win.PopupOwner == gear and win.Popup then win:_closePopup() return end
		local pop = win:_popup(gear, 240, nil, true)
		win.PopupOwner = gear
		local g = newGroup(win, pop, "Settings")
		g:AddKeybind("Menu key", { Default = win.Key, Mode = "Press", OnChange = function(k) win.Key = k or win.Key end })
		g:AddColorPicker("Accent", { Default = Theme.Accent, Callback = function(c) Jade:SetAccent(c) end })
		g:AddButton("Unload", function() win:Unload() end)
	end)

	--// Dragging (sidebar header + panel top bar)
	local function draggable(handle)
		handle.InputBegan:Connect(function(input)
			if not isPress(input) then return end
			local start, origin = input.Position, main.Position
			local mc, ec
			mc = UIS.InputChanged:Connect(function(i)
				if isMove(i) then
					local d = i.Position - start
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

	--// Toggle key
	table.insert(win.Conns, UIS.InputBegan:Connect(function(input, gp)
		if input.KeyCode == win.Key and not Jade.Listening and not UIS:GetFocusedTextBox() then
			win:Toggle()
		end
	end))

	return win
end

return Jade
