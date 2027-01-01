--[[
	Pepsi UI v2.4
	The Pepsi Hub interface library. PC and mobile, fully themeable, animated, with sounds.

	-------------------------------------------------------------------------
	Quick start
	-------------------------------------------------------------------------
	local UI = PepsiUI -- the Pepsi Hub loader loads this file and hands it to your script

	local Window = UI:CreateWindow({
		Title = "Pepsi Hub",          -- big name in the sidebar
		Subtitle = "Blox Fruits",     -- small text under it
		Badge = "Free",               -- optional little chip after the name
		Logo = 123456,                -- leave out for the Pepsi Hub logo; asset id or icon name
		ToggleKey = Enum.KeyCode.RightControl,
		Navigation = "Sidebar",       -- tabs down the side, or "Top" (users can switch in Settings)
	})

	local Main = Window:Tab({ Name = "Main", Icon = "house", Description = "Farming and stuff" })
	local Farm = Main:Section({ Name = "Farm", Icon = "wheat", Side = "Left" })

	Farm:Toggle({ Name = "Auto farm", Flag = "AutoFarm", Callback = function(on) end })
	Farm:Slider({ Name = "Speed", Min = 16, Max = 200, Default = 60, Suffix = " ws" })
	Farm:RangeSlider({ Name = "Delay", Min = 0, Max = 100, Default = { 20, 60 }, Suffix = "ms" })
	Farm:Dropdown({ Name = "Mob", Options = { "Bandit", "Pirate" }, Default = "Bandit" })

	Window:BuildSettings()   -- ready made Settings tab: theme editor, sounds, configs...
	Window:LoadAutoload()

	-------------------------------------------------------------------------
	Containers
	-------------------------------------------------------------------------
	Window:Category("Name")                       sidebar group label
	Window:Tab({ Name, Icon, Description, Badge })  -> Tab
	Tab:SubTab("Name") / Tab:Page("Name")         -> Tab (pill bar on top)
	Tab:Section({ Name, Icon, Description, Side = "Left"/"Right"/"Full",
	              Collapsible, Collapsed, Badge })  -> Section
	Tab:TabBox({ Side }) -> TabBox ; TabBox:Tab("Name") -> Section   (tabs are the card header)
	Toggle:Settings() -> Section that slides open under the toggle (gear icon)
	Section:Group({ DependsOn = element, Value = true }) -> Section that shows only when the
	                                                      element has that value

	-------------------------------------------------------------------------
	Elements (all take Name, Description, Tooltip, Flag, Callback, Default)
	-------------------------------------------------------------------------
	:Toggle({ Style = "Checkbox"/"Switch", Risky })  :AddKeybind{} :AddColorpicker{}
	        (no Style = follows the "Toggles" setting in Settings, a switch by default)
	:Slider({ Min, Max, Default, Increment, Suffix, Prefix, Format = function(v) end })
	:RangeSlider({ Min, Max, Default = { a, b }, Increment, MinGap, Suffix })
	:Dropdown({ Options, Default, Multi, Search, AllowNull, Icons, Players = true })
	:Button({ Style = "Primary"/"Danger"/"Outline"/"Ghost", Icon, Confirm, Hold, Cooldown })
	:Buttons({ { Name, Callback, Style }, ... })     several buttons in one row
	:Textbox({ Placeholder, Numeric, Password, MaxLength, Multiline, Validate, ClearOnFocus })
	:Keybind({ Default, Mode = "Toggle"/"Hold"/"Always", ChangedCallback })
	:Colorpicker({ Default, Transparency = 0, Rainbow })
	:Stepper({ Min, Max, Default, Step })
	:Segmented({ Options, Default })                 pill switcher
	:Radio({ Options, Default })                     one of many
	:Checkboxes({ Options, Default = { ... } })      many of many
	:Chips({ Options, Default, Multi })              tag picker that wraps
	:Paragraph({ Title, Content, Icon }) :Label(text) :Divider(text)
	:Progress({ Value, Max, Suffix }) :Stats({ { Name, Value, Icon } }) :Graph({ Max })
	:Console({ Lines }) :Code({ Text }) :Image({ Image, Height }) :Viewport({ Object, Height })
	:Link({ Name, Url }) :Card({ Title, Content, Icon }) :Spacer(height)

	Every element has :Set(v) / :SetValue(v), :Get(), .Value, :OnChanged(fn), :Reset(),
	:SetVisible(bool), :SetLocked(bool, reason), :SetTitle(t), :SetDescription(t),
	:SetTooltip(t), :Highlight(), :DependsOn(element, value)
	Library.Flags[flag] = value ; Library.Options[flag] = element ; Library.Toggles[flag]

	-------------------------------------------------------------------------
	Library
	-------------------------------------------------------------------------
	UI:Notify({ Title, Content, Duration, Icon, Type = "Info"/"Success"/"Warning"/"Error",
	            Buttons = { { Name, Callback } } })   or UI:Notify("text", seconds)
	UI:SetTheme("Midnight") ; UI:SetThemeColor("AccentA", Color3) ; UI:SetFont("Gotham")
	UI:PlaySound("Click") ; UI:Loader({ Title, Steps }) ; UI:Unload() ; UI:OnUnload(fn)
	Window:Dialog({ Title, Content, Buttons, Input }) ; Window:Confirm(title, body, onYes)
	Window:Prompt(title, placeholder, onDone) ; Window:OpenSearch()
	Window:AddMobileButton({ Name, Icon, Callback, Toggle })
	Window:BuildHome({ Changelog, Discord }) ; Window:BuildSettings()
]]

-- ======================================================================
-- Services
-- ======================================================================
local cloneref = cloneref or function(object)
	return object
end
local function getService(name)
	local service = game:GetService(name)
	local ok, ref = pcall(cloneref, service)
	return (ok and ref) or service
end

local Players = getService("Players")
local TweenService = getService("TweenService")
local UserInputService = getService("UserInputService")
local RunService = getService("RunService")
local HttpService = getService("HttpService")
local Stats = getService("Stats")
local SoundService = getService("SoundService")
local ContentProvider = getService("ContentProvider")
local Lighting = getService("Lighting")
local TextService = getService("TextService")
local GuiService = getService("GuiService")
local TeleportService = getService("TeleportService")
local MarketplaceService = getService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
local rgb = Color3.fromRGB

local Library = {
	Version = "2.5.0",
	Flags = {},
	Options = {},
	Toggles = {},
	Keybinds = {},
	Windows = {},
	Connections = {},
	UnloadHooks = {},
	NotifyHistory = {},
	Unloaded = false,
	Mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled,
	Folder = "PepsiUI",
	-- Glass setting: registries kept on the library (not as new top-level locals)
	_GlassStrokes = {}, -- section edge -> its normal transparency
	_Soft = {}, -- inner panel (search box, tab bar, fields...) -> the transparency it has without Glass
	_Shadows = {}, -- every drop shadow (window, open button, switch knobs), hidden by Settings > Remove shadows
	_Float = {}, -- surface outside the window (notification, watermark, keybind list) -> its normal transparency
}
Library.__index = Library

-- Settings that belong to the person, not the game. Saved in PepsiUI/settings.json so every
-- Pepsi Hub script opens with the same look.
local Settings = {
	Theme = "Mono",
	Font = "Jura",
	Navigation = "Sidebar",
	ToggleStyle = "Switch",
	Onboarded = false,
	Language = "", -- "" = never asked
	Roundness = 0.97,
	Transparency = 0,
	Gradient = true,
	Animations = true,
	AnimSpeed = 1,
	SmoothDrag = true,
	OpenAnimation = "Genie",
	Sounds = false,
	Volume = 0.6,
	HoverSounds = false,
	SoundPack = "Pepsi",
	Notifications = true,
	NotifyStyle = Library.Mobile and "Island" or "Stack",
	NotifyPosition = "Bottom right",
	NotifyDuration = 1,
	Tooltips = true,
	Fizz = false,
	Snow = true,
	CursorGlow = false,
	Blur = true,
	Glass = true,
	GlassPopups = true,
	NoShadows = true,
	NoBackShadow = false,
	MenuScale = 1,
	ShowButton = true,
	Watermark = true,
	KeybindList = false,
	Collapsed = nil,
}
Library.Settings = Settings
local DefaultSettings = table.clone(Settings)

-- ======================================================================
-- Small utilities
-- ======================================================================
local function safeCall(fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Pepsi UI] callback error: " .. tostring(err))
	end
	return ok, err
end

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(Library.Connections, c)
	return c
end

local function round(n, decimals)
	local m = 10 ^ (decimals or 0)
	return math.floor(n * m + 0.5) / m
end

local function decimalsOf(step)
	if step >= 1 or step <= 0 then
		return 0
	end
	return math.max(0, math.ceil(-math.log10(step) - 1e-9))
end

local function commas(n)
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. out
end

local function abbreviate(n)
	n = tonumber(n) or 0
	local abs = math.abs(n)
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in ipairs(units) do
		if abs >= u[1] then
			local v = n / u[1]
			return (v >= 100 and string.format("%.0f", v) or v >= 10 and string.format("%.1f", v) or string.format("%.2f", v)):gsub("%.?0+$", "") .. u[2]
		end
	end
	if n % 1 ~= 0 then
		return string.format("%.2f", n):gsub("%.?0+$", "")
	end
	return tostring(n)
end
Library.Abbreviate = abbreviate
Library.Commas = commas

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local h = math.floor(seconds / 3600)
	local m = math.floor(seconds % 3600 / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end
Library.FormatTime = formatTime

-- Scores how well a query matches a piece of text: higher is better, 0 means no match.
local function fuzzyScore(query, textValue)
	query, textValue = query:lower(), textValue:lower()
	if query == "" then
		return 1
	end
	if textValue == query then
		return 1000
	end
	local start = textValue:find(query, 1, true)
	if start == 1 then
		return 800 - #textValue
	end
	if start then
		local before = textValue:sub(start - 1, start - 1)
		return (before == " " or before == "_" or before == "-") and 600 - start or 400 - start
	end
	-- Letters in order (so "atf" finds "Auto farm").
	local qi, score, last = 1, 0, 0
	for i = 1, #textValue do
		if textValue:sub(i, i) == query:sub(qi, qi) then
			score += (i == last + 1) and 6 or 2
			last = i
			qi += 1
			if qi > #query then
				return 100 + score - #textValue * 0.2
			end
		end
	end
	return 0
end
Library.FuzzyScore = fuzzyScore

-- ======================================================================
-- Signal: a tiny event object used by elements and the library.
-- ======================================================================
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ Handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local handler = { Fn = fn, Connected = true }
	table.insert(self.Handlers, handler)
	local list = self.Handlers
	local connection = { Connected = true }
	function connection.Disconnect()
		handler.Connected = false
		connection.Connected = false
		local i = table.find(list, handler)
		if i then
			table.remove(list, i)
		end
	end
	return connection
end
function Signal:Once(fn)
	local connection
	connection = self:Connect(function(...)
		connection.Disconnect()
		fn(...)
	end)
	return connection
end
function Signal:Fire(...)
	for _, handler in ipairs(table.clone(self.Handlers)) do
		if handler.Connected then
			safeCall(handler.Fn, ...)
		end
	end
end
Library.Signal = Signal
Library.ThemeChanged = Signal.new()
Library.SettingChanged = Signal.new()
Library.Unloading = Signal.new()

-- ======================================================================
-- Theme
-- Every colour in the UI is tied to one of these slots, so changing a slot repaints the
-- whole interface live (that's what the theme editor in Settings does).
-- ======================================================================
local ThemeSlots = {
	{ "AccentA", "Accent" },
	{ "AccentB", "Accent 2" },
	{ "Background", "Background" },
	{ "Sidebar", "Sidebar" },
	{ "Section", "Sections" },
	{ "Element", "Elements" },
	{ "ElementHover", "Element hover" },
	{ "Field", "Inputs" },
	{ "Stroke", "Outlines" },
	{ "Text", "Text" },
	{ "SubText", "Secondary text" },
	{ "Dim", "Muted text" },
	{ "Success", "Success" },
	{ "Warning", "Warning" },
	{ "Error", "Error" },
}
Library.ThemeSlots = ThemeSlots

local DefaultTheme = {
	-- One clean Pepsi blue. Turn on "Gradient accents" in Settings to blend in Accent 2.
	AccentA = rgb(86, 134, 240),
	AccentB = rgb(86, 134, 240),
	Background = rgb(13, 13, 14),
	Sidebar = rgb(16, 16, 17),
	Section = rgb(19, 19, 21),
	Element = rgb(29, 29, 32),
	ElementHover = rgb(36, 36, 40),
	Field = rgb(15, 15, 16),
	Stroke = rgb(255, 255, 255),
	Text = rgb(236, 236, 238),
	SubText = rgb(146, 146, 152),
	Dim = rgb(92, 92, 98),
	Success = rgb(62, 214, 128),
	Warning = rgb(255, 184, 64),
	Error = rgb(255, 76, 76),
}

-- Presets only list what they change; everything else comes from the Pepsi look.
local Themes = {
	Pepsi = {},
	-- Evergreen with a Christmas red accent and a holly green second accent. Gentle snow falls
	-- behind the content while this theme is on (Settings > Motion > Snowfall).
	Christmas = {
		AccentA = rgb(222, 52, 62), AccentB = rgb(36, 168, 88),
		Background = rgb(9, 21, 16), Sidebar = rgb(11, 25, 19), Section = rgb(14, 30, 23),
		Element = rgb(21, 41, 32), ElementHover = rgb(28, 51, 40), Field = rgb(9, 20, 15),
		Text = rgb(244, 241, 234), SubText = rgb(162, 182, 168), Dim = rgb(98, 120, 106),
		Success = rgb(58, 200, 110), Warning = rgb(242, 190, 82), Error = rgb(240, 80, 80),
	},

	Midnight = {
		AccentA = rgb(92, 140, 255), AccentB = rgb(156, 92, 255),
		Background = rgb(9, 10, 18), Sidebar = rgb(12, 13, 24), Section = rgb(16, 18, 32),
		Element = rgb(23, 26, 44), ElementHover = rgb(30, 34, 57), Field = rgb(11, 12, 22),
		SubText = rgb(138, 146, 180), Dim = rgb(84, 90, 124),
	},
	Amoled = {
		Background = rgb(0, 0, 0), Sidebar = rgb(5, 5, 7), Section = rgb(10, 10, 13),
		Element = rgb(17, 17, 22), ElementHover = rgb(25, 25, 32), Field = rgb(6, 6, 8),
	},
	Light = {
		AccentA = rgb(20, 92, 235), AccentB = rgb(0, 150, 240),
		Background = rgb(241, 242, 247), Sidebar = rgb(233, 235, 242), Section = rgb(255, 255, 255),
		Element = rgb(244, 245, 250), ElementHover = rgb(234, 236, 244), Field = rgb(230, 232, 240),
		Stroke = rgb(0, 0, 0), Text = rgb(22, 24, 33), SubText = rgb(96, 100, 120), Dim = rgb(150, 154, 172),
		Success = rgb(24, 168, 92), Warning = rgb(214, 140, 20), Error = rgb(220, 50, 60),
	},
	Ocean = {
		AccentA = rgb(40, 200, 255), AccentB = rgb(64, 92, 255),
		Background = rgb(8, 13, 20), Sidebar = rgb(10, 17, 26), Section = rgb(14, 22, 33),
		Element = rgb(20, 30, 44), ElementHover = rgb(26, 38, 56), Field = rgb(9, 15, 23),
		SubText = rgb(130, 152, 176), Dim = rgb(78, 96, 118),
	},
	Crimson = {
		AccentA = rgb(255, 58, 72), AccentB = rgb(255, 128, 64),
		Background = rgb(14, 9, 10), Sidebar = rgb(18, 11, 13), Section = rgb(24, 15, 17),
		Element = rgb(33, 21, 24), ElementHover = rgb(43, 27, 31), Field = rgb(15, 10, 11),
		SubText = rgb(170, 138, 142), Dim = rgb(110, 84, 88),
	},
	Violet = {
		AccentA = rgb(176, 112, 255), AccentB = rgb(108, 72, 255),
		Background = rgb(12, 10, 18), Sidebar = rgb(15, 13, 23), Section = rgb(20, 17, 31),
		Element = rgb(28, 24, 42), ElementHover = rgb(36, 31, 54), Field = rgb(12, 10, 19),
		SubText = rgb(152, 140, 180), Dim = rgb(96, 86, 124),
	},
	Mint = {
		AccentA = rgb(70, 230, 170), AccentB = rgb(40, 160, 255),
		Background = rgb(9, 14, 14), Sidebar = rgb(11, 18, 18), Section = rgb(15, 24, 24),
		Element = rgb(21, 33, 33), ElementHover = rgb(27, 43, 43), Field = rgb(9, 15, 15),
		SubText = rgb(130, 166, 160), Dim = rgb(78, 108, 104),
	},
	Sunset = {
		AccentA = rgb(255, 146, 60), AccentB = rgb(255, 60, 120),
		Background = rgb(16, 11, 12), Sidebar = rgb(20, 13, 15), Section = rgb(27, 18, 20),
		Element = rgb(37, 25, 27), ElementHover = rgb(47, 32, 34), Field = rgb(17, 12, 13),
		SubText = rgb(176, 146, 142), Dim = rgb(116, 92, 90),
	},
	Rose = {
		AccentA = rgb(255, 122, 190), AccentB = rgb(196, 84, 255),
		Background = rgb(15, 10, 15), Sidebar = rgb(19, 13, 19), Section = rgb(26, 17, 26),
		Element = rgb(36, 24, 36), ElementHover = rgb(46, 31, 46), Field = rgb(16, 11, 16),
		SubText = rgb(176, 140, 170), Dim = rgb(116, 88, 112),
	},
	Forest = {
		AccentA = rgb(126, 222, 92), AccentB = rgb(32, 172, 122),
		Background = rgb(10, 13, 10), Sidebar = rgb(12, 17, 12), Section = rgb(16, 23, 16),
		Element = rgb(23, 32, 23), ElementHover = rgb(30, 41, 30), Field = rgb(10, 14, 10),
		SubText = rgb(140, 164, 138), Dim = rgb(86, 106, 84),
	},
	Gold = {
		AccentA = rgb(255, 206, 84), AccentB = rgb(255, 140, 40),
		Background = rgb(14, 12, 9), Sidebar = rgb(18, 15, 11), Section = rgb(24, 20, 15),
		Element = rgb(33, 28, 21), ElementHover = rgb(43, 36, 27), Field = rgb(15, 13, 10),
		SubText = rgb(172, 158, 132), Dim = rgb(112, 100, 80),
	},
	Cyber = {
		AccentA = rgb(0, 255, 204), AccentB = rgb(255, 0, 170),
		Background = rgb(7, 8, 14), Sidebar = rgb(9, 10, 18), Section = rgb(13, 14, 25),
		Element = rgb(19, 21, 36), ElementHover = rgb(26, 28, 48), Field = rgb(8, 9, 16),
	},
	Mono = {
		AccentA = rgb(236, 236, 242), AccentB = rgb(176, 176, 188),
		Background = rgb(10, 10, 10), Sidebar = rgb(14, 14, 14), Section = rgb(18, 18, 18),
		Element = rgb(30, 30, 30), ElementHover = rgb(40, 40, 40), Field = rgb(13, 13, 13),
		SubText = rgb(150, 150, 150), Dim = rgb(92, 92, 92),
	},
}
Library.Themes = Themes
local ThemeOrder = { "Christmas", "Pepsi", "Midnight", "Amoled", "Light", "Ocean", "Crimson", "Violet", "Mint", "Sunset", "Rose", "Forest", "Gold", "Cyber", "Mono" }
Library.ThemeOrder = ThemeOrder

local Theme = {}
for k, v in pairs(DefaultTheme) do
	Theme[k] = v
end
for k, v in pairs(Themes[Settings.Theme] or {}) do
	Theme[k] = v
end
Library.Theme = Theme

local function luminance(c)
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end
-- Text colour that reads well on top of a colour (white on dark accents, near black on light ones).
local function onColor(c)
	return luminance(c) > 0.62 and rgb(16, 16, 22) or Color3.new(1, 1, 1)
end
local function derive()
	Theme.OnAccent = onColor(Theme.AccentA:Lerp(Theme.AccentB, 0.5))
	Theme.Shadow = Color3.new(0, 0, 0)
	Theme.Light = luminance(Theme.Background) > 0.5
end
derive()

local function fromHex(value)
	if typeof(value) == "Color3" then
		return value
	end
	local s = tostring(value or ""):gsub("#", ""):gsub("%s", "")
	if #s == 3 then
		s = s:sub(1, 1):rep(2) .. s:sub(2, 2):rep(2) .. s:sub(3, 3):rep(2)
	end
	if #s ~= 6 or s:find("[^%x]") then
		return nil
	end
	local ok, c = pcall(Color3.fromHex, s)
	return ok and c or nil
end
Library.FromHex = fromHex

local function toHex(c)
	local ok, hex = pcall(function()
		return c:ToHex()
	end)
	return ok and hex:upper() or "FFFFFF"
end

-- ======================================================================
-- Theme bindings
-- ======================================================================
local Bindings = {} -- slot -> { [instance] = { [property] = true } }
for slot in pairs(DefaultTheme) do
	Bindings[slot] = {}
end
Bindings.OnAccent = {}
Bindings.Shadow = {}

-- These hold Instances with strong keys on purpose: Roblox can collect an Instance's Lua handle from a
-- weak table while the Instance is still on screen, and it would then miss theme/font/roundness changes.
-- Objects that left the game are swept out every few seconds instead (see the sweeper below).
local Gradients = {} -- UIGradient -> { a, b } slot names
local Glass = {} -- object -> base transparency
local Corners = {} -- UICorner -> base radius
local FontObjects = {} -- text object -> weight name
local Painters = {} -- functions that repaint stateful elements

local function bind(object, property, slot)
	local set = Bindings[slot]
	if not set then
		return object
	end
	for otherSlot, otherSet in pairs(Bindings) do
		if otherSlot ~= slot then
			local props = otherSet[object]
			if props then
				props[property] = nil
			end
		end
	end
	local props = set[object]
	if not props then
		props = {}
		set[object] = props
	end
	props[property] = true
	object[property] = Theme[slot]
	return object
end

local function unbind(object, property)
	for _, set in pairs(Bindings) do
		local props = set[object]
		if props then
			props[property] = nil
		end
	end
end

-- ======================================================================
-- Glass (Settings > Glass)
-- With Glass on, the window is a sheet of frosted glass: the game is blurred behind the open menu, the
-- window is a see-through tint, and every panel on it (section cards, search box, tab bars, fields...)
-- becomes a faint light veil instead of a solid block. Small controls (switches, slider tracks,
-- checkboxes) and anything painted in an accent colour stay solid so they are still easy to read.
-- ======================================================================
-- The theme slot behind an inner panel's fill, or nil when the fill is no longer a plain panel colour
-- (a selected pill that was given the accent gradient, a colour a painter set by hand...).
function Library._softSlot(object)
	local props = Bindings.Field[object]
	if props and props.BackgroundColor3 then
		return "Field"
	end
	props = Bindings.Element[object]
	if props and props.BackgroundColor3 then
		return "Element"
	end
	props = Bindings.ElementHover[object]
	if props and props.BackgroundColor3 then
		return "ElementHover"
	end
	return nil
end

-- What an inner panel's transparency becomes on glass: 16% of its normal strength, as a white veil.
function Library._softAlpha(normal)
	return 1 - (1 - normal) * 0.16
end

-- Called by tween() and setProps() for every change: remembers the normal transparency of an inner
-- panel and, with Glass on, swaps in the glass one. Returns the props to really apply.
function Library._softProps(object, props)
	local normal = props.BackgroundTransparency
	if normal ~= nil and Library._Float[object] ~= nil and Library._softSkip ~= props then
		Library._Float[object] = normal
		if Settings.GlassPopups then
			props = table.clone(props)
			props.BackgroundTransparency = Library._floatLook(normal)
			Library._softSkip = props
		end
		return props
	end
	if normal == nil or Library._Soft[object] == nil or Library._softSkip == props then
		return props
	end
	Library._Soft[object] = normal
	if Settings.Glass and Library._softSlot(object) then
		props = table.clone(props)
		props.BackgroundTransparency = Library._softAlpha(normal)
		Library._softSkip = props
	end
	return props
end

-- Glass popups (Settings > Glass popups): the things that float over the game outside the window
-- (notifications, the watermark, the keybind list, on-screen buttons) get the window's glass look:
-- a see-through tint of the theme's background instead of a solid card. Popups that sit on top of the
-- window itself (dialogs, tooltips, menus) stay solid, text over text would be unreadable.
-- Returns the transparency and the fill colour for a surface whose normal transparency is `normal`.
function Library._floatLook(normal)
	if not Settings.GlassPopups then
		return normal, Theme.Section
	end
	return 1 - (1 - normal) * (Theme.Light and 0.62 or 0.52), Theme.Background:Lerp(Color3.new(1, 1, 1), Theme.Light and 0 or 0.08)
end

function Library._float(object)
	local normal = object.BackgroundTransparency
	Library._Float[object] = normal
	if Settings.GlassPopups then
		object.BackgroundTransparency, object.BackgroundColor3 = Library._floatLook(normal)
	end
	return object
end

-- Shadows come in two kinds, each with its own switch in Settings:
--   "Remove shadows"            the soft, fading shadow AROUND things (window, open button, switch knobs)
--   "Remove shadow behind UI"   the dark shade BEHIND the window, seen through it on Glass or Transparency
-- Every shadow is registered here as it is made, with the setting that hides it.
function Library._shadow(object, setting)
	setting = setting or "NoShadows"
	Library._Shadows[object] = setting
	object.Visible = not Settings[setting]
	return object
end

function Library._applyShadows()
	for object, setting in pairs(Library._Shadows) do
		if object.Parent then
			object.Visible = not Settings[setting]
		end
	end
end

local function painter(fn)
	table.insert(Painters, fn)
	return fn
end

local function accentSequence(a, b)
	local ca = Theme[a or "AccentA"] or Theme.AccentA
	local cb = Theme[b or "AccentB"] or Theme.AccentB
	if not Settings.Gradient and (a or "AccentA") == "AccentA" and (b or "AccentB") == "AccentB" then
		cb = ca
	end
	-- A straight RGB blend between far-apart hues (red and green) goes muddy brown in the middle,
	-- so those pairs keep each colour solid and only blend over a short stretch in the centre.
	local h1, s1 = ca:ToHSV()
	local h2, s2 = cb:ToHSV()
	local dh = math.abs(h2 - h1)
	dh = math.min(dh, 1 - dh)
	if dh > 0.2 and s1 > 0.25 and s2 > 0.25 then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, ca),
			ColorSequenceKeypoint.new(0.4, ca),
			ColorSequenceKeypoint.new(0.6, cb),
			ColorSequenceKeypoint.new(1, cb),
		})
	end
	return ColorSequence.new(ca, cb)
end

-- ======================================================================
-- Fonts
-- ======================================================================
local FontFamilies = {}
local FontNames = {}
do
	local list = {
		{ "Builder Sans", "BuilderSans", "rbxasset://fonts/families/BuilderSans.json" },
		{ "Gotham", "Gotham", "rbxasset://fonts/families/GothamSSm.json" },
		{ "Montserrat", "Montserrat", "rbxasset://fonts/families/Montserrat.json" },
		{ "Nunito", "Nunito", "rbxasset://fonts/families/Nunito.json" },
		{ "Ubuntu", "Ubuntu", "rbxasset://fonts/families/Ubuntu.json" },
		{ "Roboto", "Roboto", "rbxasset://fonts/families/Roboto.json" },
		{ "Source Sans", "SourceSans", "rbxasset://fonts/families/SourceSansPro.json" },
		{ "Titillium", "TitilliumWeb", "rbxasset://fonts/families/TitilliumWeb.json" },
		{ "Oswald", "Oswald", "rbxasset://fonts/families/Oswald.json" },
		{ "Jura", "Jura", "rbxasset://fonts/families/Jura.json" },
		{ "Michroma", "Michroma", "rbxasset://fonts/families/Michroma.json" },
		{ "Fredoka", "FredokaOne", "rbxasset://fonts/families/FredokaOne.json" },
		{ "Arimo", "Arimo", "rbxasset://fonts/families/Arimo.json" },
	}
	for _, entry in ipairs(list) do
		local family = entry[3]
		pcall(function()
			local f = Font.fromEnum(Enum.Font[entry[2]])
			if f and type(f.Family) == "string" and f.Family ~= "" then
				family = f.Family
			end
		end)
		FontFamilies[entry[1]] = family
		table.insert(FontNames, entry[1])
	end
end
Library.FontNames = FontNames
local MONO_FAMILY = "rbxasset://fonts/families/RobotoMono.json"
local Weights = {
	Regular = Enum.FontWeight.Regular,
	Medium = Enum.FontWeight.Medium,
	SemiBold = Enum.FontWeight.SemiBold,
	Bold = Enum.FontWeight.Bold,
	Heavy = Enum.FontWeight.Heavy,
}

local function fontFace(weight)
	if weight == "Mono" then
		return Font.new(MONO_FAMILY, Enum.FontWeight.Medium)
	end
	local family = FontFamilies[Settings.Font] or FontFamilies["Builder Sans"]
	return Font.new(family, Weights[weight] or Enum.FontWeight.Medium)
end

local function setFont(object, weight)
	FontObjects[object] = weight
	object.FontFace = fontFace(weight)
end

-- ======================================================================
-- Tweening (respects the animation settings)
-- ======================================================================
-- While a theme change is being painted, the per-object theme tweens are kept here. If an element's own
-- painter then sets a colour itself (a switch knob that is white while on, the selected segment's text),
-- the theme tween is finished instantly first so it can't fade the element back to its base slot colour.
local ThemeTweens = nil
local function settleThemeTween(object)
	local entry = ThemeTweens and ThemeTweens[object]
	if entry then
		ThemeTweens[object] = nil
		pcall(function()
			entry.Tween:Cancel()
		end)
		for k, v in pairs(entry.Props) do
			pcall(function()
				object[k] = v
			end)
		end
	end
end
-- Anything a painter sets itself is owned by that painter from now on, not by a theme slot.
local function takeOver(object, props)
	settleThemeTween(object)
	for k in pairs(props) do
		unbind(object, k)
	end
end
local function setProps(object, props)
	if ThemeTweens then
		takeOver(object, props)
	end
	props = Library._softProps(object, props)
	for k, v in pairs(props) do
		local ok, err = pcall(function()
			object[k] = v
		end)
		if not ok and PEPSI_DEBUG then
			warn("[Pepsi UI] set " .. tostring(k) .. ": " .. tostring(err))
		end
	end
end

local function tween(object, props, time, style, direction, repeatCount, reverses)
	if object == nil then
		return
	end
	if ThemeTweens then
		takeOver(object, props)
	end
	props = Library._softProps(object, props)
	time = (time or 0.22) / math.max(0.1, Settings.AnimSpeed)
	if not Settings.Animations or time <= 0.001 then
		if repeatCount then
			return
		end
		setProps(object, props)
		return
	end
	local ok, t = pcall(function()
		return TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out, repeatCount or 0, reverses or false), props)
	end)
	if ok and t then
		t:Play()
		return t
	end
	if PEPSI_DEBUG then
		warn("[Pepsi UI] tween failed: " .. tostring(t))
	end
	setProps(object, props)
end
Library.Tween = tween

-- Paint: tween when smooth, set instantly otherwise.
local function paint(object, props, smooth, time)
	if smooth then
		tween(object, props, time or 0.25)
	else
		setProps(object, props)
	end
end

-- ======================================================================
-- Ticker: one RenderStepped loop that drives every per-frame effect.
-- ======================================================================
local Ticker = { Jobs = {}, Pending = {}, Running = false }
function Ticker.Add(fn)
	local id = {}
	if Ticker.Running then
		Ticker.Pending[id] = fn
	else
		Ticker.Jobs[id] = fn
	end
	if not Ticker.Connection then
		Ticker.Connection = connect(RunService.RenderStepped, function(dt)
			if Library.Unloaded then
				return
			end
			Ticker.Running = true
			for jobId, job in pairs(Ticker.Jobs) do
				local ok, finished = pcall(job, dt)
				if not ok then
					Ticker.Jobs[jobId] = nil
					warn("[Pepsi UI] effect stopped: " .. tostring(finished))
				elseif finished then
					Ticker.Jobs[jobId] = nil
				end
			end
			Ticker.Running = false
			for jobId, job in pairs(Ticker.Pending) do
				Ticker.Jobs[jobId] = job
			end
			table.clear(Ticker.Pending)
		end)
	end
	return id
end
function Ticker.Remove(id)
	if id then
		Ticker.Jobs[id] = nil
		Ticker.Pending[id] = nil
	end
end
Library.Ticker = Ticker

-- Sweeper: drops registry entries for objects that have been out of the game for two sweeps in a row
-- (so something parented a moment later is never lost).
do
	local seenOrphan = {}
	local acc = 0
	local function sweep(map, nextOrphans)
		for object in pairs(map) do
			local gone = false
			local ok, parent = pcall(function()
				return object.Parent
			end)
			gone = not ok or parent == nil
			if gone then
				if seenOrphan[object] then
					map[object] = nil
				else
					nextOrphans[object] = true
				end
			end
		end
	end
	Ticker.Add(function(dt)
		acc += dt
		if acc < 6 then
			return
		end
		acc = 0
		local nextOrphans = {}
		for _, set in pairs(Bindings) do
			sweep(set, nextOrphans)
		end
		sweep(Gradients, nextOrphans)
		sweep(Glass, nextOrphans)
		sweep(Library._GlassStrokes, nextOrphans)
		sweep(Library._Soft, nextOrphans)
		sweep(Library._Float, nextOrphans)
		sweep(Library._Shadows, nextOrphans)
		sweep(Corners, nextOrphans)
		sweep(FontObjects, nextOrphans)
		seenOrphan = nextOrphans
	end)
end

-- Smoothly moves a number towards a target: returns the new value.
local function approach(current, target, dt, speed)
	return current + (target - current) * (1 - math.exp(-dt * (speed or 14)))
end

-- Spring with a little overshoot, for things that should feel physical.
local Spring = {}
Spring.__index = Spring
function Spring.new(value, speed, damping)
	return setmetatable({ Value = value or 0, Target = value or 0, Velocity = 0, Speed = speed or 18, Damping = damping or 0.62 }, Spring)
end
function Spring:Step(dt)
	local steps = math.max(1, math.ceil(dt / (1 / 240)))
	local h = dt / steps
	local k = self.Speed * self.Speed
	local d = 2 * self.Damping * self.Speed
	for _ = 1, steps do
		local accel = k * (self.Target - self.Value) - d * self.Velocity
		self.Velocity += accel * h
		self.Value += self.Velocity * h
	end
	return self.Value
end
function Spring:Settled()
	return math.abs(self.Target - self.Value) < 0.001 and math.abs(self.Velocity) < 0.001
end
Library.Spring = Spring

-- ======================================================================
-- Input helpers
-- ======================================================================
local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end
local function isTouch(input)
	return input.UserInputType == Enum.UserInputType.Touch
end

-- One drag at a time, shared by sliders, pickers, the window and buttons.
local Drag = { Active = nil }
local function startDrag(input, onMove, onEnd)
	local p = input.Position
	Drag.Active = { Input = input, Touch = isTouch(input), Move = onMove, End = onEnd, Matched = false, Last = Vector2.new(p.X, p.Y) }
end
local function stopDrag(input)
	local d = Drag.Active
	if d then
		Drag.Active = nil
		safeCall(d.End, input)
	end
end
-- Only the finger that started the drag may move or end it; other fingers (joystick, camera) are left alone.
local function ownsTouch(d, input)
	if input == d.Input then
		d.Matched = true
		return true
	end
	if d.Matched or not isTouch(input) then
		return false
	end
	local p = input.Position
	return (Vector2.new(p.X, p.Y) - d.Last).Magnitude < 48
end
connect(UserInputService.InputChanged, function(input)
	local d = Drag.Active
	if not d then
		return
	end
	if d.Touch then
		if ownsTouch(d, input) then
			local p = input.Position
			d.Last = Vector2.new(p.X, p.Y)
			safeCall(d.Move, input)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		safeCall(d.Move, input)
	end
end)
connect(UserInputService.InputEnded, function(input)
	local d = Drag.Active
	if not d then
		return
	end
	if d.Touch then
		if ownsTouch(d, input) then
			stopDrag(input)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		stopDrag(input)
	end
end)

local function mouseLocation()
	local ok, pos = pcall(function()
		return UserInputService:GetMouseLocation()
	end)
	return ok and pos or Vector2.zero
end

-- ======================================================================
-- Instance helpers
-- ======================================================================
local colorProps = {
	BackgroundColor3 = true, TextColor3 = true, ImageColor3 = true, PlaceholderColor3 = true,
	ScrollBarImageColor3 = true, BorderColor3 = true, TextStrokeColor3 = true, Color = true,
}

-- create("Frame", { BackgroundColor3 = "Section", FontFace = "Bold", ... })
-- A colour given as a slot name is bound to the theme; a weight name sets a themed font.
local function create(className, props, children)
	local object = Instance.new(className)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		elseif colorProps[k] and type(v) == "string" then
			bind(object, k, v)
		elseif k == "FontFace" and type(v) == "string" then
			setFont(object, v)
		else
			object[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = object
	end
	-- An inner panel (filled with Field / Element) joins the Glass registry. Small controls stay out:
	-- a switch, a slider track or a checkbox must stay solid to be readable on glass.
	if props and type(props.BackgroundColor3) == "string" and Library._softSlot(object) then
		local size = props.Size
		local thin = typeof(size) == "UDim2" and size.Y.Scale == 0 and size.Y.Offset > 0 and size.Y.Offset < 20
		local name = props.Name
		if not thin and name ~= "Switch" and name ~= "Fill" and name ~= "Box" and name ~= "Knob" then
			Library._Soft[object] = object.BackgroundTransparency
			if Settings.Glass then
				object.BackgroundColor3 = Color3.new(1, 1, 1)
				object.BackgroundTransparency = Library._softAlpha(object.BackgroundTransparency)
			end
		end
	end
	if parent then
		object.Parent = parent
	end
	return object
end

local function corner(radius, parent)
	local c = Instance.new("UICorner")
	if typeof(radius) == "UDim" then
		c.CornerRadius = radius
	else
		local base = radius or 8
		Corners[c] = base
		c.CornerRadius = UDim.new(0, math.floor(base * Settings.Roundness + 0.5))
	end
	c.Parent = parent
	return c
end

local function stroke(parent, transparency, thickness, slot)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0.92
	if typeof(slot) == "Color3" then
		s.Color = slot
	else
		bind(s, "Color", slot or "Stroke")
	end
	s.Parent = parent
	return s
end

local function padding(parent, top, right, bottom, left)
	return create("UIPadding", {
		PaddingTop = UDim.new(0, top or 0),
		PaddingRight = UDim.new(0, right or top or 0),
		PaddingBottom = UDim.new(0, bottom or top or 0),
		PaddingLeft = UDim.new(0, left or right or top or 0),
		Parent = parent,
	})
end

local function list(parent, gap, direction, halign, valign)
	return create("UIListLayout", {
		Padding = UDim.new(0, gap or 6),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

-- UIGradient multiplies with the object's own colour, so the base becomes white and the
-- gradient carries the real colours.
local function gradient(parent, rotation, a, b)
	local g = Instance.new("UIGradient")
	g.Rotation = rotation or 0
	Gradients[g] = { a or "AccentA", b or "AccentB" }
	g.Color = accentSequence(a, b)
	if parent then
		if parent:IsA("ImageLabel") or parent:IsA("ImageButton") then
			unbind(parent, "ImageColor3")
			parent.ImageColor3 = Color3.new(1, 1, 1)
		elseif parent:IsA("GuiObject") then
			unbind(parent, "BackgroundColor3")
			parent.BackgroundColor3 = Color3.new(1, 1, 1)
		end
	end
	g.Parent = parent
	return g
end

-- Big surfaces that follow the Transparency setting (and the Glass setting).
-- `card` marks a section card: stored as base + 10 so no second table is needed.
local function glass(object, base, card)
	local stored = card and (base + 10) or base
	Glass[object] = stored
	local alpha, color = Library._glassLook(stored)
	object.BackgroundTransparency = alpha
	if Settings.Glass then
		object.BackgroundColor3 = color
	end
	return object
end

-- ======================================================================
-- Languages (flag button in the header, Settings > Interface > Language)
-- Every label made by text() is registered here with its English source, so scripts keep writing
-- English and never notice. The most common words are built in. The rest of the menu's own fixed
-- labels (names and descriptions, never values, chats, notifications or player names) is translated
-- online once per language and kept in PepsiUI/lang_<code>.json, so it only ever loads once.
-- ======================================================================
Library._L = { Labels = {}, Static = {}, Upper = {}, Map = {}, Code = "en", Token = 0 }
do
	local L = Library._L
	-- code, own name, English name
	L.List = {
		{ "en", "English", "English" }, { "es", "Español", "Spanish" }, { "pt", "Português", "Portuguese" },
		{ "fr", "Français", "French" }, { "de", "Deutsch", "German" }, { "it", "Italiano", "Italian" },
		{ "nl", "Nederlands", "Dutch" }, { "pl", "Polski", "Polish" }, { "ro", "Română", "Romanian" },
		{ "ru", "Русский", "Russian" }, { "uk", "Українська", "Ukrainian" }, { "tr", "Türkçe", "Turkish" },
		{ "ar", "العربية", "Arabic" }, { "hi", "हिन्दी", "Hindi" }, { "id", "Bahasa Indonesia", "Indonesian" },
		{ "vi", "Tiếng Việt", "Vietnamese" }, { "th", "ไทย", "Thai" }, { "tl", "Filipino", "Filipino" },
		{ "zh-CN", "简体中文", "Chinese Simplified" }, { "zh-TW", "繁體中文", "Chinese Traditional" },
		{ "ja", "日本語", "Japanese" }, { "ko", "한국어", "Korean" },
	}
	L.Words = "Language|Choose your language|Search|Settings|Home|Dashboard|Combat|Visuals|Movement|Player|Players|World|Misc|Other|Overview|Main|Shop|Teleport|Server|Server Hop|Rejoin|Speed|Distance|Target|Delay|Status|Rewards|Upgrades|Money|Codes|Close|Cancel|Notifications|Supported Games|Theme|Window|Sound|None|Kills|Session"
	L.Core = {
		es = "Idioma|Elige tu idioma|Buscar|Ajustes|Inicio|Panel|Combate|Visuales|Movimiento|Jugador|Jugadores|Mundo|Varios|Otros|Resumen|Principal|Tienda|Teletransporte|Servidor|Cambiar de servidor|Volver a entrar|Velocidad|Distancia|Objetivo|Retraso|Estado|Recompensas|Mejoras|Dinero|Códigos|Cerrar|Cancelar|Notificaciones|Juegos compatibles|Tema|Ventana|Sonido|Ninguno|Bajas|Sesión",
		pt = "Idioma|Escolha seu idioma|Buscar|Configurações|Início|Painel|Combate|Visuais|Movimento|Jogador|Jogadores|Mundo|Diversos|Outros|Visão geral|Principal|Loja|Teleporte|Servidor|Trocar de servidor|Entrar de novo|Velocidade|Distância|Alvo|Atraso|Status|Recompensas|Melhorias|Dinheiro|Códigos|Fechar|Cancelar|Notificações|Jogos compatíveis|Tema|Janela|Som|Nenhum|Abates|Sessão",
		fr = "Langue|Choisis ta langue|Rechercher|Paramètres|Accueil|Tableau de bord|Combat|Visuels|Déplacement|Joueur|Joueurs|Monde|Divers|Autre|Aperçu|Principal|Boutique|Téléportation|Serveur|Changer de serveur|Rejoindre à nouveau|Vitesse|Distance|Cible|Délai|Statut|Récompenses|Améliorations|Argent|Codes|Fermer|Annuler|Notifications|Jeux pris en charge|Thème|Fenêtre|Son|Aucun|Éliminations|Session",
		de = "Sprache|Wähle deine Sprache|Suchen|Einstellungen|Start|Übersicht|Kampf|Optik|Bewegung|Spieler|Spieler|Welt|Sonstiges|Andere|Überblick|Haupt|Shop|Teleport|Server|Server wechseln|Neu beitreten|Tempo|Entfernung|Ziel|Verzögerung|Status|Belohnungen|Upgrades|Geld|Codes|Schließen|Abbrechen|Benachrichtigungen|Unterstützte Spiele|Design|Fenster|Ton|Keine|Kills|Sitzung",
		it = "Lingua|Scegli la tua lingua|Cerca|Impostazioni|Home|Pannello|Combattimento|Grafica|Movimento|Giocatore|Giocatori|Mondo|Varie|Altro|Panoramica|Principale|Negozio|Teletrasporto|Server|Cambia server|Rientra|Velocità|Distanza|Bersaglio|Ritardo|Stato|Ricompense|Potenziamenti|Soldi|Codici|Chiudi|Annulla|Notifiche|Giochi supportati|Tema|Finestra|Suono|Nessuno|Uccisioni|Sessione",
		nl = "Taal|Kies je taal|Zoeken|Instellingen|Start|Dashboard|Gevecht|Beeld|Beweging|Speler|Spelers|Wereld|Diversen|Overig|Overzicht|Algemeen|Winkel|Teleporteren|Server|Andere server|Opnieuw joinen|Snelheid|Afstand|Doelwit|Vertraging|Status|Beloningen|Upgrades|Geld|Codes|Sluiten|Annuleren|Meldingen|Ondersteunde games|Thema|Venster|Geluid|Geen|Kills|Sessie",
		pl = "Język|Wybierz język|Szukaj|Ustawienia|Start|Panel|Walka|Wygląd|Ruch|Gracz|Gracze|Świat|Różne|Inne|Przegląd|Główne|Sklep|Teleportacja|Serwer|Zmień serwer|Dołącz ponownie|Szybkość|Odległość|Cel|Opóźnienie|Stan|Nagrody|Ulepszenia|Pieniądze|Kody|Zamknij|Anuluj|Powiadomienia|Obsługiwane gry|Motyw|Okno|Dźwięk|Brak|Zabójstwa|Sesja",
		ro = "Limbă|Alege limba|Caută|Setări|Acasă|Panou|Luptă|Vizual|Mișcare|Jucător|Jucători|Lume|Diverse|Altele|Prezentare|Principal|Magazin|Teleportare|Server|Schimbă serverul|Reintră|Viteză|Distanță|Țintă|Întârziere|Stare|Recompense|Îmbunătățiri|Bani|Coduri|Închide|Anulează|Notificări|Jocuri compatibile|Temă|Fereastră|Sunet|Niciunul|Eliminări|Sesiune",
		ru = "Язык|Выберите язык|Поиск|Настройки|Главная|Панель|Бой|Визуал|Движение|Игрок|Игроки|Мир|Разное|Другое|Обзор|Основное|Магазин|Телепорт|Сервер|Сменить сервер|Перезайти|Скорость|Дистанция|Цель|Задержка|Статус|Награды|Улучшения|Деньги|Коды|Закрыть|Отмена|Уведомления|Поддерживаемые игры|Тема|Окно|Звук|Нет|Убийства|Сессия",
		uk = "Мова|Оберіть мову|Пошук|Налаштування|Головна|Панель|Бій|Візуал|Рух|Гравець|Гравці|Світ|Різне|Інше|Огляд|Основне|Магазин|Телепорт|Сервер|Змінити сервер|Перезайти|Швидкість|Відстань|Ціль|Затримка|Статус|Нагороди|Покращення|Гроші|Коди|Закрити|Скасувати|Сповіщення|Підтримувані ігри|Тема|Вікно|Звук|Немає|Вбивства|Сесія",
		tr = "Dil|Dilini seç|Ara|Ayarlar|Ana Sayfa|Panel|Savaş|Görseller|Hareket|Oyuncu|Oyuncular|Dünya|Çeşitli|Diğer|Genel Bakış|Ana|Mağaza|Işınlanma|Sunucu|Sunucu Değiştir|Tekrar Katıl|Hız|Mesafe|Hedef|Gecikme|Durum|Ödüller|Yükseltmeler|Para|Kodlar|Kapat|İptal|Bildirimler|Desteklenen Oyunlar|Tema|Pencere|Ses|Yok|Öldürmeler|Oturum",
		ar = "اللغة|اختر لغتك|بحث|الإعدادات|الرئيسية|لوحة المعلومات|القتال|المرئيات|الحركة|اللاعب|اللاعبون|العالم|متنوع|أخرى|نظرة عامة|أساسي|المتجر|انتقال|الخادم|تغيير الخادم|إعادة الدخول|السرعة|المسافة|الهدف|التأخير|الحالة|المكافآت|الترقيات|المال|الأكواد|إغلاق|إلغاء|الإشعارات|الألعاب المدعومة|السمة|النافذة|الصوت|لا شيء|القتلات|الجلسة",
		hi = "भाषा|अपनी भाषा चुनें|खोजें|सेटिंग्स|होम|डैशबोर्ड|लड़ाई|विज़ुअल|गति|खिलाड़ी|खिलाड़ी|दुनिया|विविध|अन्य|अवलोकन|मुख्य|दुकान|टेलीपोर्ट|सर्वर|सर्वर बदलें|फिर से जुड़ें|रफ़्तार|दूरी|लक्ष्य|देरी|स्थिति|इनाम|अपग्रेड|पैसा|कोड|बंद करें|रद्द करें|सूचनाएं|समर्थित गेम|थीम|विंडो|ध्वनि|कोई नहीं|किल्स|सत्र",
		id = "Bahasa|Pilih bahasamu|Cari|Pengaturan|Beranda|Dasbor|Pertarungan|Visual|Gerakan|Pemain|Pemain|Dunia|Lain-lain|Lainnya|Ringkasan|Utama|Toko|Teleportasi|Server|Pindah Server|Masuk Lagi|Kecepatan|Jarak|Target|Jeda|Status|Hadiah|Peningkatan|Uang|Kode|Tutup|Batal|Notifikasi|Game yang Didukung|Tema|Jendela|Suara|Tidak ada|Kill|Sesi",
		vi = "Ngôn ngữ|Chọn ngôn ngữ của bạn|Tìm kiếm|Cài đặt|Trang chủ|Bảng điều khiển|Chiến đấu|Hình ảnh|Di chuyển|Người chơi|Người chơi|Thế giới|Linh tinh|Khác|Tổng quan|Chính|Cửa hàng|Dịch chuyển|Máy chủ|Đổi máy chủ|Vào lại|Tốc độ|Khoảng cách|Mục tiêu|Độ trễ|Trạng thái|Phần thưởng|Nâng cấp|Tiền|Mã|Đóng|Hủy|Thông báo|Game được hỗ trợ|Giao diện|Cửa sổ|Âm thanh|Không có|Hạ gục|Phiên",
		th = "ภาษา|เลือกภาษาของคุณ|ค้นหา|การตั้งค่า|หน้าแรก|แดชบอร์ด|การต่อสู้|ภาพ|การเคลื่อนที่|ผู้เล่น|ผู้เล่น|โลก|เบ็ดเตล็ด|อื่นๆ|ภาพรวม|หลัก|ร้านค้า|เทเลพอร์ต|เซิร์ฟเวอร์|ย้ายเซิร์ฟเวอร์|เข้าใหม่|ความเร็ว|ระยะทาง|เป้าหมาย|หน่วงเวลา|สถานะ|รางวัล|อัปเกรด|เงิน|โค้ด|ปิด|ยกเลิก|การแจ้งเตือน|เกมที่รองรับ|ธีม|หน้าต่าง|เสียง|ไม่มี|จำนวนฆ่า|เซสชัน",
		tl = "Wika|Piliin ang iyong wika|Maghanap|Mga Setting|Home|Dashboard|Labanan|Biswal|Paggalaw|Manlalaro|Mga Manlalaro|Mundo|Iba't iba|Iba pa|Buod|Pangunahin|Tindahan|Teleport|Server|Lumipat ng Server|Sumali Muli|Bilis|Layo|Target|Pagkaantala|Katayuan|Mga Gantimpala|Mga Upgrade|Pera|Mga Code|Isara|Kanselahin|Mga Abiso|Mga Suportadong Laro|Tema|Window|Tunog|Wala|Mga Napatay|Sesyon",
		["zh-CN"] = "语言|选择你的语言|搜索|设置|主页|仪表盘|战斗|视觉|移动|玩家|玩家|世界|杂项|其他|概览|主要|商店|传送|服务器|切换服务器|重新加入|速度|距离|目标|延迟|状态|奖励|升级|金钱|兑换码|关闭|取消|通知|支持的游戏|主题|窗口|声音|无|击杀|会话",
		["zh-TW"] = "語言|選擇你的語言|搜尋|設定|主頁|儀表板|戰鬥|視覺|移動|玩家|玩家|世界|雜項|其他|總覽|主要|商店|傳送|伺服器|切換伺服器|重新加入|速度|距離|目標|延遲|狀態|獎勵|升級|金錢|兌換碼|關閉|取消|通知|支援的遊戲|主題|視窗|聲音|無|擊殺|工作階段",
		ja = "言語|言語を選んでください|検索|設定|ホーム|ダッシュボード|戦闘|ビジュアル|移動|プレイヤー|プレイヤー|ワールド|その他の機能|その他|概要|メイン|ショップ|テレポート|サーバー|サーバー移動|再参加|スピード|距離|ターゲット|遅延|ステータス|報酬|アップグレード|お金|コード|閉じる|キャンセル|通知|対応ゲーム|テーマ|ウィンドウ|サウンド|なし|キル|セッション",
		ko = "언어|언어를 선택하세요|검색|설정|홈|대시보드|전투|비주얼|이동|플레이어|플레이어|월드|기타 기능|기타|개요|메인|상점|텔레포트|서버|서버 이동|재접속|속도|거리|대상|지연|상태|보상|업그레이드|돈|코드|닫기|취소|알림|지원 게임|테마|창|소리|없음|킬|세션",
	}

	function L.info(code)
		for _, entry in ipairs(L.List) do
			if entry[1] == code then
				return entry
			end
		end
	end

	-- The translation of an English text, or the text itself.
	function L.get(source)
		if L.Code == "en" or source == "" then
			return source
		end
		local hit = L.Map[source]
		if hit then
			return hit
		end
		-- sidebar categories are written in capitals
		local normal = L.Upper[source]
		if normal and L.Map[normal] then
			return L.Map[normal]:upper()
		end
		-- "Supported Games (12)"
		local name, count = source:match("^(.-) (%(%d+%))$")
		if name and L.Map[name] then
			return L.Map[name] .. " " .. count
		end
		return source
	end

	local function show(label, entry)
		local out = L.get(entry.Source)
		if label[entry.Prop] ~= out then
			entry.Shown = out
			label[entry.Prop] = out
		end
	end

	local function watch(label, entry)
		if entry.Conn then
			return
		end
		entry.Conn = label:GetPropertyChangedSignal(entry.Prop):Connect(function()
			local now = label[entry.Prop]
			if now ~= entry.Shown then
				entry.Source, entry.Shown = now, now
				show(label, entry)
			end
		end)
	end

	-- In English this is one table write per label and nothing else ever runs.
	function L.bind(label, prop)
		local entry = { Prop = prop or "Text" }
		L.Labels[label] = entry
		label.Destroying:Connect(function()
			L.Labels[label] = nil
		end)
		if L.Code ~= "en" then
			entry.Source = label[entry.Prop]
			entry.Shown = entry.Source
			watch(label, entry)
			show(label, entry)
		end
	end

	-- Fixed menu texts: only these may be translated online.
	function L.static(...)
		for i = 1, select("#", ...) do
			local value = select(i, ...)
			if type(value) == "string" and value ~= "" and not L.Static[value] then
				L.Static[value] = true
				L.Upper[value:upper()] = value
				if L.Code ~= "en" and not L.Map[value] and L.queue then
					L.queue()
				end
			end
		end
	end

	-- Repaints every label in small steps, so switching never freezes a phone.
	function L.refresh()
		L.Token += 1
		local token, done = L.Token, 0
		local all = {}
		for label, entry in pairs(L.Labels) do
			all[#all + 1] = { label, entry }
		end
		for _, pair in ipairs(all) do
			local label, entry = pair[1], pair[2]
			if token ~= L.Token or Library.Unloaded then
				return
			end
			if L.Labels[label] == entry then
				if L.Code == "en" then
					if entry.Conn then
						entry.Conn:Disconnect()
						entry.Conn = nil
						-- a text the script changed a moment ago is newer than our source
						if label[entry.Prop] == entry.Shown then
							label[entry.Prop] = entry.Source
						end
						entry.Shown = nil
					end
				else
					if not entry.Conn then
						entry.Source = label[entry.Prop]
						entry.Shown = entry.Source
						watch(label, entry)
					end
					show(label, entry)
				end
				done += 1
				if done % 250 == 0 then
					task.wait()
				end
			end
		end
		-- pills are as wide as their text
		for _, window in ipairs(Library.Windows or {}) do
			pcall(window._langLayout, window)
		end
	end
end

local function text(props)
	local color = props.Color or "Text"
	local label = create("TextLabel", {
		Name = props.Name or "Text",
		BackgroundTransparency = 1,
		FontFace = props.Font or "Medium",
		TextColor3 = color,
		TextSize = props.Size or 14,
		Text = tostring(props.Text or ""),
		TextXAlignment = props.XAlign or Enum.TextXAlignment.Left,
		TextYAlignment = props.YAlign or Enum.TextYAlignment.Center,
		TextTruncate = props.Truncate and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None,
		TextWrapped = props.Wrap or false,
		RichText = props.Rich or false,
		AutomaticSize = props.Auto or Enum.AutomaticSize.None,
		Size = props.Sz or UDim2.new(1, 0, 0, props.Height or 18),
		Position = props.Pos or UDim2.new(),
		AnchorPoint = props.Anchor or Vector2.zero,
		TextTransparency = props.Transparency or 0,
		ZIndex = props.Z or 1,
		LayoutOrder = props.Order or 0,
		Parent = props.Parent,
	})
	if not props.Plain then
		Library._L.bind(label)
	end
	return label
end

-- ======================================================================
-- Icons (lucide). Common ones are built in; anything else is fetched once.
-- ======================================================================
local Icons = {
	["house"] = 98755624629571,
	["layout-grid"] = 81344910161871,
	["layout-dashboard"] = 139929981863901,
	["settings"] = 80758916183665,
	["settings-2"] = 135684703553372,
	["sliders-horizontal"] = 85538382643347,
	["palette"] = 86350350950064,
	["paintbrush"] = 125572663700289,
	["brush"] = 127035535799640,
	["pipette"] = 133167932934404,
	["droplet"] = 100597455015098,
	["droplets"] = 140111846025180,
	["sun"] = 110150589884127,
	["moon"] = 83380517901735,
	["sparkles"] = 138635884129147,
	["sparkle"] = 111044800239623,
	["wand-sparkles"] = 82546429942392,
	["zap"] = 130551565616516,
	["flame"] = 98218034436456,
	["star"] = 136141469398409,
	["heart"] = 116559368303288,
	["crown"] = 127843403295538,
	["gem"] = 112904952151156,
	["gift"] = 109855212076373,
	["trophy"] = 131545003268773,
	["medal"] = 79016002264450,
	["target"] = 87563802520297,
	["crosshair"] = 134242818164054,
	["sword"] = 124448418211665,
	["swords"] = 81872698913435,
	["shield"] = 110987169760162,
	["shield-check"] = 87354736164608,
	["skull"] = 137726256442333,
	["ghost"] = 113822048130017,
	["bot"] = 80451686744860,
	["cpu"] = 77549309870247,
	["server"] = 92188766517878,
	["globe"] = 114238209622913,
	["wifi"] = 104669375183960,
	["signal"] = 78424889355261,
	["activity"] = 94212016861936,
	["gauge"] = 110273524101447,
	["timer"] = 85473888890506,
	["clock"] = 121808839832144,
	["calendar"] = 114792700814035,
	["hourglass"] = 86160434939203,
	["history"] = 123980022019922,
	["bell"] = 97392696311902,
	["bell-ring"] = 94612128913941,
	["bell-off"] = 78560046118930,
	["inbox"] = 112591360302868,
	["mail"] = 103945161245599,
	["message-square"] = 83881670383280,
	["messages-square"] = 97532166733358,
	["send"] = 127751956873796,
	["user"] = 81589895647169,
	["users"] = 115398113982385,
	["user-round"] = 136485052187963,
	["user-plus"] = 118514469915884,
	["circle-user"] = 136220511671311,
	["eye"] = 100033680381365,
	["eye-off"] = 135928786788378,
	["lock"] = 134724289526879,
	["lock-open"] = 93597915325122,
	["key"] = 96510194465420,
	["keyboard"] = 121474456068237,
	["mouse-pointer-click"] = 107150227368485,
	["mouse"] = 73096068864710,
	["smartphone"] = 96623008834511,
	["monitor"] = 72664649203050,
	["gamepad-2"] = 92483947987410,
	["joystick"] = 99416790224739,
	["music"] = 113343203848535,
	["volume-2"] = 89344380902620,
	["volume-1"] = 98514588731639,
	["volume-x"] = 139252359189540,
	["headphones"] = 118833729589183,
	["mic"] = 89640799126523,
	["camera"] = 79950339943067,
	["image"] = 112751259236831,
	["video"] = 107587444636945,
	["film"] = 120978945609706,
	["search"] = 121018724060431,
	["x"] = 110786993356448,
	["check"] = 93898873302694,
	["plus"] = 111774323017047,
	["minus"] = 118026365011536,
	["chevron-down"] = 134243273101015,
	["chevron-up"] = 122444883127455,
	["chevron-left"] = 73780377692148,
	["chevron-right"] = 92473583511724,
	["chevrons-up-down"] = 131833120209646,
	["arrow-right"] = 113692007244654,
	["arrow-left"] = 102531941843733,
	["arrow-up"] = 89282378235317,
	["arrow-down"] = 98764963621439,
	["arrow-up-right"] = 129280608535523,
	["move"] = 116138709011735,
	["maximize"] = 76045941763188,
	["maximize-2"] = 73085922906397,
	["minimize"] = 121304296213645,
	["minimize-2"] = 116269596042539,
	["expand"] = 137492887754537,
	["shrink"] = 90953687918880,
	["panel-left-open"] = 111075816195767,
	["panel-left-close"] = 126579818823552,
	["panel-left"] = 97419752870313,
	["app-window"] = 93142176757189,
	["grip"] = 109058783556768,
	["grip-vertical"] = 137183678565296,
	["grip-horizontal"] = 136255899715930,
	["ellipsis"] = 140019550645825,
	["menu"] = 77021539815611,
	["info"] = 124560466474914,
	["circle-check"] = 85262178816537,
	["circle-alert"] = 83898160590116,
	["circle-x"] = 76821953846248,
	["circle-dot"] = 82947033619201,
	["circle"] = 130359823580534,
	["triangle-alert"] = 125920361880643,
	["octagon-alert"] = 140438367956051,
	["badge-check"] = 76078495178149,
	["badge-info"] = 131995373201472,
	["loader"] = 78408734580845,
	["loader-circle"] = 116535712789945,
	["refresh-cw"] = 138133190015277,
	["refresh-ccw"] = 117913330389477,
	["rotate-ccw"] = 110116685948665,
	["rotate-cw"] = 84183336178654,
	["undo-2"] = 113885292059932,
	["redo-2"] = 70451039017914,
	["copy"] = 78979572434545,
	["clipboard"] = 89601995828423,
	["clipboard-copy"] = 125851897718493,
	["clipboard-paste"] = 74382068849983,
	["clipboard-check"] = 92649798577170,
	["save"] = 126116963775616,
	["download"] = 134814648082393,
	["upload"] = 138212042425501,
	["folder"] = 80846616596607,
	["folder-open"] = 76018996254888,
	["file"] = 74748492079329,
	["file-text"] = 90496405707281,
	["files"] = 102806336233202,
	["trash"] = 106723740584310,
	["trash-2"] = 109843431391323,
	["power"] = 96479131758775,
	["log-out"] = 84895399304975,
	["log-in"] = 103768533135201,
	["terminal"] = 106783148545356,
	["code"] = 107380207681249,
	["code-xml"] = 130150477351734,
	["braces"] = 117761094704041,
	["hash"] = 82890331678520,
	["at-sign"] = 79059152889146,
	["link"] = 131607023382430,
	["external-link"] = 129331830773832,
	["share-2"] = 71210767962065,
	["list"] = 113179976918783,
	["list-checks"] = 99809353635593,
	["list-filter"] = 103321376129527,
	["layers"] = 81973586053257,
	["box"] = 101768155599700,
	["package"] = 97261141732706,
	["boxes"] = 136372617578355,
	["coins"] = 116510979641930,
	["dollar-sign"] = 127320961224019,
	["wallet"] = 132331555762628,
	["shopping-cart"] = 128420521375441,
	["shopping-bag"] = 71885477293226,
	["store"] = 90338129673705,
	["map"] = 95107167260947,
	["map-pin"] = 84279202219901,
	["compass"] = 115123411028382,
	["navigation"] = 79308213542922,
	["locate"] = 84467676590391,
	["rocket"] = 87412317685854,
	["plane"] = 126985561580989,
	["car"] = 121065933462582,
	["bike"] = 102930322246035,
	["fish"] = 124360663785796,
	["trees"] = 121203841375919,
	["tree-pine"] = 124662547202594,
	["leaf"] = 119951075637174,
	["sprout"] = 100091687832508,
	["wheat"] = 85261952080359,
	["pickaxe"] = 105888023317688,
	["hammer"] = 83545120140895,
	["wrench"] = 112148279212860,
	["axe"] = 132405197863294,
	["bug"] = 83626408925438,
	["flag"] = 78183383236196,
	["pin"] = 120978111007514,
	["bookmark"] = 121093149326239,
	["tag"] = 129104970103940,
	["tags"] = 107179263080798,
	["type"] = 133543553793564,
	["italic"] = 96220378864282,
	["bold"] = 116141470019166,
	["pen"] = 72037878096321,
	["pencil"] = 137986121120732,
	["eraser"] = 133957773112410,
	["scissors"] = 118665510911274,
	["toggle-left"] = 85887872573050,
	["toggle-right"] = 90411952142550,
	["command"] = 93648221906330,
	["option"] = 100776883894054,
	["radar"] = 138528222906635,
	["scan"] = 123104789658180,
	["satellite"] = 134967053164645,
	["battery"] = 70765800346189,
	["battery-charging"] = 80139357470047,
	["zap-off"] = 81385483183652,
	["party-popper"] = 111626795712193,
	["dice-5"] = 72768312430593,
	["cake"] = 103131590503275,
	["cookie"] = 73159504540002,
	["apple"] = 104349242902442,
	["egg"] = 117851493400222,
	["pizza"] = 126964453193501,
	["beef"] = 105850162318915,
	["candy"] = 107812129154678,
	["footprints"] = 139192589041315,
	["person-standing"] = 125020872044147,
	["hand"] = 130703864968637,
	["hand-metal"] = 113619498548713,
	["thumbs-up"] = 111137070767020,
	["smile"] = 105880397565283,
	["frown"] = 124407301067982,
	["laugh"] = 104491311361166,
	["brain"] = 92424107303177,
	["lightbulb"] = 103871245626488,
	["rabbit"] = 98580518804206,
	["turtle"] = 118295081560334,
	["snail"] = 70904536548363,
	["cat"] = 124252153404931,
	["dog"] = 71920105558570,
	["bird"] = 132284145117371,
	["flask-conical"] = 128406680901165,
	["atom"] = 73167696981648,
	["orbit"] = 108926136860562,
	["rainbow"] = 132488862841895,
	["cloud"] = 121226497050352,
	["cloud-rain"] = 105547081967408,
	["snowflake"] = 101235206534566,
	["waves"] = 96340135183647,
	["mountain"] = 73269957566415,
	["tent"] = 109779587826330,
	["anchor"] = 92181172123618,
	["ship"] = 83995100553930,
	["sailboat"] = 87110567187540,
	["warehouse"] = 78388887451080,
	["factory"] = 102170024318039,
	["building"] = 110616258983082,
	["castle"] = 119275077187784,
	["church"] = 113714744350666,
	["door-open"] = 91306356501736,
	["circle-question-mark"] = 97516698664325,
	["ellipsis-vertical"] = 117978708573781,
	["funnel"] = 108829540827529,
	["text-cursor-input"] = 107551944047171,
	["text-search"] = 92345384671606,
	["circle-ellipsis"] = 91687150884779,
	["square"] = 86304921356806,
	["square-check"] = 134682053539509,
	["square-x"] = 125136183850190,
	["circle-play"] = 120408917249739,
	["circle-pause"] = 139337739700879,
	["play"] = 135609604299893,
	["pause"] = 74873705394436,
	["skip-forward"] = 124844823753990,
	["fast-forward"] = 121615540167909,
	["sliders-vertical"] = 101190569086853,
	["blend"] = 111679612185257,
	["contrast"] = 112796643981497,
	["scaling"] = 122360365318466,
	["ratio"] = 126369423897295,
	["frame"] = 109080612832751,
	["layout-panel-left"] = 125092469751491,
	["panel-top"] = 75838479462875,
	["app-window-mac"] = 79587216113811,
	["shuffle"] = 132382786975101,
}
local IconAlias = {
	["home"] = "house",
	["unlock"] = "lock-open",
	["more-horizontal"] = "ellipsis",
	["more-vertical"] = "ellipsis-vertical",
	["help"] = "circle-question-mark",
	["circle-help"] = "circle-question-mark",
	["filter"] = "funnel",
	["text"] = "type",
	["alert"] = "triangle-alert",
	["warning"] = "triangle-alert",
	["error"] = "circle-x",
	["success"] = "circle-check",
	["close"] = "x",
	["gear"] = "settings",
	["cog"] = "settings",
}
local iconsFetched = false
local function iconId(name)
	if name == nil or name == "" or name == false then
		return nil
	end
	if type(name) == "number" then
		return "rbxassetid://" .. name
	end
	name = tostring(name)
	if name:find("rbxassetid://", 1, true) or name:find("rbxasset://", 1, true) or name:find("http", 1, true) then
		return name
	end
	if tonumber(name) then
		return "rbxassetid://" .. name
	end
	name = name:gsub("^lucide[:%-]", ""):lower()
	name = IconAlias[name] or name
	if Icons[name] then
		return "rbxassetid://" .. Icons[name]
	end
	if not iconsFetched then
		iconsFetched = true
		pcall(function()
			local full = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/Icons/refs/heads/main/lucide/dist/Icons.lua"))()
			for k, v in pairs(full) do
				local id = tostring(v):match("%d+")
				if id and not Icons[k] then
					Icons[k] = tonumber(id)
				end
			end
		end)
		if Icons[name] then
			return "rbxassetid://" .. Icons[name]
		end
	end
	return nil
end
Library.Icon = iconId
Library.Icons = Icons

local function icon(parent, name, size, color, props)
	local id = iconId(name)
	local image = create("ImageLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Image = id or "",
		ImageColor3 = color or "Text",
		Size = UDim2.fromOffset(size or 16, size or 16),
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	for k, v in pairs(props or {}) do
		if colorProps[k] and type(v) == "string" then
			bind(image, k, v)
		else
			image[k] = v
		end
	end
	return image, id ~= nil
end

local function setIcon(image, name)
	local id = iconId(name)
	image.Image = id or ""
	return id ~= nil
end

-- ======================================================================
-- Effects
-- ======================================================================
-- Ripple from where you pressed.
local function ripple(holder, input, color)
	if not Settings.Animations then
		return
	end
	local size = math.max(holder.AbsoluteSize.X, holder.AbsoluteSize.Y) * 1.7
	local x, y = holder.AbsoluteSize.X / 2, holder.AbsoluteSize.Y / 2
	if input and input.Position then
		x = input.Position.X - holder.AbsolutePosition.X
		y = input.Position.Y - holder.AbsolutePosition.Y
	end
	local ratio = 1
	local scaled = holder.AbsoluteSize.X
	local base = holder.Size.X.Offset
	if holder.Size.X.Scale == 0 and base > 0 and scaled > 0 then
		ratio = scaled / base
	end
	local circle = create("Frame", {
		Name = "Ripple",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x / ratio, y / ratio),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = color or Color3.new(1, 1, 1),
		BackgroundTransparency = 0.84,
		ZIndex = 9,
		Parent = holder,
	})
	corner(UDim.new(1, 0), circle)
	tween(circle, { Size = UDim2.fromOffset(size / ratio, size / ratio), BackgroundTransparency = 1 }, 0.6, Enum.EasingStyle.Quad)
	task.delay(0.65, function()
		circle:Destroy()
	end)
end

-- A soft round glow made of stacked circles (no image assets needed). `strength` is how
-- strong the centre gets once every ring is stacked; more rings means a smoother fade.
local function glowBlob(parent, size, slot, strength, rings)
	rings = math.max(4, rings or 8)
	local total = math.clamp((strength or 0.035) * rings * 0.6, 0.01, 0.6)
	local each = 1 - (1 - total) ^ (1 / rings)
	local holder = create("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	})
	for i = 1, rings do
		local s = (i / rings) ^ 0.85
		local ring = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(s, s),
			BackgroundColor3 = slot or "AccentA",
			BackgroundTransparency = 1 - each,
			BorderSizePixel = 0,
			Parent = holder,
		})
		corner(UDim.new(1, 0), ring)
	end
	return holder, 1 - each
end

-- The Pepsi Hub logo: a glowing blue P on a dark disc. The light runs along its edges while it idles.
-- The artwork is stored here as small pictures; executors that can't show them get drawnLogo instead.
Library._LogoArt = {
	base = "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",
	glyph = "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",
	silk = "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",
	stem = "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",
	bowl = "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",
}
Library._LogoRects = { stem = {0.1981, 0.1222, 0.1861, 0.762}, bowl = {0.3722, 0.1204, 0.4843, 0.4667} }
local function drawnLogo(parent, size)
	local made = {}
	local function make(class, props, under)
		local o = Instance.new(class)
		for k, v in pairs(props) do
			o[k] = v
		end
		o.Parent = under
		return o
	end
	local ink = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 62, 235)),
		ColorSequenceKeypoint.new(0.36, Color3.fromRGB(0, 84, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(205, 232, 255)),
		ColorSequenceKeypoint.new(0.64, Color3.fromRGB(0, 84, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 62, 235)),
	})
	local line = math.max(1, size * 0.022)
	local function edge(under, turn)
		local g = make("UIGradient", { Color = ink, Rotation = turn }, under)
		made[#made + 1] = { g, turn }
	end
	local root = make("Frame", { Name = "PepsiLogo", Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromRGB(2, 6, 52), BorderSizePixel = 0 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, root)
	local s = {0.2204, 0.1449, 0.362, 0.8616}
	local stem = make("Frame", { Position = UDim2.fromScale(s[1], s[2]), Size = UDim2.fromScale(s[3] - s[1], s[4] - s[2]), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, root)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, stem)
	make("UIGradient", { Rotation = 60, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 66, 255)),
		ColorSequenceKeypoint.new(0.34, Color3.fromRGB(0, 52, 225)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(1, 6, 44)),
		ColorSequenceKeypoint.new(0.62, Color3.fromRGB(0, 34, 175)),
		ColorSequenceKeypoint.new(0.72, Color3.fromRGB(1, 6, 44)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(1, 6, 44)),
	}) }, stem)
	edge(make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, stem), 20)
	-- the bowl: four half circles joined by four straight edges
	for _, a in ipairs({{0.6231, 0.3539, 0.2113, 1}, {0.6099, 0.3644, 0.0745, 1}, {0.4684, 0.2162, 0.0736, 0}, {0.458, 0.5021, 0.0632, 0}}) do
		local r = a[3] + 0.04
		local clip = make("Frame", { ClipsDescendants = true, BackgroundTransparency = 1, Position = UDim2.fromScale(a[4] == 1 and a[1] or a[1] - r, a[2] - r), Size = UDim2.fromScale(r, r * 2) }, root)
		local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(a[4] == 1 and 0 or 1, 0.5), Size = UDim2.new(a[3] * 2 / r, -line, a[3] / r, -line), BackgroundTransparency = 1 }, clip)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
		edge(make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = line }, ring), 110)
	end
	for _, l in ipairs({{0.4684, 0.6231, 0.1426}, {0.458, 0.6231, 0.5653}, {0.458, 0.6099, 0.4389}, {0.4684, 0.6099, 0.2898}}) do
		edge(make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(l[1], l[3]), Size = UDim2.new(l[2] - l[1], 0, 0, line), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, root), 0)
	end
	return root, made
end

function Library._decode64(data)
	local map = {}
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do
		map[alphabet:byte(i)] = i - 1
	end
	local clean = data:gsub("=", "")
	local size = #clean * 3 // 4
	local out = buffer.create(size + 3)
	local at = 0
	for i = 1, #clean, 4 do
		local a, b, c, d = clean:byte(i, i + 3)
		local n = map[a] * 262144 + (map[b] or 0) * 4096 + (map[c] or 0) * 64 + (map[d] or 0)
		buffer.writeu8(out, at, n // 65536)
		buffer.writeu8(out, at + 1, n // 256 % 256)
		buffer.writeu8(out, at + 2, n % 256)
		at += 3
	end
	return buffer.readstring(out, 0, size)
end
-- The pictures as asset ids, or nil when this executor can't load its own files.
function Library._logoAssets()
	if Library._LogoIds ~= nil then
		return Library._LogoIds or nil
	end
	local load = getcustomasset or getsynasset
	local ids = {}
	local ok = type(load) == "function" and type(writefile) == "function" and type(isfile) == "function" and pcall(function()
		if makefolder and not (isfolder and isfolder("PepsiUI")) then
			pcall(makefolder, "PepsiUI")
		end
		for name, data in pairs(Library._LogoArt) do
			local path = "PepsiUI/logo3_" .. name .. ".png"
			if not isfile(path) then
				writefile(path, Library._decode64(data))
			end
			ids[name] = load(path)
			assert(type(ids[name]) == "string" and ids[name] ~= "", "no asset")
		end
	end)
	Library._LogoIds = ok and ids or false
	return Library._LogoIds or nil
end

-- One job moves the light of every logo, about 30 times a second.
Library._Logos = {}
function Library._logoTick(now)
	local rest = not Settings.Animations
	for i = #Library._Logos, 1, -1 do
		local logo = Library._Logos[i]
		if not logo.Root.Parent then
			logo.Gone = (logo.Gone or 0) + 1
			if logo.Gone > 150 then
				table.remove(Library._Logos, i)
			end
		elseif not (rest and logo.Still) then
			logo.Gone = nil
			logo.Still = rest
			local t = rest and 1.2 or now
			for _, g in ipairs(logo.Lights) do
				g[1].Rotation = (g[2] + t * 48) % 360
			end
			for k, w in ipairs(logo.Waves) do
				w[1].Rotation = (w[3] + t * w[2]) % 360
				w[1].ImageTransparency = 0.42 + 0.16 * math.sin(t * 0.9 + k * 2.4)
			end
		end
	end
end

local function pepsiLogo(parent, size)
	size = size or 40
	local ids = Library._logoAssets()
	local root, lights, waves = nil, {}, {}
	if ids then
		root = create("ImageLabel", { Name = "PepsiLogo", BackgroundColor3 = rgb(2, 6, 52), BorderSizePixel = 0, Image = ids.base, Size = UDim2.fromOffset(size, size), Parent = parent })
		corner(UDim.new(1, 0), root)
		-- two sheets of soft light turning against each other behind the P
		for k, look in ipairs({ { rgb(18, 82, 255), 11 }, { rgb(0, 50, 235), -17 } }) do
			waves[k] = { create("ImageLabel", { Name = "Waves", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.99, 0.99), Image = ids.silk, ImageColor3 = look[1], ZIndex = 1, Parent = root }), look[2], k * 130 }
		end
		create("ImageLabel", { Name = "Glyph", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = ids.glyph, ZIndex = 2, Parent = root })
		for name, r in pairs(Library._LogoRects) do
			local light = create("ImageLabel", { Name = "Light", BackgroundTransparency = 1, Image = ids[name], Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3], r[4]), ZIndex = 3, Parent = root })
			local start = name == "stem" and 20 or 110
			lights[#lights + 1] = { create("UIGradient", {
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(70, 150, 255)), ColorSequenceKeypoint.new(0.5, rgb(225, 243, 255)), ColorSequenceKeypoint.new(1, rgb(70, 150, 255)) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.7, 1), NumberSequenceKeypoint.new(1, 1) }),
				Rotation = start,
				Parent = light,
			}), start }
		end
	else
		root, lights = drawnLogo(parent, size)
	end
	table.insert(Library._Logos, { Root = root, Lights = lights, Waves = waves })
	Library._logoTick(os.clock())
	if not Library._LogoJob then
		Library._LogoJob = true
		task.spawn(function()
			while #Library._Logos > 0 do
				pcall(Library._logoTick, os.clock())
				task.wait(Settings.Animations and 1 / 30 or 0.5)
			end
			Library._LogoJob = nil
		end)
	end
	return root, lights[1] and lights[1][1]
end
Library.PepsiLogo = pepsiLogo

-- Shake something sideways (wrong input, locked element).
local function shake(object)
	if not Settings.Animations then
		return
	end
	local base = object.Position
	task.spawn(function()
		for _, dx in ipairs({ 6, -5, 4, -3, 2, 0 }) do
			if not object.Parent then
				return
			end
			object.Position = UDim2.new(base.X.Scale, base.X.Offset + dx, base.Y.Scale, base.Y.Offset)
			task.wait(0.035)
		end
		object.Position = base
	end)
end

-- Text width (approximate is fine for layout decisions).
local measureFont
pcall(function()
	measureFont = Enum.Font.BuilderSansMedium
end)
local function measure(str, size, width)
	str = Library._L.get(tostring(str))
	local ok, v = pcall(function()
		return TextService:GetTextSize(tostring(str), size or 14, measureFont or Enum.Font.Gotham, Vector2.new(width or 10000, 10000))
	end)
	if ok and typeof(v) == "Vector2" then
		return v
	end
	return Vector2.new(#tostring(str) * (size or 14) * 0.52, (size or 14) + 4)
end

-- ======================================================================
-- Keys
-- ======================================================================
local KeyShort = {
	MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3",
	LeftControl = "LCtrl", RightControl = "RCtrl", LeftShift = "LShift", RightShift = "RShift",
	LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Bksp", Escape = "Esc",
	CapsLock = "Caps", PageUp = "PgUp", PageDown = "PgDn", Insert = "Ins", Delete = "Del",
	One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
	Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'",
	Comma = ",", Period = ".", Slash = "/", BackSlash = "\\", Backquote = "`", Space = "Space",
}
local function keyName(key)
	if key == nil then
		return "None"
	end
	if typeof(key) == "EnumItem" then
		return KeyShort[key.Name] or key.Name
	end
	return tostring(key)
end

local function toKey(value)
	if typeof(value) == "EnumItem" then
		return value
	end
	if type(value) == "string" and value ~= "" and value ~= "None" then
		local ok, key = pcall(function()
			return Enum.KeyCode[value]
		end)
		if ok and key then
			return key
		end
		local ok2, mouse = pcall(function()
			return Enum.UserInputType[value]
		end)
		if ok2 and mouse then
			return mouse
		end
	end
	return nil
end

-- ======================================================================
-- Screens
-- ======================================================================
local function guiParent()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		return hui
	end
	local core = getService("CoreGui")
	local ok2 = pcall(function()
		local probe = Instance.new("ScreenGui")
		probe.Parent = core
		probe:Destroy()
	end)
	return ok2 and core or LocalPlayer:WaitForChild("PlayerGui")
end

local function newScreen(name, order)
	local gui = create("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 100,
	})
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.None
	end)
	pcall(function()
		if syn and syn.protect_gui then
			syn.protect_gui(gui)
		end
	end)
	gui.Parent = guiParent()
	return gui
end

local function viewportSize()
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if size.X < 10 then
		return Vector2.new(1280, 720)
	end
	return size
end

-- ======================================================================
-- Files
-- ======================================================================
local function canFiles()
	return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function ensureFolder(path)
	if not canFiles() or type(isfolder) ~= "function" or type(makefolder) ~= "function" then
		return
	end
	local built = ""
	for part in tostring(path):gmatch("[^/]+") do
		built = built == "" and part or (built .. "/" .. part)
		local ok, exists = pcall(isfolder, built)
		if ok and not exists then
			pcall(makefolder, built)
		end
	end
end

local function readJSON(path)
	if not canFiles() then
		return nil
	end
	local okExists, exists = pcall(isfile, path)
	if not okExists or not exists then
		return nil
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	return ok and type(data) == "table" and data or nil
end

local function writeJSON(path, data)
	if not canFiles() then
		return false
	end
	local folder = path:match("^(.*)/[^/]+$")
	if folder then
		ensureFolder(folder)
	end
	local ok = pcall(function()
		writefile(path, HttpService:JSONEncode(data))
	end)
	return ok
end

local function copyText(value)
	local fn = setclipboard or toclipboard or (Clipboard and Clipboard.set)
	if type(fn) == "function" then
		local ok = pcall(fn, tostring(value))
		return ok
	end
	return false
end
Library.Copy = copyText

local function executorName()
	local ok, name, version = pcall(function()
		if identifyexecutor then
			return identifyexecutor()
		elseif getexecutorname then
			return getexecutorname()
		end
	end)
	if ok and name then
		return tostring(name) .. (version and (" " .. tostring(version)) or "")
	end
	return "Unknown"
end
Library.Executor = executorName
local queueSave, loadPreset, SoundPackNames, soundFolder, sfx, preloadSounds
do

-- ======================================================================
-- Applying the theme
-- ======================================================================
local function applyFonts()
	for object, weight in pairs(FontObjects) do
		if object.Parent then
			pcall(function()
				object.FontFace = fontFace(weight)
			end)
		end
	end
end

local function applyShape()
	for c, base in pairs(Corners) do
		if c.Parent then
			c.CornerRadius = UDim.new(0, math.floor(base * Settings.Roundness + 0.5))
		end
	end
end

-- How one big surface looks right now: its transparency and its fill colour.
-- Normal: the theme colour and the Transparency slider.
-- Glass: the window is a see-through tint of the theme's background, a section card is a faint white veil.
function Library._glassLook(stored)
	local card = stored >= 10
	local base = card and stored - 10 or stored
	local alpha = base + (1 - base) * Settings.Transparency
	if not Settings.Glass then
		return alpha, card and Theme.Section or Theme.Background
	end
	if card then
		return math.max(base, math.min(0.86 + Settings.Transparency * 0.2, 0.98)), Color3.new(1, 1, 1)
	end
	return math.max(base, (Settings.Transparency <= 0.5 and 0.3 + Settings.Transparency or 0.8 + (Settings.Transparency - 0.5) * 0.4) - (Theme.Light and 0.08 or 0)), Theme.Background:Lerp(Color3.new(1, 1, 1), Theme.Light and 0 or 0.08)
end

local function applyGlass(smooth)
	for object, stored in pairs(Glass) do
		if object.Parent then
			local alpha, color = Library._glassLook(stored)
			paint(object, { BackgroundTransparency = alpha, BackgroundColor3 = color }, smooth, 0.2)
		end
	end
	-- a glass card needs a clearer edge to read as a card
	for edge, base in pairs(Library._GlassStrokes) do
		if edge.Parent then
			paint(edge, { Transparency = Settings.Glass and math.min(base, 0.8) or base }, smooth, 0.2)
		end
	end
	-- inner panels: light veils on glass, their own theme colour otherwise
	for object, normal in pairs(Library._Soft) do
		local slot = object.Parent and Library._softSlot(object)
		if slot then
			local props = {
				BackgroundTransparency = Settings.Glass and Library._softAlpha(normal) or normal,
				BackgroundColor3 = Settings.Glass and Color3.new(1, 1, 1) or Theme[slot],
			}
			Library._softSkip = props
			paint(object, props, smooth, 0.2)
		end
	end
	if Library._Island and Library._Island.Parent then
		paint(Library._Island, { BackgroundTransparency = Settings.GlassPopups and 0.45 or 0 }, smooth, 0.2)
	end
	-- surfaces outside the window (Glass popups); one that was recoloured by hand is left alone
	for object, normal in pairs(Library._Float) do
		local bound = object.Parent and Bindings.Section[object]
		if bound and bound.BackgroundColor3 then
			local alpha, color = Library._floatLook(normal)
			local props = { BackgroundTransparency = alpha, BackgroundColor3 = color }
			Library._softSkip = props
			paint(object, props, smooth, 0.2)
		end
	end
end

local function applyGradients()
	for g, slots in pairs(Gradients) do
		if g.Parent then
			g.Color = accentSequence(slots[1], slots[2])
		end
	end
end

local function applyTheme(smooth)
	derive()
	local pending = {}
	for slot, set in pairs(Bindings) do
		local value = Theme[slot]
		if value then
			for object, props in pairs(set) do
				if object.Parent then
					local entry = pending[object]
					if not entry then
						entry = {}
						pending[object] = entry
					end
					for prop in pairs(props) do
						-- on glass the big surfaces and inner panels keep their glass fill, whatever the theme says
						if Settings.Glass and prop == "BackgroundColor3" and Glass[object] then
							local _, color = Library._glassLook(Glass[object])
							entry[prop] = color
						elseif Settings.Glass and prop == "BackgroundColor3" and Library._Soft[object] ~= nil and (slot == "Field" or slot == "Element" or slot == "ElementHover") then
							entry[prop] = Color3.new(1, 1, 1)
						elseif Settings.GlassPopups and prop == "BackgroundColor3" and slot == "Section" and Library._Float[object] ~= nil then
							local _, color = Library._floatLook(0)
							entry[prop] = color
						else
							entry[prop] = value
						end
					end
				end
			end
		end
	end
	local running = {}
	for object, props in pairs(pending) do
		local t = smooth and tween(object, props, 0.3) or nil
		if t then
			running[object] = { Tween = t, Props = props }
		elseif not smooth then
			setProps(object, props)
		end
	end
	applyGradients()
	-- Remember where each tweening object is now, so we can tell which ones a painter set by hand.
	local before = {}
	for object, entry in pairs(running) do
		local snap = {}
		for prop in pairs(entry.Props) do
			snap[prop] = object[prop]
		end
		before[object] = snap
	end
	ThemeTweens = running
	for _, fn in ipairs(Painters) do
		safeCall(fn, smooth)
	end
	ThemeTweens = nil
	-- A painter that set a colour directly (switch knob, selected segment text) owns that colour:
	-- stop the theme tween so it can't fade it back, and finish the object's other colours now.
	for object, entry in pairs(running) do
		local snap = before[object]
		local touched = nil
		for prop in pairs(entry.Props) do
			if object[prop] ~= snap[prop] then
				touched = touched or {}
				touched[prop] = true
			end
		end
		if touched then
			pcall(function()
				entry.Tween:Cancel()
			end)
			for prop, value in pairs(entry.Props) do
				if not touched[prop] then
					pcall(function()
						object[prop] = value
					end)
				end
			end
		end
	end
	Library.ThemeChanged:Fire()
end

-- Live edits (dragging a colour picker) repaint at most ~30 times a second.
local refreshQueued = false
local function queueRefresh()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(0.03, function()
		refreshQueued = false
		applyTheme(false)
	end)
end

function Library:RefreshTheme(smooth)
	applyTheme(smooth)
end

-- ======================================================================
-- Settings: saved per person in PepsiUI/settings.json
-- ======================================================================
local SETTINGS_PATH = Library.Folder .. "/settings.json"
Library.WindowState = {}

function Library:SaveSettings()
	local data = { Settings = {}, ThemeColors = {}, Window = Library.WindowState, Version = Library.Version, Schema = 4 }
	for k, v in pairs(Settings) do
		local t = type(v)
		if t == "string" or t == "number" or t == "boolean" then
			data.Settings[k] = v
		end
	end
	for slot in pairs(DefaultTheme) do
		data.ThemeColors[slot] = toHex(Theme[slot])
	end
	return writeJSON(SETTINGS_PATH, data)
end

local saveQueued = false
function queueSave()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(0.8, function()
		saveQueued = false
		if not Library.Unloaded then
			Library:SaveSettings()
		end
	end)
end
Library.QueueSave = queueSave

function loadPreset(name)
	local preset = Themes[name]
	if not preset then
		return false
	end
	for k, v in pairs(DefaultTheme) do
		Theme[k] = v
	end
	for k, v in pairs(preset) do
		if DefaultTheme[k] then
			Theme[k] = v
		end
	end
	return true
end

function Library:LoadSettings()
	if self.SettingsLoaded then
		return
	end
	self.SettingsLoaded = true
	local data = readJSON(SETTINGS_PATH)
	if data and type(data.Settings) == "table" and type(data.Settings.Language) == "string" then
		Settings.Language = data.Settings.Language
	end
	pcall(function()
		if Settings.Language == "" and type(getgenv().PepsiHubLanguage) == "string" then
			Settings.Language = getgenv().PepsiHubLanguage
		end
	end)
	if Settings.Language ~= "" then
		Library._L.use(Settings.Language)
		-- labels made before this point (the loading screen)
		if Library._L.Code ~= "en" then
			task.spawn(safeCall, Library._L.refresh)
		end
	end
	-- Settings saved by older versions are skipped so everyone starts on the new look.
	if not data or (tonumber(data.Schema) or 1) < 3 then
		loadPreset(Settings.Theme)
		derive()
		return
	end
	-- Schema 3 still had the old default theme; move those players onto the Christmas default once.
	local oldDefault = (tonumber(data.Schema) or 1) < 4 and type(data.Settings) == "table" and (data.Settings.Theme == nil or data.Settings.Theme == "Pepsi")
	if type(data.Settings) == "table" then
		for k, v in pairs(data.Settings) do
			local default = DefaultSettings[k]
			if (default ~= nil and type(v) == type(default)) or (k == "Collapsed" and type(v) == "boolean") then
				Settings[k] = v
			end
		end
	end
	if oldDefault then
		Settings.Theme = DefaultSettings.Theme
	end
	if Settings.Theme == "Custom" and type(data.ThemeColors) == "table" then
		for slot, hex in pairs(data.ThemeColors) do
			local c = fromHex(hex)
			if c and DefaultTheme[slot] then
				Theme[slot] = c
			end
		end
	elseif not loadPreset(Settings.Theme) then
		Settings.Theme = DefaultSettings.Theme
		loadPreset(Settings.Theme)
	end
	if type(data.Window) == "table" then
		Library.WindowState = data.Window
	end
	Settings.AnimSpeed = math.clamp(tonumber(Settings.AnimSpeed) or 1, 0.25, 3)
	Settings.Roundness = math.clamp(tonumber(Settings.Roundness) or 1, 0, 2.5)
	Settings.Transparency = math.clamp(tonumber(Settings.Transparency) or 0, 0, 0.9)
	Settings.Volume = math.clamp(tonumber(Settings.Volume) or 0.6, 0, 1)
	derive()
end

function Library:ResetSettings()
	for k, v in pairs(DefaultSettings) do
		-- resetting the look must not switch the language or ask for it again
		if k ~= "Language" then
			Settings[k] = v
		end
	end
	loadPreset(DefaultSettings.Theme)
	applyFonts()
	applyShape()
	applyGlass(true)
	Library._applyShadows()
	applyTheme(true)
	for k, v in pairs(Settings) do
		Library.SettingChanged:Fire(k, v)
	end
	queueSave()
end

-- Change one setting and apply it everywhere.
function Library:SetSetting(key, value)
	if Settings[key] == value then
		return
	end
	Settings[key] = value
	if key == "Font" then
		applyFonts()
	elseif key == "Roundness" then
		applyShape()
	elseif key == "Transparency" then
		applyGlass(false)
	elseif key == "Glass" then
		applyGlass(true)
	elseif key == "NoShadows" or key == "NoBackShadow" then
		Library._applyShadows()
	elseif key == "GlassPopups" then
		applyGlass(true)
		applyTheme(true) -- on-screen buttons repaint themselves through their painter
	elseif key == "Gradient" then
		applyGradients()
		applyTheme(false)
	end
	Library.SettingChanged:Fire(key, value)
	queueSave()
end

function Library:GetSetting(key)
	return Settings[key]
end

-- ======================================================================
-- Theme API
-- ======================================================================
function Library:SetTheme(theme, smooth)
	if smooth == nil then
		smooth = true
	end
	if type(theme) == "string" then
		if not loadPreset(theme) then
			return false
		end
		Settings.Theme = theme
	elseif type(theme) == "table" then
		for k, v in pairs(theme) do
			local c = fromHex(v)
			if c and DefaultTheme[k] then
				Theme[k] = c
			end
		end
		Settings.Theme = "Custom"
	end
	applyTheme(smooth)
	queueSave()
	return true
end

function Library:SetThemeColor(slot, color, smooth)
	color = fromHex(color)
	if not color or not DefaultTheme[slot] then
		return
	end
	Theme[slot] = color
	Settings.Theme = "Custom"
	if smooth then
		applyTheme(true)
	else
		queueRefresh()
	end
	queueSave()
end

-- v1 compatible: change just the accent pair.
function Library:SetAccent(a, b)
	Theme.AccentA = fromHex(a) or Theme.AccentA
	Theme.AccentB = fromHex(b) or Theme.AccentA
	Settings.Theme = "Custom"
	applyTheme(true)
	queueSave()
end

function Library:SetFont(name)
	if FontFamilies[name] then
		self:SetSetting("Font", name)
	end
end

function Library:GetTheme()
	local out = {}
	for slot in pairs(DefaultTheme) do
		out[slot] = Theme[slot]
	end
	return out
end

-- A short text that holds the whole theme (to share it with friends).
function Library:ExportTheme()
	local parts = {}
	for _, entry in ipairs(ThemeSlots) do
		table.insert(parts, toHex(Theme[entry[1]]))
	end
	return "PEPSI-" .. table.concat(parts, "-")
end

function Library:ImportTheme(code)
	code = tostring(code or ""):gsub("%s", "")
	local hexes = {}
	for hex in code:gmatch("%x%x%x%x%x%x") do
		table.insert(hexes, hex)
	end
	if #hexes < #ThemeSlots then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(code)
		end)
		if ok and type(data) == "table" then
			return self:SetTheme(data, true)
		end
		return false
	end
	for i, entry in ipairs(ThemeSlots) do
		local c = fromHex(hexes[i])
		if c then
			Theme[entry[1]] = c
		end
	end
	Settings.Theme = "Custom"
	applyTheme(true)
	queueSave()
	return true
end

-- ======================================================================
-- Sounds
-- Roblox's own public UI sounds, so they play in every game.
-- { asset id, volume, pitch }
-- ======================================================================
local SoundPacks = {
	Pepsi = {
		Click = { 15675032796, 0.5, 1 },
		Hover = { 10066936758, 0.16, 1.15 },
		ToggleOn = { 9119717523, 0.45, 1.1 },
		ToggleOff = { 9119717529, 0.45, 0.92 },
		Tab = { 17208396156, 0.32, 1 },
		Open = { 10128766965, 0.35, 1.05 },
		Close = { 10128766965, 0.3, 0.85 },
		Notify = { 17208361335, 0.4, 1 },
		Warning = { 17208372272, 0.45, 1 },
		Error = { 17208372272, 0.5, 0.82 },
		Success = { 15675085146, 0.4, 1 },
		Pop = { 15675055424, 0.32, 1 },
		Slide = { 15675032796, 0.1, 1.7 },
		Type = { 15675032796, 0.06, 2 },
		Delete = { 15675075163, 0.4, 1 },
		Back = { 10066914500, 0.32, 1 },
		Whoosh = { 15674975792, 0.28, 1 },
		Loaded = { 15675043410, 0.35, 1 },
	},
	Soft = {
		Click = { 10128760939, 0.3, 1 },
		Hover = { 17208339919, 0.12, 1 },
		ToggleOn = { 10066968815, 0.32, 1.12 },
		ToggleOff = { 10066968815, 0.28, 0.9 },
		Tab = { 10128760939, 0.26, 1.12 },
		Open = { 15675037413, 0.3, 1 },
		Close = { 15675037413, 0.24, 0.85 },
		Notify = { 17208204604, 0.34, 1 },
		Pop = { 17208204604, 0.28, 1.15 },
		Slide = { 17208343514, 0.07, 1.4 },
		Type = { 17208343514, 0.05, 1.8 },
	},
	Bright = {
		Click = { 15675059323, 0.42, 1 },
		Hover = { 10066942189, 0.15, 1.2 },
		ToggleOn = { 9119713951, 0.42, 1.15 },
		ToggleOff = { 9119713951, 0.38, 0.88 },
		Tab = { 10066968815, 0.32, 1 },
		Notify = { 15675085146, 0.4, 1.1 },
		Pop = { 15675055424, 0.38, 1.2 },
		Slide = { 15675059323, 0.08, 1.8 },
	},
}
Library.SoundPacks = SoundPacks
SoundPackNames = { "Pepsi", "Soft", "Bright" }
Library.SoundPackNames = SoundPackNames

local SoundCache, SoundLast = {}, {}
-- (declared above) local soundFolder
local function soundParent()
	if soundFolder and soundFolder.Parent then
		return soundFolder
	end
	local ok, folder = pcall(function()
		local f = Instance.new("Folder")
		f.Name = "PepsiUI_Sounds"
		f.Parent = guiParent()
		return f
	end)
	soundFolder = ok and folder or nil
	return soundFolder
end

local function soundDef(name)
	local pack = SoundPacks[Settings.SoundPack] or SoundPacks.Pepsi
	return pack[name] or SoundPacks.Pepsi[name]
end

local function getSound(name, def)
	local s = SoundCache[name]
	if not s or not s.Parent then
		s = Instance.new("Sound")
		s.Name = name
		s.Parent = soundParent()
		SoundCache[name] = s
	end
	local id = "rbxassetid://" .. tostring(def[1])
	if s.SoundId ~= id then
		s.SoundId = id
	end
	return s
end

function Library:PlaySound(name, pitch, volume)
	if not Settings.Sounds or self.Unloaded or Settings.Volume <= 0 then
		return
	end
	if name == "Hover" and not Settings.HoverSounds then
		return
	end
	local def = soundDef(name)
	if not def then
		return
	end
	local now = os.clock()
	local gap = (name == "Slide" or name == "Type") and 0.035 or 0.05
	if SoundLast[name] and now - SoundLast[name] < gap then
		return
	end
	SoundLast[name] = now
	local s = getSound(name, def)
	s.Volume = def[2] * Settings.Volume * 2 * (volume or 1)
	s.PlaybackSpeed = def[3] * (pitch or 1)
	local ok = pcall(function()
		SoundService:PlayLocalSound(s)
	end)
	if not ok then
		pcall(function()
			s.TimePosition = 0
			s:Play()
		end)
	end
end

function sfx(name, pitch, volume)
	Library:PlaySound(name, pitch, volume)
end

function Library:SetSound(name, id, volume, pitch)
	SoundPacks.Pepsi[name] = { tonumber(id) or id, volume or 0.4, pitch or 1 }
end

local preloaded = false
function preloadSounds()
	if preloaded then
		return
	end
	preloaded = true
	task.spawn(function()
		local sounds = {}
		for name in pairs(SoundPacks.Pepsi) do
			local def = soundDef(name)
			if def then
				table.insert(sounds, getSound(name, def))
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
	end)
end
end
local snapshot, fadeItems, Overlay, Tooltip, attachTooltip, Context, attachContext, NotifyTypes, stackHolder
do

-- ======================================================================
-- Fading whole groups of objects (Roblox has no opacity for frames, so we remember
-- every transparency and tween them all).
-- ======================================================================
function snapshot(root)
	local items = {}
	local function add(obj)
		if obj:IsA("UIStroke") then
			table.insert(items, { Obj = obj, Stroke = obj.Transparency })
		elseif obj:IsA("GuiObject") then
			-- a surface that is on glass right now is remembered with its NORMAL transparency: the fade
			-- goes back through tween(), which turns the normal value into the glass one again
			local bg = obj.BackgroundTransparency
			if Settings.GlassPopups and Library._Float[obj] ~= nil then
				bg = Library._Float[obj]
			elseif Settings.Glass and Library._Soft[obj] ~= nil and Library._softSlot(obj) then
				bg = Library._Soft[obj]
			end
			local entry = { Obj = obj, Bg = bg }
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				entry.Text = obj.TextTransparency
			end
			if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
				entry.Image = obj.ImageTransparency
			end
			if obj:IsA("ScrollingFrame") then
				entry.Bar = obj.ScrollBarImageTransparency
			end
			table.insert(items, entry)
		end
	end
	add(root)
	for _, d in ipairs(root:GetDescendants()) do
		add(d)
	end
	return items
end

function fadeItems(items, out, time)
	for _, e in ipairs(items) do
		if e.Obj.Parent or e.Obj == items[1].Obj then
			local props = {}
			if e.Bg ~= nil then
				props.BackgroundTransparency = out and 1 or e.Bg
			end
			if e.Text ~= nil then
				props.TextTransparency = out and 1 or e.Text
			end
			if e.Image ~= nil then
				props.ImageTransparency = out and 1 or e.Image
			end
			if e.Bar ~= nil then
				props.ScrollBarImageTransparency = out and 1 or e.Bar
			end
			if e.Stroke ~= nil then
				props.Transparency = out and 1 or e.Stroke
			end
			if time and time > 0 then
				tween(e.Obj, props, time)
			else
				setProps(e.Obj, props)
			end
		end
	end
end

-- ======================================================================
-- Overlay: one screen above everything for tooltips, menus, toasts and the loader.
-- ======================================================================
Overlay = {}
local function overlay()
	if Overlay.Gui and Overlay.Gui.Parent then
		return Overlay
	end
	local gui = newScreen("PepsiUI_Overlay", 1000)
	Overlay.Gui = gui
	Overlay.Root = create("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	return Overlay
end

-- Converts an AbsolutePosition to an offset inside the overlay.
local function overlayPoint(abs)
	return abs - overlay().Root.AbsolutePosition
end

local function overlaySize()
	local size = overlay().Root.AbsoluteSize
	if size.X < 10 then
		return viewportSize()
	end
	return size
end

-- ======================================================================
-- Tooltips (hover on PC, long press on phones)
-- ======================================================================
Tooltip = { Token = 0 }
local function ensureTooltip()
	if Tooltip.Frame and Tooltip.Frame.Parent then
		return
	end
	local o = overlay()
	-- Grows with its text up to 260 wide, then wraps.
	local frame = create("Frame", {
		Name = "Tooltip",
		BackgroundColor3 = "Section",
		BackgroundTransparency = 0.02,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
		ZIndex = 50,
		Parent = o.Root,
	})
	corner(8, frame)
	stroke(frame, 0.82)
	padding(frame, 6, 11, 7, 11)
	local label = text({
		Parent = frame,
		Text = "",
		Size = 13,
		Color = "Text",
		Wrap = true,
		Rich = true,
		Auto = Enum.AutomaticSize.XY,
		Sz = UDim2.fromOffset(0, 0),
		Z = 51,
	})
	create("UISizeConstraint", { MaxSize = Vector2.new(260, 400), Parent = label })
	Tooltip.Frame, Tooltip.Label, Tooltip.Scale = frame, label, create("UIScale", { Parent = frame })
end

local function placeTooltip()
	local frame = Tooltip.Frame
	local screen = overlaySize()
	local size = frame.AbsoluteSize
	local pos
	if Tooltip.Anchor and Tooltip.Anchor.Parent then
		local a = overlayPoint(Tooltip.Anchor.AbsolutePosition)
		local s = Tooltip.Anchor.AbsoluteSize
		pos = Vector2.new(a.X + s.X / 2 - size.X / 2, a.Y - size.Y - 8)
		if pos.Y < 4 then
			pos = Vector2.new(pos.X, a.Y + s.Y + 8)
		end
	else
		local m = mouseLocation()
		pos = Vector2.new(m.X + 16, m.Y + 18)
		if pos.X + size.X > screen.X - 6 then
			pos = Vector2.new(m.X - size.X - 10, pos.Y)
		end
		if pos.Y + size.Y > screen.Y - 6 then
			pos = Vector2.new(pos.X, m.Y - size.Y - 10)
		end
	end
	pos = Vector2.new(math.clamp(pos.X, 6, math.max(6, screen.X - size.X - 6)), math.clamp(pos.Y, 6, math.max(6, screen.Y - size.Y - 6)))
	frame.Position = UDim2.fromOffset(pos.X, pos.Y)
end

function Library:ShowTooltip(content, anchor)
	if not Settings.Tooltips or type(content) ~= "string" or content == "" then
		return
	end
	ensureTooltip()
	Tooltip.Token += 1
	local frame, label = Tooltip.Frame, Tooltip.Label
	label.Text = tostring(content)
	Tooltip.Anchor = anchor
	frame.Visible = true
	placeTooltip()
	frame.BackgroundTransparency = 1
	label.TextTransparency = 1
	Tooltip.Scale.Scale = 0.94
	tween(frame, { BackgroundTransparency = 0.02 }, 0.15)
	tween(label, { TextTransparency = 0 }, 0.15)
	tween(Tooltip.Scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
	if not anchor and not Tooltip.Job then
		Tooltip.Job = Ticker.Add(function()
			if not frame.Visible then
				Tooltip.Job = nil
				return true
			end
			placeTooltip()
		end)
	end
end

function Library:HideTooltip()
	if not Tooltip.Frame then
		return
	end
	Tooltip.Token += 1
	local token = Tooltip.Token
	tween(Tooltip.Frame, { BackgroundTransparency = 1 }, 0.1)
	tween(Tooltip.Label, { TextTransparency = 1 }, 0.1)
	task.delay(0.1, function()
		if Tooltip.Token == token and Tooltip.Frame then
			Tooltip.Frame.Visible = false
		end
	end)
end

-- Hover something for a moment to see its tooltip.
function attachTooltip(object, source)
	local hovering, token = false, 0
	object.MouseEnter:Connect(function()
		if Library.Mobile then
			return
		end
		hovering = true
		token += 1
		local mine = token
		task.delay(0.45, function()
			if hovering and token == mine then
				-- (not "and/or": a source that returns nothing must show nothing)
				local value = source
				if type(source) == "function" then
					value = source()
				end
				if type(value) == "string" and value ~= "" then
					Library:ShowTooltip(value)
				end
			end
		end)
	end)
	object.MouseLeave:Connect(function()
		hovering = false
		token += 1
		Library:HideTooltip()
	end)
	object.InputBegan:Connect(function(input)
		if isPress(input) then
			hovering = false
			token += 1
			Library:HideTooltip()
		end
	end)
end

-- ======================================================================
-- Context menu (right click on PC, long press on phones)
-- items = { { Name, Icon, Callback, Danger, Hint }, { Divider = true }, { Header = "x", Text = "y" } }
-- ======================================================================
Context = {}
function Library:CloseContextMenu()
	local menu = Context.Menu
	if not menu then
		return
	end
	Context.Menu = nil
	local catcher, frame, scale = menu.Catcher, menu.Frame, menu.Scale
	catcher:Destroy()
	tween(scale, { Scale = 0.94 }, 0.12)
	fadeItems(menu.Items, true, 0.12)
	task.delay(0.13, function()
		frame:Destroy()
	end)
end

function Library:ContextMenu(items, at)
	self:CloseContextMenu()
	self:HideTooltip()
	if not items or #items == 0 then
		return
	end
	local o = overlay()
	local mobile = Library.Mobile
	local rowH = mobile and 38 or 30
	local width = mobile and 240 or 210
	local catcher = create("TextButton", {
		Name = "ContextCatcher",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = mobile and 0.6 or 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 60,
		Parent = o.Root,
	})
	local frame = create("Frame", {
		Name = "ContextMenu",
		BackgroundColor3 = "Section",
		Size = UDim2.fromOffset(width, 0),
		ZIndex = 61,
		Parent = o.Root,
	})
	corner(11, frame)
	stroke(frame, 0.84)
	padding(frame, 5, 5, 5, 5)
	list(frame, 2)
	local height = 10
	for i, item in ipairs(items) do
		if item.Divider then
			local line = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 7), LayoutOrder = i, ZIndex = 62, Parent = frame })
			create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.9, BorderSizePixel = 0, Position = UDim2.fromOffset(4, 3), Size = UDim2.new(1, -8, 0, 1), ZIndex = 62, Parent = line })
			height += 7 + 2
		elseif item.Header then
			local body = item.Text and tostring(item.Text) or nil
			local bodyH = body and measure(body, 12, width - 24).Y + 2 or 0
			local h = 22 + (body and bodyH + 2 or 0) + 4
			local head = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h), LayoutOrder = i, ZIndex = 62, Parent = frame })
			text({ Parent = head, Text = tostring(item.Header), Font = "Bold", Size = 13, Pos = UDim2.fromOffset(8, 4), Sz = UDim2.new(1, -16, 0, 18), Truncate = true, Z = 63 })
			if body then
				text({ Parent = head, Text = body, Size = 12, Color = "SubText", Wrap = true, YAlign = Enum.TextYAlignment.Top, Pos = UDim2.fromOffset(8, 23), Sz = UDim2.new(1, -16, 0, bodyH), Z = 63 })
			end
			height += h + 2
		else
			local row = create("TextButton", {
				Name = "Item",
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = item.Danger and "Error" or "ElementHover",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, rowH),
				LayoutOrder = i,
				ZIndex = 62,
				Parent = frame,
			})
			corner(7, row)
			local x = 8
			if item.Icon then
				local img, ok = icon(row, item.Icon, 15, item.Danger and "Error" or "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 63 })
				if ok then
					x = 30
				else
					img:Destroy()
				end
			end
			local label = text({ Parent = row, Text = tostring(item.Name or ""), Size = 13, Color = item.Danger and "Error" or "Text", Pos = UDim2.fromOffset(x, 0), Sz = UDim2.new(1, -x - 50, 1, 0), Truncate = true, Z = 63 })
			if item.Hint then
				text({ Parent = row, Text = tostring(item.Hint), Font = "Mono", Size = 11, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, -8, 0, 0), Sz = UDim2.new(0, 60, 1, 0), Z = 63 })
			end
			if item.Disabled then
				label.TextTransparency = 0.5
			end
			row.MouseEnter:Connect(function()
				tween(row, { BackgroundTransparency = item.Danger and 0.85 or 0.2 }, 0.1)
				sfx("Hover")
			end)
			row.MouseLeave:Connect(function()
				tween(row, { BackgroundTransparency = 1 }, 0.12)
			end)
			row.Activated:Connect(function()
				if item.Disabled then
					return
				end
				sfx("Click")
				Library:CloseContextMenu()
				task.spawn(safeCall, item.Callback)
			end)
			height += rowH + 2
		end
	end
	frame.Size = UDim2.fromOffset(width, height)
	local screen = overlaySize()
	local pos
	if typeof(at) == "Instance" then
		local a = overlayPoint(at.AbsolutePosition)
		local s = at.AbsoluteSize
		if mobile then
			pos = Vector2.new(a.X + s.X / 2 - width / 2, a.Y + s.Y + 6)
		else
			pos = Vector2.new(a.X + s.X - width, a.Y + s.Y + 4)
		end
		if pos.Y + height > screen.Y - 8 then
			pos = Vector2.new(pos.X, a.Y - height - 6)
		end
	elseif typeof(at) == "Vector2" then
		pos = at
	else
		pos = mouseLocation()
	end
	if mobile and typeof(at) ~= "Vector2" then
		pos = Vector2.new(screen.X / 2 - width / 2, math.clamp(pos.Y, 8, math.max(8, screen.Y - height - 8)))
	end
	pos = Vector2.new(math.clamp(pos.X, 8, math.max(8, screen.X - width - 8)), math.clamp(pos.Y, 8, math.max(8, screen.Y - height - 8)))
	frame.Position = UDim2.fromOffset(pos.X, pos.Y)
	local scale = create("UIScale", { Scale = 0.92, Parent = frame })
	local snap = snapshot(frame)
	fadeItems(snap, true)
	fadeItems(snap, false, 0.14)
	tween(scale, { Scale = 1 }, 0.28, Enum.EasingStyle.Back)
	catcher.Activated:Connect(function()
		Library:CloseContextMenu()
	end)
	catcher.MouseButton2Click:Connect(function()
		Library:CloseContextMenu()
	end)
	Context.Menu = { Catcher = catcher, Frame = frame, Scale = scale, Items = snap }
	sfx("Pop", 1.1)
end

-- Right click or long press on an object opens a menu built by getItems().
function attachContext(object, getItems)
	object.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			if os.clock() - (Context.LastOpen or 0) < 0.25 then
				return
			end
			local items = getItems()
			if items then
				Context.LastOpen = os.clock()
				Library:ContextMenu(items)
			end
		elseif isTouch(input) then
			local start = input.Position
			local alive = true
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End or (input.Position - start).Magnitude > 10 then
					alive = false
					conn:Disconnect()
				end
			end)
			task.delay(0.55, function()
				if alive and not Drag.Active and os.clock() - (Context.LastOpen or 0) > 0.25 then
					alive = false
					pcall(function()
						conn:Disconnect()
					end)
					local items = getItems()
					if items then
						Context.LastOpen = os.clock()
						Context.LongPressAt = os.clock()
						Library:ContextMenu(items, object)
					end
				end
			end)
		end
	end)
end

-- ======================================================================
-- Notifications
-- ======================================================================
NotifyTypes = {
	Info = { Icon = "bell", Slot = nil, Sound = "Notify" },
	Success = { Icon = "circle-check", Slot = "Success", Sound = "Success" },
	Warning = { Icon = "triangle-alert", Slot = "Warning", Sound = "Warning" },
	Error = { Icon = "circle-x", Slot = "Error", Sound = "Error" },
}
Library.NotifyAdded = Signal.new()
local Toasts = { List = {}, Order = 0 }
local Island = { Queue = {}, Busy = false }

function stackHolder()
	local o = overlay()
	local position = Settings.NotifyPosition
	if Toasts.Holder and Toasts.Holder.Parent and Toasts.Position == position then
		return Toasts.Holder
	end
	if Toasts.Holder then
		Toasts.Holder:Destroy()
		table.clear(Toasts.List)
	end
	local top = position:find("Top") ~= nil
	local left = position:find("left") ~= nil
	local center = position:find("center") ~= nil
	local width = Library.Mobile and 300 or 330
	local holder = create("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(center and 0.5 or (left and 0 or 1), top and 0 or 1),
		Position = UDim2.new(center and 0.5 or (left and 0 or 1), center and 0 or (left and 18 or -18), top and 0 or 1, top and 64 or -18),
		Size = UDim2.fromOffset(width, 700),
		ZIndex = 40,
		Parent = o.Root,
	})
	list(holder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center, top and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom)
	Toasts.Holder, Toasts.Position, Toasts.Top, Toasts.Left, Toasts.Width = holder, position, top, left or center, width
	return holder
end

local function toastHeight(width, opts)
	local contentWidth = width - 74
	local h = 12 + 18
	if opts.Content ~= "" then
		h += 3 + measure(opts.Content, 13, contentWidth).Y
	end
	if opts.Buttons then
		h += 36
	end
	return math.max(58, h + 14)
end

local function showToast(opts, kind)
	local holder = stackHolder()
	local width = Toasts.Width
	Toasts.Order += 1
	local fromLeft = Toasts.Left and Toasts.Position:find("center") == nil
	local offX = fromLeft and -(width + 30) or (width + 30)
	if Toasts.Position:find("center") then
		offX = 0
	end
	local height = toastHeight(width, opts)
	local slot = create("Frame", {
		Name = "Toast",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, 0),
		LayoutOrder = Toasts.Top and -Toasts.Order or Toasts.Order,
		Parent = holder,
	})
	local card = create("Frame", {
		Name = "Card",
		BackgroundColor3 = "Section",
		BackgroundTransparency = 0.03,
		Size = UDim2.new(1, 0, 0, height),
		Position = UDim2.fromOffset(offX, Toasts.Position:find("center") and (Toasts.Top and -24 or 24) or 0),
		Parent = slot,
	})
	corner(12, card)
	Library._float(card)
	local cardStroke = stroke(card, 0.9)
	local tint = kind.Slot or "AccentA"
	-- Soft tinted circle with the icon in the type's colour.
	local tile = create("Frame", { Name = "Tile", Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = tint, BackgroundTransparency = 0.84, Parent = card })
	corner(UDim.new(1, 0), tile)
	icon(tile, opts.Icon or kind.Icon, 17, tint, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	text({ Parent = card, Text = opts.Title, Font = "SemiBold", Size = 14, Pos = UDim2.fromOffset(60, 12), Sz = UDim2.new(1, -110, 0, 18), Truncate = true })
	text({ Parent = card, Text = "now", Font = "Medium", Size = 11, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, -34, 0, 13), Sz = UDim2.fromOffset(40, 16) })
	if opts.Content ~= "" then
		text({
			Parent = card,
			Text = opts.Content,
			Size = 13,
			Color = "SubText",
			Wrap = true,
			Rich = true,
			YAlign = Enum.TextYAlignment.Top,
			Pos = UDim2.fromOffset(60, 33),
			Sz = UDim2.new(1, -74, 0, measure(opts.Content, 13, width - 74).Y + 2),
		})
	end
	local closeButton = create("TextButton", {
		Name = "Close",
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(22, 22),
		ZIndex = 6,
		Parent = card,
	})
	local closeIcon = icon(closeButton, "x", 14, "Dim", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
	local progress = create("Frame", {
		Name = "Progress",
		BackgroundColor3 = "Stroke",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -1),
		Size = UDim2.new(1, -28, 0, 2),
		BackgroundTransparency = 0.8,
		Parent = card,
	})
	corner(UDim.new(1, 0), progress)
	local hit = create("TextButton", { Name = "Hit", AutoButtonColor = false, Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = card })

	local toast = { Slot = slot, Card = card, Closed = false }
	local remaining = opts.Duration
	local paused = false
	local function close(direction)
		if toast.Closed then
			return
		end
		toast.Closed = true
		local i = table.find(Toasts.List, toast)
		if i then
			table.remove(Toasts.List, i)
		end
		local outX = offX
		if direction then
			outX = direction * (width + 40)
		end
		tween(card, { Position = UDim2.fromOffset(outX, card.Position.Y.Offset) }, 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		fadeItems(snapshot(card), true, 0.28)
		task.delay(0.26, function()
			tween(slot, { Size = UDim2.fromOffset(width, 0) }, 0.22)
			task.delay(0.24, function()
				slot:Destroy()
			end)
		end)
		safeCall(opts.OnClose)
	end
	toast.Close = close

	if opts.Buttons then
		local row = create("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 60, 1, -12), Size = UDim2.new(1, -74, 0, 28), ZIndex = 6, Parent = card })
		list(row, 6, Enum.FillDirection.Horizontal)
		for i, b in ipairs(opts.Buttons) do
			local primary = i == 1
			local button = create("TextButton", {
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = primary and "AccentA" or "Element",
				Size = UDim2.fromOffset(0, 26),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = i,
				ZIndex = 7,
				Parent = row,
			})
			corner(8, button)
			padding(button, 0, 12, 0, 12)
			if not primary then
				stroke(button, 0.88)
			end
			text({ Parent = button, Text = tostring(b.Name or b.Title or "OK"), Font = "SemiBold", Size = 12, Color = primary and "OnAccent" or "Text", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 26), Z = 8 })
			button.Activated:Connect(function()
				sfx("Click")
				close()
				task.spawn(safeCall, b.Callback)
			end)
		end
	end

	-- Hover pauses the timer; swipe sideways to dismiss; tap runs the click action.
	hit.MouseEnter:Connect(function()
		paused = true
		tween(cardStroke, { Transparency = 0.7 }, 0.15)
		tween(closeIcon, { ImageColor3 = Theme.Text }, 0.15)
	end)
	hit.MouseLeave:Connect(function()
		paused = false
		tween(cardStroke, { Transparency = 0.9 }, 0.15)
		tween(closeIcon, { ImageColor3 = Theme.Dim }, 0.15)
	end)
	closeButton.Activated:Connect(function()
		sfx("Back")
		close()
	end)
	hit.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		local start = input.Position
		local moved = 0
		paused = true
		startDrag(input, function(move)
			moved = move.Position.X - start.X
			if math.abs(moved) > 4 then
				card.Position = UDim2.fromOffset(moved, card.Position.Y.Offset)
			end
		end, function()
			paused = false
			if math.abs(moved) > 80 then
				close(moved > 0 and 1 or -1)
			elseif math.abs(moved) > 4 then
				tween(card, { Position = UDim2.fromOffset(0, card.Position.Y.Offset) }, 0.35, Enum.EasingStyle.Back)
			else
				if opts.Callback then
					task.spawn(safeCall, opts.Callback)
				end
				close()
			end
		end)
	end)

	table.insert(Toasts.List, toast)
	while #Toasts.List > 5 do
		Toasts.List[1].Close()
	end

	-- Enter: the slot opens, then the card slides in.
	tween(slot, { Size = UDim2.fromOffset(width, height) }, 0.28)
	tween(card, { Position = UDim2.fromOffset(0, 0) }, 0.5, Enum.EasingStyle.Back)
	local items = snapshot(card)
	fadeItems(items, true)
	fadeItems(items, false, 0.3)
	Ticker.Add(function(dt)
		if toast.Closed then
			return true
		end
		if not paused then
			remaining -= dt
		end
		progress.Size = UDim2.new(math.clamp(remaining / opts.Duration, 0, 1), -28 * math.clamp(remaining / opts.Duration, 0, 1), 0, 2)
		if remaining <= 0 then
			close()
			return true
		end
	end)
	return toast
end

-- Dynamic island: a pill at the top that grows into the message.
local ISLAND_BG = rgb(6, 6, 8)
local ISLAND_SMALL = 36
local function islandFrame()
	local o = overlay()
	if Island.Frame and Island.Frame.Parent then
		return Island.Frame
	end
	local frame = create("Frame", {
		Name = "Island",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -50),
		Size = UDim2.fromOffset(ISLAND_SMALL, ISLAND_SMALL),
		BackgroundColor3 = ISLAND_BG,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 45,
		Parent = o.Root,
	})
	local round = corner(UDim.new(0, ISLAND_SMALL / 2), frame)
	-- the island keeps its own black; Glass popups only makes it see-through (see applyGlass)
	Library._Island = frame
	frame.BackgroundTransparency = Settings.GlassPopups and 0.45 or 0
	stroke(frame, 0.92, 1, Color3.new(1, 1, 1))
	-- The icon is the star: a round badge on the left that grows with the island.
	local tile = create("Frame", { Name = "Tile", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = "AccentA", ZIndex = 46, Parent = frame })
	corner(UDim.new(1, 0), tile)
	local tileIcon = icon(tile, "bell", 13, Color3.new(1, 1, 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 47 })
	local title = text({ Parent = frame, Text = "", Font = "SemiBold", Size = 15, Color = Color3.new(1, 1, 1), Pos = UDim2.fromOffset(70, 12), Sz = UDim2.new(1, -88, 0, 19), Truncate = true, Z = 46 })
	local body = text({ Parent = frame, Text = "", Size = 13, Color = rgb(160, 162, 176), Wrap = true, Rich = true, YAlign = Enum.TextYAlignment.Top, Pos = UDim2.fromOffset(70, 33), Sz = UDim2.new(1, -88, 0, 40), Z = 46 })
	local hit = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 48, Parent = frame })
	hit.Activated:Connect(function()
		Island.Skip = true
	end)
	Island.Frame, Island.Corner, Island.Tile, Island.Icon, Island.Title, Island.Body = frame, round, tile, tileIcon, title, body
	return frame
end

local function islandShape(big, time)
	local size = big and 46 or 24
	tween(Island.Tile, { Size = UDim2.fromOffset(size, size), Position = UDim2.new(0, big and 14 or 6, 0.5, 0) }, time, Enum.EasingStyle.Back)
	tween(Island.Icon, { Size = UDim2.fromOffset(big and 24 or 13, big and 24 or 13) }, time, Enum.EasingStyle.Back)
end

local function runIsland()
	if Island.Busy then
		return
	end
	local opts = table.remove(Island.Queue, 1)
	if not opts then
		return
	end
	Island.Busy = true
	Island.Skip = false
	task.spawn(function()
		local frame = islandFrame()
		local kind = opts.Kind
		local accent = kind.Slot and Theme[kind.Slot] or Theme.AccentA
		Island.Tile.BackgroundColor3 = accent
		Island.Icon.ImageColor3 = onColor(accent)
		setIcon(Island.Icon, opts.Icon or kind.Icon)
		Island.Title.Text = opts.Title
		Island.Body.Text = opts.Content
		-- Size: icon on the left, title and text to the side of it.
		local width = math.min(overlaySize().X - 24, 380)
		local textW = width - 70 - 18
		local bodyH = opts.Content ~= "" and math.min(measure(opts.Content, 13, textW).Y + 2, 54) or 0
		local block = 19 + (bodyH > 0 and (3 + bodyH) or 0)
		local height = math.max(68, block + 26)
		local textTop = math.floor((height - block) / 2)
		Island.Title.Position = UDim2.fromOffset(70, textTop)
		Island.Body.Position = UDim2.fromOffset(70, textTop + 22)
		Island.Body.Size = UDim2.new(1, -88, 0, bodyH)
		-- Sit under the top bar when it's in its usual place.
		local top = Library.Mobile and 8 or 12
		for _, w in ipairs(Library.Windows) do
			local bar = w.WatermarkFrame
			if bar and bar.Visible and bar.Position.Y.Scale == 0 and bar.Position.Y.Offset < 60 and bar.Position.X.Scale == 0.5 then
				top = bar.Position.Y.Offset + 40
			end
		end
		Island.Title.TextTransparency = 1
		Island.Body.TextTransparency = 1
		if not frame.Visible then
			frame.Visible = true
			frame.Size = UDim2.fromOffset(ISLAND_SMALL, ISLAND_SMALL)
			frame.Position = UDim2.new(0.5, 0, 0, -44)
			tween(frame, { Position = UDim2.new(0.5, 0, 0, top) }, 0.35, Enum.EasingStyle.Back)
			task.wait(0.22)
		end
		tween(frame, { Size = UDim2.fromOffset(width, height) }, 0.5, Enum.EasingStyle.Back)
		tween(Island.Corner, { CornerRadius = UDim.new(0, math.min(height / 2, 34)) }, 0.5)
		islandShape(true, 0.5)
		task.wait(0.2)
		tween(Island.Title, { TextTransparency = 0 }, 0.2)
		tween(Island.Body, { TextTransparency = 0 }, 0.25)
		local hold = #Island.Queue > 0 and math.min(opts.Duration, 2.2) or opts.Duration
		local start = os.clock()
		while os.clock() - start < hold and not Island.Skip and not Library.Unloaded do
			task.wait(0.05)
		end
		tween(Island.Title, { TextTransparency = 1 }, 0.15)
		tween(Island.Body, { TextTransparency = 1 }, 0.15)
		task.wait(0.12)
		islandShape(false, 0.3)
		tween(Island.Corner, { CornerRadius = UDim.new(0, ISLAND_SMALL / 2) }, 0.3)
		if #Island.Queue > 0 then
			tween(frame, { Size = UDim2.fromOffset(120, ISLAND_SMALL) }, 0.3)
			task.wait(0.25)
		else
			tween(frame, { Size = UDim2.fromOffset(ISLAND_SMALL, ISLAND_SMALL) }, 0.35)
			task.wait(0.28)
			tween(frame, { Position = UDim2.new(0.5, 0, 0, -44) }, 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			task.wait(0.3)
			if #Island.Queue == 0 then
				frame.Visible = false
			end
		end
		Island.Busy = false
		runIsland()
	end)
end

function Library:Notify(opts, maybeText, maybeTime)
	if type(opts) ~= "table" then
		if type(maybeText) == "string" then
			opts = { Title = tostring(opts), Content = maybeText, Duration = maybeTime }
		else
			opts = { Title = Library.DefaultTitle or "Pepsi Hub", Content = tostring(opts), Duration = maybeText }
		end
	end
	local kindName = opts.Type or opts.Kind or "Info"
	local kind = NotifyTypes[kindName] or NotifyTypes.Info
	local data = {
		Title = tostring(opts.Title or Library.DefaultTitle or "Pepsi Hub"),
		Content = tostring(opts.Content or opts.Description or opts.Text or ""),
		Duration = math.max(1, (tonumber(opts.Duration or opts.Time) or 4) * (Settings.NotifyDuration or 1)),
		Icon = opts.Icon,
		Buttons = opts.Buttons or opts.Actions,
		Callback = opts.Callback,
		OnClose = opts.OnClose,
		Kind = kind,
	}
	local entry = { Title = data.Title, Content = data.Content, Type = kindName, Icon = data.Icon or kind.Icon, Time = os.time() }
	table.insert(Library.NotifyHistory, 1, entry)
	while #Library.NotifyHistory > 60 do
		table.remove(Library.NotifyHistory)
	end
	Library.NotifyAdded:Fire(entry)
	if not Settings.Notifications or Library.Unloaded or opts.Silent then
		return { Close = function() end }
	end
	sfx(kind.Sound)
	if Settings.NotifyStyle == "Island" and not data.Buttons then
		table.insert(Island.Queue, data)
		runIsland()
		return {
			Close = function()
				Island.Skip = true
			end,
		}
	end
	return showToast(data, kind)
end

function Library:ClearNotifications()
	for _, toast in ipairs(table.clone(Toasts.List)) do
		toast.Close()
	end
	table.clear(Island.Queue)
	Island.Skip = true
end

-- ======================================================================
-- Loader / splash screen
-- local load = UI:Loader({ Title = "Pepsi Hub", Subtitle = "Loading..." })
-- load:Step("Building the menu", 0.6) ... load:Done()
-- ======================================================================
function Library:Loader(opts)
	opts = opts or {}
	local o = overlay()
	local gui = create("Frame", { Name = "Loader", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 80, Parent = o.Root })
	local blur
	if opts.Blur ~= false then
		pcall(function()
			blur = Instance.new("BlurEffect")
			blur.Name = "PepsiUI_LoaderBlur"
			blur.Size = 0
			blur.Parent = Lighting
		end)
	end
	local card = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Library.Mobile and 300 or 360, 176),
		BackgroundColor3 = "Background",
		ClipsDescendants = true,
		ZIndex = 81,
		Parent = gui,
	})
	corner(18, card)
	stroke(card, 0.85)
	local cardScale = create("UIScale", { Scale = 0.85, Parent = card })
	local glowA = glowBlob(card, 260, "AccentA", 0.05)
	glowA.Position = UDim2.new(1, -30, 0, 10)
	local glowB = glowBlob(card, 240, "AccentB", 0.045)
	glowB.Position = UDim2.new(0, 20, 1, 0)
	-- Rising bubbles.
	local bubbles = {}
	for i = 1, 10 do
		local size = math.random(3, 8)
		local b = create("Frame", {
			Name = "Bubble",
			BackgroundColor3 = i % 2 == 0 and "AccentA" or "AccentB",
			BackgroundTransparency = 0.6,
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.new(math.random(), 0, 1, math.random(0, 160)),
			ZIndex = 82,
			Parent = card,
		})
		corner(UDim.new(1, 0), b)
		table.insert(bubbles, { Frame = b, Speed = math.random(25, 60), X = b.Position.X.Scale, Phase = math.random() * 6 })
	end
	local logoHolder = create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 24), Size = UDim2.fromOffset(46, 46), ZIndex = 83, Parent = card })
	if type(opts.Logo) == "function" then
		pcall(opts.Logo, logoHolder, 46)
	elseif opts.Logo == nil or opts.Logo == "Pepsi" then
		pepsiLogo(logoHolder, 46)
	else
		local tile = create("Frame", { BackgroundColor3 = "AccentA", Size = UDim2.fromScale(1, 1), ZIndex = 83, Parent = logoHolder })
		corner(14, tile)
		gradient(tile, 45)
		local id = opts.Logo and iconId(opts.Logo)
		if id then
			create("ImageLabel", { BackgroundTransparency = 1, Image = id, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 84, Parent = tile })
		else
			text({ Parent = tile, Text = tostring(opts.Title or "P"):sub(1, 1):upper(), Font = "Heavy", Size = 26, Color = "OnAccent", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Z = 84 })
		end
	end
	local logoScale = create("UIScale", { Parent = logoHolder })
	text({ Parent = card, Text = tostring(opts.Title or Library.DefaultTitle or "Pepsi Hub"), Font = "Bold", Size = 21, Pos = UDim2.fromOffset(82, 26), Sz = UDim2.new(1, -100, 0, 24), Truncate = true, Z = 83 })
	text({ Parent = card, Text = tostring(opts.Subtitle or "Getting things ready"), Size = 13, Color = "SubText", Pos = UDim2.fromOffset(82, 50), Sz = UDim2.new(1, -100, 0, 16), Truncate = true, Z = 83 })
	local status = text({ Parent = card, Text = "Starting...", Size = 13, Color = "SubText", Pos = UDim2.new(0, 24, 1, -58), Sz = UDim2.new(1, -96, 0, 16), Truncate = true, Z = 83 })
	local percent = text({ Parent = card, Text = "0%", Font = "Mono", Size = 12, Color = "Text", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, -24, 1, -58), Sz = UDim2.fromOffset(60, 16), Z = 83 })
	local track = create("Frame", { BackgroundColor3 = "Field", Position = UDim2.new(0, 24, 1, -34), Size = UDim2.new(1, -48, 0, 8), ZIndex = 83, Parent = card })
	corner(UDim.new(1, 0), track)
	stroke(track, 0.9)
	local fill = create("Frame", { BackgroundColor3 = "AccentA", Size = UDim2.fromScale(0, 1), ZIndex = 84, Parent = track })
	corner(UDim.new(1, 0), fill)
	gradient(fill)
	local shine = create("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), ZIndex = 85, Parent = fill })
	corner(UDim.new(1, 0), shine)
	local shineGradient = create("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Offset = Vector2.new(-1, 0),
		Parent = shine,
	})
	tween(shineGradient, { Offset = Vector2.new(1, 0) }, 1.2, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1)

	tween(gui, { BackgroundTransparency = 0.45 }, 0.4)
	tween(cardScale, { Scale = 1 }, 0.5, Enum.EasingStyle.Back)
	if blur then
		tween(blur, { Size = 14 }, 0.4)
	end
	sfx("Whoosh")
	local loader = { Progress = 0, Finished = false }
	local job = Ticker.Add(function(dt)
		if loader.Finished then
			return true
		end
		local t = os.clock()
		logoScale.Scale = 1 + math.sin(t * 3) * 0.035
		for _, b in ipairs(bubbles) do
			local y = b.Frame.Position.Y.Offset - b.Speed * dt
			if y < -180 then
				y = math.random(0, 30)
				b.X = math.random()
			end
			b.Frame.Position = UDim2.new(b.X + math.sin(t * 1.6 + b.Phase) * 0.02, 0, 1, y)
		end
	end)
	function loader:Step(label, progress)
		if self.Finished then
			return
		end
		if label then
			status.Text = tostring(label)
		end
		if progress then
			self.Progress = math.clamp(progress, 0, 1)
			tween(fill, { Size = UDim2.fromScale(self.Progress, 1) }, 0.45)
			percent.Text = math.floor(self.Progress * 100 + 0.5) .. "%"
			sfx("Slide", 0.8 + self.Progress * 0.6)
		end
	end
	function loader:Done(label)
		if self.Finished then
			return
		end
		self:Step(label or "Ready", 1)
		task.wait(0.35)
		self.Finished = true
		Ticker.Remove(job)
		sfx("Loaded")
		tween(cardScale, { Scale = 1.06 }, 0.35, Enum.EasingStyle.Quint)
		fadeItems(snapshot(card), true, 0.3)
		tween(gui, { BackgroundTransparency = 1 }, 0.35)
		if blur then
			tween(blur, { Size = 0 }, 0.35)
		end
		task.delay(0.4, function()
			gui:Destroy()
			if blur then
				blur:Destroy()
			end
		end)
	end
	loader.Destroy = loader.Done
	-- Steps that run by themselves.
	if opts.Steps and opts.Auto ~= false then
		task.spawn(function()
			local steps = opts.Steps
			local each = (tonumber(opts.Duration) or 2) / math.max(1, #steps)
			for i, s in ipairs(steps) do
				if loader.Finished then
					return
				end
				loader:Step(s, i / #steps * 0.95)
				task.wait(each)
			end
			if opts.AutoFinish ~= false then
				loader:Done()
			end
		end)
	end
	return loader
end
end
local Window, Tab, Section, HEADER_H, makeLogo
do

-- ======================================================================
-- Window
-- ======================================================================
Window = {}
Window.__index = Window
Tab = {}
Tab.__index = Tab
Section = {}
Section.__index = Section
Library.Window, Library.TabClass, Library.SectionClass = Window, Tab, Section

local BASE_W, BASE_H = 820, 540
local MOBILE_W, MOBILE_H = 680, 420
local MIN_W, MIN_H = 560, 360
local MAX_W, MAX_H = 1500, 960
local SIDEBAR_W, SIDEBAR_MIN = 214, 64
HEADER_H = 58

local function defaultLogo(parent, size, letter)
	local tile = create("Frame", { Name = "Logo", BackgroundColor3 = "AccentA", Size = UDim2.fromOffset(size, size), Parent = parent })
	corner(math.floor(size * 0.3), tile)
	gradient(tile, 45)
	text({
		Parent = tile,
		Text = tostring(letter or "P"):sub(1, 1):upper(),
		Font = "Heavy",
		Size = math.floor(size * 0.55),
		Color = "OnAccent",
		XAlign = Enum.TextXAlignment.Center,
		Sz = UDim2.fromScale(1, 1),
	})
	return tile
end

function makeLogo(parent, size, logo, title)
	if logo == nil or logo == "Pepsi" then
		return (pepsiLogo(parent, size))
	end
	if type(logo) == "function" then
		local ok, made = pcall(logo, parent, size)
		if ok and made then
			return made
		end
	elseif logo ~= nil and logo ~= false then
		local id = iconId(logo)
		if id then
			local image = create("ImageLabel", { Name = "Logo", BackgroundTransparency = 1, Image = id, Size = UDim2.fromOffset(size, size), Parent = parent })
			corner(math.floor(size * 0.3), image)
			return image
		end
	end
	return defaultLogo(parent, size, title)
end
Library.MakeLogo = makeLogo

local function iconButton(parent, name, glyph, size, onClick, opts)
	opts = opts or {}
	local b = create("TextButton", {
		Name = name,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = "Element",
		BackgroundTransparency = 0.45,
		LayoutOrder = opts.Order or 0,
		ZIndex = opts.Z or 4,
		Parent = parent,
	})
	corner(10, b)
	local s = stroke(b, 0.93)
	local img = icon(b, glyph, math.floor(size * 0.5), "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = (opts.Z or 4) + 1 })
	local scale = create("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		tween(b, { BackgroundColor3 = opts.Danger and Theme.Error or Theme.ElementHover, BackgroundTransparency = opts.Danger and 0.15 or 0.1 }, 0.15)
		tween(img, { ImageColor3 = opts.Danger and Color3.new(1, 1, 1) or Theme.Text }, 0.15)
		tween(s, { Transparency = 0.85 }, 0.15)
		sfx("Hover")
	end)
	b.MouseLeave:Connect(function()
		tween(b, { BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.45 }, 0.18)
		tween(img, { ImageColor3 = Theme.SubText }, 0.18)
		tween(s, { Transparency = 0.93 }, 0.18)
	end)
	b.MouseButton1Down:Connect(function()
		tween(scale, { Scale = 0.88 }, 0.08)
	end)
	b.MouseButton1Up:Connect(function()
		tween(scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
	end)
	b.MouseLeave:Connect(function()
		tween(scale, { Scale = 1 }, 0.2)
	end)
	b.Activated:Connect(function()
		sfx("Click")
		safeCall(onClick)
	end)
	painter(function()
		setProps(b, { BackgroundColor3 = Theme.Element })
		setProps(img, { ImageColor3 = Theme.SubText })
	end)
	if opts.Tooltip then
		attachTooltip(b, opts.Tooltip)
	end
	return b, img
end
Library._iconButton = iconButton

function Library:CreateWindow(opts)
	opts = opts or {}
	-- Running the script again replaces the old menu instead of stacking a second one.
	local env = (type(getgenv) == "function" and getgenv()) or _G
	if not opts.KeepOthers then
		pcall(function()
			local old = rawget(env, "__PepsiUI")
			if old and old ~= Library and type(old.Unload) == "function" and not old.Unloaded then
				old:Unload()
			end
		end)
	end
	pcall(function()
		env.__PepsiUI = Library
	end)
	-- The old menu is gone now. Anything of it still sitting in Lighting (a blur that never faded
	-- out because its script died) would blur the game for good, so it is removed here.
	if not opts.KeepOthers then
		pcall(function()
			for _, child in ipairs(Lighting:GetChildren()) do
				if child.Name == "PepsiUI_Blur" or child.Name == "PepsiUI_GlassFocus" then
					child:Destroy()
				end
			end
			local camera = workspace.CurrentCamera
			local pane = camera and camera:FindFirstChild("PepsiUI_Glass")
			if pane then
				pane:Destroy()
			end
		end)
	end

	Library:LoadSettings()
	local mobile = opts.Mobile
	if mobile == nil then
		mobile = Library.Mobile
	end
	Library.Mobile = mobile
	Library.DefaultTitle = opts.Title or "Pepsi Hub"
	local stateKey = mobile and "Mobile" or "PC"
	local state = Library.WindowState[stateKey]
	if type(state) ~= "table" then
		state = {}
		Library.WindowState[stateKey] = state
	end

	local baseW, baseH = mobile and MOBILE_W or BASE_W, mobile and MOBILE_H or BASE_H
	if opts.Size then
		baseW, baseH = opts.Size.X.Offset, opts.Size.Y.Offset
	end
	local self = setmetatable({
		Title = opts.Title or "Pepsi Hub",
		Subtitle = opts.Subtitle or "",
		Tabs = {},
		Entries = {},
		Elements = {},
		Open = true,
		Mobile = mobile,
		ToggleKey = toKey(state.ToggleKey) or opts.ToggleKey or Enum.KeyCode.RightControl,
		ConfigFolder = opts.ConfigFolder or (Library.Folder .. "/configs/" .. tostring(game.PlaceId)),
		RowHeight = mobile and 42 or 36,
		BaseW = baseW,
		BaseH = baseH,
		W = math.clamp(tonumber(state.W) or baseW, MIN_W, MAX_W),
		H = math.clamp(tonumber(state.H) or baseH, MIN_H, MAX_H),
		PosX = tonumber(state.X) or 0,
		PosY = tonumber(state.Y) or 0,
		UserScale = Settings.MenuScale or 1,
		TargetScale = 1,
		State = state,
		Opts = opts,
		Unread = 0,
	}, Window)
	self.CurX, self.CurY = self.PosX, self.PosY
	table.insert(Library.Windows, self)
	if opts.Accent then
		Theme.AccentA = fromHex(opts.Accent[1]) or Theme.AccentA
		Theme.AccentB = fromHex(opts.Accent[2]) or Theme.AccentB
		derive()
	end
	if opts.Theme and Settings.Theme == "Pepsi" then
		loadPreset(opts.Theme)
		derive()
	end
	preloadSounds()
	-- The Pepsi Hub loader may still be playing its music: fade it out now that the hub is here.
	pcall(function()
		local env = getgenv and getgenv()
		local music = env and env.PepsiHubLoaderMusic
		if typeof(music) == "Instance" and music:IsA("Sound") then
			env.PepsiHubLoaderMusic = nil
			TweenService:Create(music, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
			task.delay(1.3, function()
				pcall(music.Destroy, music)
			end)
		end
	end)

	local gui = newScreen("PepsiUI", 200)
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	self.Gui = gui

	local holder = create("Frame", {
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY),
		Size = UDim2.fromOffset(self.W, self.H),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	self.Holder = holder
	self.Scale = create("UIScale", { Scale = 1, Parent = holder })
	self.Shadows = {}
	-- The window's shadow is two separate things, so each can be switched off on its own:
	-- 1. the soft fade AROUND the window: rings (outlines only, nothing behind the window itself)
	local SHADOW = { { 12, 0.94 }, { 5, 0.9 } } -- ring width, transparency
	self.ShadowSpec = SHADOW
	for i, layer in ipairs(SHADOW) do
		local ring = create("Frame", {
			Name = "Shadow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = holder,
		})
		corner(16, ring)
		Library._shadow(ring)
		self.Shadows[i] = stroke(ring, layer[2], layer[1], Color3.new(0, 0, 0))
	end
	-- 2. the dark shade BEHIND the window, the size of the window: it only shows through a see-through
	--    window (Glass, Transparency) and makes it darker
	local shade = create("Frame", {
		Name = "ShadowBack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.85,
		Parent = holder,
	})
	corner(16, shade)
	Library._shadow(shade, "NoBackShadow")

	local main = create("Frame", {
		Name = "Main",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = "Background",
		ClipsDescendants = true,
		Parent = holder,
	})
	glass(main, 0.02)
	corner(16, main)
	self.MainStroke = stroke(main, 0.86)
	self.Main = main

	-- Background: two soft accent glows, rising bubbles and a glow that follows the mouse.
	local decor = create("Frame", { Name = "Decor", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = main })
	self.Decor = decor
	self.Glows = {}
	self:BuildFizz()
	self:BuildSnow()
	if not mobile then
		self:BuildCursorGlow()
	end

	-- ---------------- navigation ----------------
	-- "Top": a title row with the tabs across the top (default).
	-- "Sidebar": the classic list of tabs on the left. Switch any time in Settings.
	self.Nav = (opts.Navigation or Settings.Navigation) == "Sidebar" and "Sidebar" or "Top"
	self.TitleH = mobile and 44 or 48
	self.TabsH = mobile and 44 or 40
	self.TopEntries = {}

	-- ---------------- sidebar ----------------
	local collapsed = Settings.Collapsed
	if collapsed == nil then
		collapsed = mobile
	end
	if opts.Collapsed ~= nil and Settings.Collapsed == nil then
		collapsed = opts.Collapsed
	end
	self.Collapsed = collapsed
	local sideW = collapsed and SIDEBAR_MIN or SIDEBAR_W
	local sidebar = create("Frame", {
		Name = "Sidebar",
		Size = UDim2.new(0, sideW, 1, 0),
		BackgroundColor3 = "Sidebar",
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = main,
	})
	-- No fill of its own: a square panel would poke out of the window's rounded corners.
	sidebar.BackgroundTransparency = 1
	unbind(sidebar, "BackgroundColor3")
	self.Sidebar = sidebar
	create("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = "Stroke",
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = sidebar,
	})

	local brand = create("Frame", { Name = "Brand", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), ZIndex = 3, Parent = sidebar })
	self.Brand = brand
	local logoHolder = create("Frame", { Name = "LogoHolder", BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 15), Size = UDim2.fromOffset(34, 34), ZIndex = 3, Parent = brand })
	makeLogo(logoHolder, 34, opts.Logo, self.Title)
	local logoScale = create("UIScale", { Parent = logoHolder })
	self.LogoScale = logoScale
	local brandTitle = text({ Parent = brand, Text = self.Title, Font = "Bold", Size = 17, Pos = UDim2.fromOffset(58, 14), Sz = UDim2.new(1, -66, 0, 19), Truncate = true, Z = 3 })
	local brandSub = text({ Parent = brand, Text = self.Subtitle, Color = "SubText", Size = 12, Pos = UDim2.fromOffset(58, 34), Sz = UDim2.new(1, -66, 0, 15), Truncate = true, Z = 3 })
	self.TitleLabel, self.SubtitleLabel = brandTitle, brandSub
	-- Optional chip after the name ("Free", "Premium", "v2"...).
	if opts.Badge then
		local chip = create("TextLabel", {
			Name = "Chip",
			BackgroundColor3 = "Element",
			BackgroundTransparency = 0.35,
			FontFace = "SemiBold",
			Text = tostring(opts.Badge),
			TextColor3 = "Text",
			TextSize = 10,
			Size = UDim2.fromOffset(0, 17),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 4,
			Parent = brand,
		})
		corner(UDim.new(1, 0), chip)
		stroke(chip, 0.82)
		padding(chip, 0, 7, 0, 7)
		self.BrandChip = chip
		self:_placeBrandChip()
	end

	-- Search (opens the command palette).
	local search = create("TextButton", {
		Name = "Search",
		AutoButtonColor = false,
		Text = "",
		Position = UDim2.fromOffset(12, 68),
		Size = collapsed and UDim2.fromOffset(40, 34) or UDim2.new(1, -24, 0, 34),
		BackgroundColor3 = "Field",
		BackgroundTransparency = 0.25,
		ZIndex = 3,
		Parent = sidebar,
	})
	corner(10, search)
	local searchStroke = stroke(search, 0.92)
	icon(search, "search", 15, "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), ZIndex = 4 })
	local searchLabel = text({ Parent = search, Text = "Search", Color = "Dim", Size = 13, Pos = UDim2.fromOffset(36, 0), Sz = UDim2.new(1, -90, 1, 0), Z = 4 })
	local hint
	if not mobile then
		hint = text({ Parent = search, Text = "Ctrl K", Font = "Mono", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Center, Anchor = Vector2.new(1, 0.5), Pos = UDim2.new(1, -7, 0.5, 0), Sz = UDim2.fromOffset(42, 18), Z = 4 })
		create("Frame", { BackgroundColor3 = "Element", BackgroundTransparency = 0.2, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = hint })
		corner(5, hint:FindFirstChildOfClass("Frame"))
	end
	search.MouseEnter:Connect(function()
		tween(searchStroke, { Transparency = 0.7 }, 0.15)
		tween(searchLabel, { TextColor3 = Theme.SubText }, 0.15)
	end)
	search.MouseLeave:Connect(function()
		tween(searchStroke, { Transparency = 0.92 }, 0.15)
		tween(searchLabel, { TextColor3 = Theme.Dim }, 0.15)
	end)
	search.Activated:Connect(function()
		sfx("Click")
		self:OpenSearch()
	end)
	self.SearchButton, self.SearchLabel, self.SearchHint = search, searchLabel, hint

	local tabScroll = create("ScrollingFrame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(0, 112),
		Size = UDim2.new(1, 0, 1, -112 - 70),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 3,
		Parent = sidebar,
	})
	local tabHighlight = create("Frame", {
		Name = "Highlight",
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 0, 38),
		BackgroundColor3 = "Element",
		BackgroundTransparency = 0.15,
		Visible = false,
		ZIndex = 3,
		Parent = tabScroll,
	})
	corner(10, tabHighlight)
	stroke(tabHighlight, 0.9)
	local highlightBar = create("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(3, 18),
		BackgroundColor3 = "AccentA",
		ZIndex = 4,
		Parent = tabHighlight,
	})
	corner(UDim.new(1, 0), highlightBar)
	gradient(highlightBar, 90)
	local tabItems = create("Frame", { Name = "Items", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4, Parent = tabScroll })
	padding(tabItems, 2, 10, 8, 10)
	list(tabItems, 4)
	self.TabScroll, self.TabItems, self.TabHighlight, self.HighlightBar = tabScroll, tabItems, tabHighlight, highlightBar

	-- Footer: you.
	local footer = create("TextButton", {
		Name = "Footer",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 50),
		BackgroundColor3 = "Element",
		BackgroundTransparency = 0.4,
		ZIndex = 3,
		Parent = sidebar,
	})
	corner(12, footer)
	stroke(footer, 0.94)
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		BackgroundColor3 = "Field",
		Position = collapsed and UDim2.new(0.5, -17, 0, 8) or UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(34, 34),
		Image = "",
		ZIndex = 4,
		Parent = footer,
	})
	corner(UDim.new(1, 0), avatar)
	local online = create("Frame", { Name = "Online", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = "Success", ZIndex = 5, Parent = avatar })
	corner(UDim.new(1, 0), online)
	stroke(online, 0, 2, "Sidebar")
	task.spawn(function()
		pcall(function()
			avatar.Image = Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
	end)
	local footerName = text({ Parent = footer, Text = LocalPlayer.DisplayName, Font = "SemiBold", Size = 14, Pos = UDim2.fromOffset(50, 9), Sz = UDim2.new(1, -58, 0, 17), Truncate = true, Z = 4 })
	local footerSub = text({ Parent = footer, Plain = true, Text = "@" .. LocalPlayer.Name, Color = "SubText", Size = 12, Pos = UDim2.fromOffset(50, 26), Sz = UDim2.new(1, -58, 0, 15), Truncate = true, Z = 4 })
	footer.Activated:Connect(function()
		if self.SettingsTab then
			sfx("Click")
			self:SelectTab(self.SettingsTab)
		end
	end)
	attachTooltip(footer, function()
		return self.SettingsTab and "Open settings" or nil
	end)
	self.Footer, self.Avatar = footer, avatar
	self.CollapseLabels = { brandTitle, brandSub, searchLabel, footerName, footerSub, self.BrandChip }
	if hint then
		table.insert(self.CollapseLabels, hint)
	end

	-- ---------------- top navigation ----------------
	-- One slim row (logo, name, game, window buttons) with the tabs under it.
	local topNav = create("Frame", {
		Name = "TopNav",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, self.TitleH + self.TabsH),
		ZIndex = 2,
		Parent = main,
	})
	self.TopNav = topNav

	-- Title row: name, game and an optional chip, with the window buttons on the right.
	local titleRow = create("Frame", {
		Name = "TitleRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, self.TitleH),
		ZIndex = 3,
		Parent = topNav,
	})
	self.TitleRow = titleRow
	local miniSize = mobile and 26 or 28
	local miniLogo = create("Frame", { Name = "MiniLogo", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(miniSize, miniSize), ZIndex = 3, Parent = titleRow })
	makeLogo(miniLogo, miniSize, opts.Logo, self.Title)
	local titleX = 16 + miniSize + 10
	local titleGroup = create("Frame", {
		Name = "Title",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, titleX, 0.5, 0),
		Size = UDim2.new(1, -titleX - (mobile and 176 or 236), 0, 24),
		ZIndex = 3,
		Parent = titleRow,
	})
	list(titleGroup, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local topTitle = text({ Parent = titleGroup, Text = self.Title, Font = "Bold", Size = 15, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 20), Order = 1, Z = 3 })
	local topSub = text({ Parent = titleGroup, Text = self.Subtitle, Color = "SubText", Size = 14, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 20), Order = 2, Z = 3 })
	if opts.Badge then
		local chip = create("TextLabel", {
			Name = "Chip",
			BackgroundColor3 = "Element",
			BackgroundTransparency = 0.35,
			FontFace = "SemiBold",
			Text = tostring(opts.Badge),
			TextColor3 = "Text",
			TextSize = 11,
			Size = UDim2.fromOffset(0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 3,
			ZIndex = 3,
			Parent = titleGroup,
		})
		corner(UDim.new(1, 0), chip)
		stroke(chip, 0.82)
		padding(chip, 0, 9, 0, 9)
	end
	self.TitleGroup, self.TopTitle, self.TopSubtitle = titleGroup, topTitle, topSub

	-- Tabs across the top, with a highlight that slides to the picked one.
	local tabRow = create("ScrollingFrame", {
		Name = "TopTabs",
		Position = UDim2.fromOffset(0, self.TitleH),
		Size = UDim2.new(1, 0, 0, self.TabsH),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ZIndex = 3,
		Parent = topNav,
	})
	local topHighlight = create("Frame", {
		Name = "Highlight",
		BackgroundColor3 = "Element",
		BackgroundTransparency = 0.3,
		Position = UDim2.fromOffset(14, (self.TabsH - 30) / 2),
		Size = UDim2.fromOffset(80, 30),
		Visible = false,
		ZIndex = 3,
		Parent = tabRow,
	})
	corner(10, topHighlight)
	stroke(topHighlight, 0.82)
	local topLine = create("Frame", { Name = "Line", BackgroundColor3 = "AccentA", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.42, 0, 0, 2), ZIndex = 4, Parent = topHighlight })
	corner(UDim.new(1, 0), topLine)
	gradient(topLine)
	local topItems = create("Frame", { Name = "Items", BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4, Parent = tabRow })
	padding(topItems, 0, 14, 0, 14)
	list(topItems, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.TopTabs, self.TopItems, self.TopHighlight = tabRow, topItems, topHighlight
	local navLine = create("Frame", {
		Name = "NavLine",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, 0),
		Size = UDim2.new(1, -32, 0, 1),
		BackgroundColor3 = "Stroke",
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = topNav,
	})
	self.NavLine = navLine

	-- ---------------- content ----------------
	local content = create("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(sideW, 0),
		Size = UDim2.new(1, -sideW, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = main,
	})
	self.Content = content

	local header = create("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HEADER_H), ZIndex = 3, Parent = content })
	self.Header = header
	local crumbs = create("Frame", { Name = "Crumbs", BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 11), Size = UDim2.new(1, -310, 0, 24), ZIndex = 3, Parent = header })
	list(crumbs, 7, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local crumbIcon = icon(crumbs, "layout-grid", 18, "AccentA", { LayoutOrder = 1, ZIndex = 3 })
	local crumbIconGradient = create("UIGradient", { Rotation = 45, Parent = crumbIcon })
	Gradients[crumbIconGradient] = { "AccentA", "AccentB" }
	crumbIconGradient.Color = accentSequence()
	crumbIcon.ImageColor3 = Color3.new(1, 1, 1)
	unbind(crumbIcon, "ImageColor3")
	local crumbTitle = text({ Parent = crumbs, Text = "", Font = "Bold", Size = 19, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 24), Order = 2, Z = 3 })
	local crumbSep = icon(crumbs, "chevron-right", 14, "Dim", { LayoutOrder = 3, ZIndex = 3, Visible = false })
	local crumbSub = text({ Parent = crumbs, Text = "", Font = "SemiBold", Size = 15, Color = "SubText", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 24), Order = 4, Z = 3 })
	local pageDesc = text({ Parent = header, Text = "", Color = "SubText", Size = 12, Pos = UDim2.fromOffset(20, 36), Sz = UDim2.new(1, -310, 0, 15), Truncate = true, Z = 3 })
	self.CrumbIcon, self.CrumbTitle, self.CrumbSep, self.CrumbSub, self.PageDesc = crumbIcon, crumbTitle, crumbSep, crumbSub, pageDesc

	local hairline = create("Frame", {
		Name = "Hairline",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, 0),
		Size = UDim2.new(1, -32, 0, 1),
		BackgroundColor3 = "AccentA",
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	})
	local hairGradient = gradient(hairline)
	hairGradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.45), NumberSequenceKeypoint.new(0.75, 0.45), NumberSequenceKeypoint.new(1, 1) })
	self.Hairline = hairline
	local buttons = create("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 13),
		Size = UDim2.fromOffset(300, 32),
		ZIndex = 3,
		Parent = header,
	})
	list(buttons, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.HeaderButtons = buttons
	local bsize = mobile and 32 or 30
	self.TopSearch = iconButton(buttons, "Search", "search", bsize, function()
		self:OpenSearch()
	end, { Order = 0, Tooltip = mobile and "Search" or "Search (Ctrl+K)" })
	self.GamesButton = iconButton(buttons, "Games", "gamepad-2", bsize, function()
		self:OpenGames()
	end, { Order = 1, Tooltip = "Supported games" })
	-- The picked language, next to Supported Games. Same button as the others, with letters in it.
	local langButton, langIcon = iconButton(buttons, "Language", "globe", bsize, function()
		self:OpenLanguages()
	end, { Order = 2, Tooltip = "Language" })
	langIcon.Visible = false
	self.LangLabel = text({ Parent = langButton, Text = Library._L.Code:sub(1, 2):upper(), Font = "Bold", Size = 12, Color = "SubText", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Z = 5, Plain = true })
	local bell = iconButton(buttons, "Bell", "bell", bsize, function()
		self:ToggleHistory()
	end, { Order = 3, Tooltip = "Notifications" })
	local badge = create("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = "Error",
		Text = "",
		FontFace = "Bold",
		TextSize = 10,
		TextColor3 = Color3.new(1, 1, 1),
		Visible = false,
		ZIndex = 8,
		Parent = bell,
	})
	corner(UDim.new(1, 0), badge)
	self.Bell, self.BellBadge = bell, badge
	self.CollapseButton, self.CollapseIcon = iconButton(buttons, "Collapse", collapsed and "panel-left-open" or "panel-left-close", bsize, function()
		Library:SetSetting("Collapsed", not self.Collapsed)
	end, { Order = 4, Tooltip = "Collapse sidebar" })
	iconButton(buttons, "Minimize", "minus", bsize, function()
		self:SetOpen(false)
	end, { Order = 5, Tooltip = mobile and "Hide (tap the floating button to open)" or ("Hide (" .. keyName(self.ToggleKey) .. ")") })
	if not mobile then
		self.MaxButton, self.MaxIcon = iconButton(buttons, "Maximize", "maximize-2", bsize, function()
			self:SetMaximized(not self.Maximized)
		end, { Order = 6, Tooltip = "Maximize" })
	end
	iconButton(buttons, "Close", "x", bsize, function()
		self:Confirm("Close " .. self.Title .. "?", "This unloads the script and turns every feature off.", function()
			Library:Unload()
		end, { Icon = "power", Yes = "Close" })
	end, { Order = 7, Danger = true, Tooltip = "Close and unload" })

	-- Sub page pills.
	local subBar = create("Frame", {
		Name = "SubTabs",
		Position = UDim2.fromOffset(16, HEADER_H),
		Size = UDim2.new(1, -32, 0, 34),
		BackgroundColor3 = "Field",
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 3,
		Parent = content,
	})
	corner(11, subBar)
	stroke(subBar, 0.94)
	local subHighlight = create("Frame", {
		Name = "Highlight",
		BackgroundColor3 = "Element",
		Size = UDim2.fromOffset(80, 26),
		Position = UDim2.fromOffset(4, 4),
		ZIndex = 3,
		Parent = subBar,
	})
	corner(8, subHighlight)
	stroke(subHighlight, 0.88)
	local subLine = create("Frame", { Name = "Line", BackgroundColor3 = "AccentA", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.5, 0, 0, 2), ZIndex = 4, Parent = subHighlight })
	corner(UDim.new(1, 0), subLine)
	gradient(subLine)
	local subPills = create("Frame", { Name = "Pills", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = subBar })
	padding(subPills, 4, 4, 4, 4)
	list(subPills, 4, Enum.FillDirection.Horizontal)
	self.SubBar, self.SubPills, self.SubHighlight = subBar, subPills, subHighlight

	local pages = create("Frame", {
		Name = "Pages",
		Position = UDim2.fromOffset(0, HEADER_H),
		Size = UDim2.new(1, 0, 1, -HEADER_H),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = content,
	})
	self.Pages = pages

	-- Overlays inside the window: dialogs, search, notification history.
	local modal = create("TextButton", {
		Name = "Modal",
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 50,
		Parent = main,
	})
	corner(16, modal) -- the dim layer follows the window's rounded corners
	self.Modal = modal
	modal.Activated:Connect(function()
		if self.ModalDismiss then
			self:CloseModal()
		end
	end)

	-- Resize grip.
	local grip = create("TextButton", {
		Name = "Resize",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -2, 1, -2),
		Size = UDim2.fromOffset(mobile and 30 or 20, mobile and 30 or 20),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = main,
	})
	local dots = {}
	for i, p in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 0 }, { 0, 2 }, { 2, 1 }, { 1, 2 }, { 2, 2 } }) do
		if p[1] + p[2] >= 2 then
			local d = create("Frame", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -4 - (2 - p[1]) * 4, 1, -4 - (2 - p[2]) * 4),
				Size = UDim2.fromOffset(2, 2),
				BackgroundColor3 = "Dim",
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
				ZIndex = 41,
				Parent = grip,
			})
			table.insert(dots, d)
		end
	end
	grip.MouseEnter:Connect(function()
		for _, d in ipairs(dots) do
			tween(d, { BackgroundColor3 = Theme.AccentA, BackgroundTransparency = 0 }, 0.15)
		end
	end)
	grip.MouseLeave:Connect(function()
		for _, d in ipairs(dots) do
			tween(d, { BackgroundColor3 = Theme.Dim, BackgroundTransparency = 0.3 }, 0.2)
		end
	end)
	self.Grip = grip
	self:_bindResize(grip)
	self:_bindDrag(header)
	self:_bindDrag(brand)
	self:_bindDrag(titleRow)

	-- Keyboard: menu key, Ctrl+K search, Escape closes popups.
	connect(UserInputService.InputBegan, function(input, processed)
		if Library.Unloaded then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			if Context.Menu then
				Library:CloseContextMenu()
			elseif self.ModalKind then
				self:CloseModal()
			end
			return
		end
		if processed then
			return
		end
		if input.KeyCode == self.ToggleKey and input.KeyCode ~= Enum.KeyCode.Unknown then
			self:Toggle()
		elseif input.KeyCode == Enum.KeyCode.K and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
			if not self.Open then
				self:SetOpen(true)
			end
			self:OpenSearch()
		end
	end)

	Library.NotifyAdded:Connect(function()
		self:_onNotify()
	end)
	Library.SettingChanged:Connect(function(key, value)
		self:_onSetting(key, value)
	end)

	self:BuildToggleButton(opts)
	if opts.Watermark ~= false and Settings.Watermark then
		self:Watermark(opts.WatermarkText)
	end
	if Settings.KeybindList and not mobile then
		self:KeybindList(true)
	end
	self:FitToScreen(true)
	connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
		self:FitToScreen()
	end)
	connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:FitToScreen()
	end)
	self:SetSidebar(collapsed, true)
	self:SetNavigation(self.Nav, true)

	-- Open animation.
	self.Open = false
	self.Holder.Visible = false
	if not opts.StartHidden then
		task.defer(function()
			self:SetOpen(true)
		end)
	end
	-- First time only: show where the open button is and how to use it.
	task.delay(opts.StartHidden and 4 or 1.6, function()
		self:_firstRunHint()
	end)
	return self
end

-- ======================================================================
-- Layout and size
-- ======================================================================
function Window:_screen()
	local size = self.Gui and self.Gui.AbsoluteSize
	if not size or size.X < 10 then
		return viewportSize()
	end
	return size
end

-- How many screen pixels one layout pixel takes right now.
function Window:Ratio()
	local abs = self.Holder.AbsoluteSize.X
	if abs > 1 and self.W > 0 then
		return abs / self.W
	end
	return math.max(0.05, self.Scale.Scale)
end

function Window:FitToScreen(instant)
	local screen = self:_screen()
	local mx = self.Maximized and 0.985 or (self.Mobile and 0.95 or 0.92)
	local my = self.Maximized and 0.97 or (self.Mobile and 0.92 or 0.88)
	local fit = math.min(screen.X * mx / self.W, screen.Y * my / self.H)
	local base = self.Mobile and fit or math.clamp(screen.Y / 1080, 1, 2)
	local target = math.clamp(math.min(base * (self.UserScale or 1), fit), 0.3, 2.5)
	self.TargetScale = target
	if self.Open then
		if instant then
			self.Scale.Scale = target
		else
			tween(self.Scale, { Scale = target }, 0.3)
		end
	end
	self:_setPos(self.PosX, self.PosY, true)
	self:_updateWatermark()
end

function Window:SetScale(multiplier)
	self.UserScale = math.clamp(tonumber(multiplier) or 1, 0.5, 1.6)
	self:FitToScreen()
end

function Window:SetSize(w, h, keepScale)
	self.W = math.clamp(math.floor(w), MIN_W, MAX_W)
	self.H = math.clamp(math.floor(h), MIN_H, MAX_H)
	self.Holder.Size = UDim2.fromOffset(self.W, self.H)
	if not keepScale then
		self:FitToScreen()
	end
	self:RelayoutColumns()
end

function Window:_clamp(x, y)
	local screen = self:_screen()
	local s = self.TargetScale or 1
	local vw, vh = self.W * s, self.H * s
	local minX, maxX = -screen.X / 2 - vw / 2 + 120, screen.X / 2 + vw / 2 - 120
	local minY, maxY = vh / 2 - screen.Y / 2, screen.Y / 2 - 50 + vh / 2
	if minY > maxY then
		minY, maxY = maxY, minY
	end
	return math.clamp(x, minX, math.max(minX, maxX)), math.clamp(y, minY, maxY)
end

function Window:_setPos(x, y, instant)
	x, y = self:_clamp(x, y)
	self.PosX, self.PosY = x, y
	if instant or not Settings.SmoothDrag or not Settings.Animations then
		self.CurX, self.CurY = x, y
		if not self.Animating then
			self.Holder.Position = UDim2.new(0.5, x, 0.5, y)
		end
		return
	end
	if not self.PosJob then
		self.PosJob = Ticker.Add(function(dt)
			self.CurX = approach(self.CurX, self.PosX, dt, 26)
			self.CurY = approach(self.CurY, self.PosY, dt, 26)
			if math.abs(self.CurX - self.PosX) < 0.3 and math.abs(self.CurY - self.PosY) < 0.3 then
				self.CurX, self.CurY = self.PosX, self.PosY
			end
			if not self.Animating then
				self.Holder.Position = UDim2.new(0.5, self.CurX, 0.5, self.CurY)
			end
			if self.CurX == self.PosX and self.CurY == self.PosY then
				self.PosJob = nil
				return true
			end
		end)
	end
end

function Window:_lift(on)
	tween(self.Scale, { Scale = self.TargetScale * (on and 1.012 or 1) }, on and 0.18 or 0.3, on and Enum.EasingStyle.Quint or Enum.EasingStyle.Back)
	for i, shadow in ipairs(self.Shadows) do
		local spec = self.ShadowSpec[i]
		tween(shadow, { Transparency = spec[2] - (on and 0.02 or 0), Thickness = spec[1] + (on and 5 or 0) }, 0.22)
	end
	tween(self.MainStroke, { Transparency = on and 0.75 or 0.86 }, 0.2)
end

function Window:_bindDrag(handle)
	handle.InputBegan:Connect(function(input)
		if not isPress(input) or self.Maximized or Drag.Active then
			return
		end
		local start = input.Position
		local startX, startY = self.PosX, self.PosY
		local moved = false
		startDrag(input, function(move)
			local delta = move.Position - start
			if not moved then
				if delta.Magnitude < 4 then
					return
				end
				moved = true
				self:_lift(true)
			end
			self:_setPos(startX + delta.X, startY + delta.Y)
		end, function()
			if moved then
				self:_lift(false)
				self:SaveState()
				self:_updateWatermark()
			end
		end)
	end)
end

function Window:_bindResize(grip)
	grip.InputBegan:Connect(function(input)
		if not isPress(input) or Drag.Active then
			return
		end
		if self.Maximized then
			self.Maximized = false
			self:_updateMaxIcon()
		end
		local start = input.Position
		local w0, h0 = self.W, self.H
		local x0, y0 = self.PosX, self.PosY
		local s = self.TargetScale
		local screen = self:_screen()
		local maxW = math.min(MAX_W, screen.X * 0.98 / s)
		local maxH = math.min(MAX_H, screen.Y * 0.96 / s)
		startDrag(input, function(move)
			local d = (move.Position - start) / s
			local w = math.clamp(w0 + d.X, MIN_W, math.max(MIN_W, maxW))
			local h = math.clamp(h0 + d.Y, MIN_H, math.max(MIN_H, maxH))
			self.W, self.H = math.floor(w), math.floor(h)
			self.Holder.Size = UDim2.fromOffset(self.W, self.H)
			self:_setPos(x0 + (self.W - w0) * s / 2, y0 + (self.H - h0) * s / 2, true)
			self:RelayoutColumns()
		end, function()
			self:FitToScreen()
			self:SaveState()
		end)
	end)
end

function Window:_updateMaxIcon()
	if self.MaxIcon then
		setIcon(self.MaxIcon, self.Maximized and "minimize-2" or "maximize-2")
	end
end

function Window:SetMaximized(on)
	if on == (self.Maximized == true) then
		return
	end
	if on then
		self.Restore = { W = self.W, H = self.H, X = self.PosX, Y = self.PosY }
		local screen = self:_screen()
		local s = self.TargetScale
		self.Maximized = true
		self:SetSize(screen.X * 0.97 / s, screen.Y * 0.95 / s, true)
		self:_setPos(0, 0)
	else
		self.Maximized = false
		local r = self.Restore or { W = self.BaseW, H = self.BaseH, X = 0, Y = 0 }
		self:SetSize(r.W, r.H, true)
		self:_setPos(r.X, r.Y)
	end
	self:FitToScreen()
	self:_updateMaxIcon()
	self:SaveState()
end

function Window:SaveState()
	local state = self.State
	state.W, state.H = self.Maximized and (self.Restore and self.Restore.W) or self.W, self.Maximized and (self.Restore and self.Restore.H) or self.H
	state.X, state.Y = math.floor(self.PosX), math.floor(self.PosY)
	state.ToggleKey = self.ToggleKey and self.ToggleKey.Name or nil
	state.Tab = self.CurrentTab and self.CurrentTab.Name or state.Tab
	queueSave()
end

-- Two columns when there's room, one on narrow windows.
function Window:RelayoutColumns()
	local width = self.W - (self.Nav == "Sidebar" and (self.Collapsed and SIDEBAR_MIN or SIDEBAR_W) or 0)
	local two = width >= 540
	if two == self.TwoColumns then
		return
	end
	self.TwoColumns = two
	for _, tab in ipairs(self.Tabs) do
		for _, page in ipairs(tab.Pages) do
			page.Left.Size = two and UDim2.new(0.5, -6, 0, 0) or UDim2.new(1, 0, 0, 0)
			page.Right.Visible = two
			for _, section in ipairs(page.Sections) do
				if section.Side ~= "Full" then
					section.Frame.Parent = (two and section.Side == "Right") and page.Right or page.Left
				end
			end
		end
	end
end

function Window:SetSidebar(collapsed, instant)
	self.Collapsed = collapsed
	local width = collapsed and SIDEBAR_MIN or SIDEBAR_W
	local t = instant and 0 or 0.4
	tween(self.Sidebar, { Size = UDim2.new(0, width, 1, 0) }, t)
	self:_layoutContent(instant)
	for _, label in ipairs(self.CollapseLabels) do
		if collapsed then
			label.Visible = false
		else
			task.delay(instant and 0 or 0.18, function()
				if not self.Collapsed then
					label.Visible = true
				end
			end)
		end
	end
	tween(self.SearchButton, { Size = collapsed and UDim2.fromOffset(40, 34) or UDim2.new(1, -24, 0, 34) }, t)
	tween(self.Avatar, { Position = collapsed and UDim2.new(0.5, -17, 0, 8) or UDim2.fromOffset(8, 8) }, t)
	for _, entry in ipairs(self.Entries) do
		if entry.SetCollapsed then
			entry:SetCollapsed(collapsed, instant)
		end
	end
	if self.CollapseIcon then
		setIcon(self.CollapseIcon, collapsed and "panel-left-open" or "panel-left-close")
	end
	self.TwoColumns = nil
	self:RelayoutColumns()
	task.delay(instant and 0 or 0.05, function()
		self:_moveTabHighlight(true)
	end)
end

-- Where the pages sit depends on the navigation style.
function Window:_layoutContent(instant)
	local t = instant and 0 or 0.38
	if self.Nav == "Top" then
		local h = self.TitleH + self.TabsH
		tween(self.Content, { Position = UDim2.fromOffset(0, h), Size = UDim2.new(1, 0, 1, -h) }, t)
	else
		local w = self.Collapsed and SIDEBAR_MIN or SIDEBAR_W
		tween(self.Content, { Position = UDim2.fromOffset(w, 0), Size = UDim2.new(1, -w, 1, 0) }, t)
	end
end

-- "Top" or "Sidebar". Switches live.
function Window:SetNavigation(mode, instant)
	self.Nav = mode == "Sidebar" and "Sidebar" or "Top"
	local top = self.Nav == "Top"
	self.TopNav.Visible = top
	self.Sidebar.Visible = not top
	self.Header.Visible = not top
	local buttons = self.HeaderButtons
	if top then
		buttons.Parent = self.TitleRow
		buttons.AnchorPoint = Vector2.new(1, 0.5)
		buttons.Position = UDim2.new(1, -14, 0.5, 0)
	else
		buttons.Parent = self.Header
		buttons.AnchorPoint = Vector2.new(1, 0)
		buttons.Position = UDim2.new(1, -14, 0, 13)
	end
	self.TopSearch.Visible = top
	self.CollapseButton.Visible = not top
	self:_layoutContent(true)
	self.TwoColumns = nil
	self:RelayoutColumns()
	if self.CurrentTab then
		self:SelectTab(self.CurrentTab, self.CurrentTab.LastPage, true)
	end
	task.defer(function()
		self:_moveTabHighlight(true)
		self:_moveTopHighlight(true)
	end)
end

-- A one time hint so new users know how to open and close the menu.
function Window:_firstRunHint()
	if Settings.Onboarded or Library.Unloaded then
		return
	end
	-- the language question comes first
	if self.ModalKind == "Languages" then
		task.delay(2, function()
			self:_firstRunHint()
		end)
		return
	end
	local button = self.ToggleButton and self.ToggleButton.Button
	local message = self.Mobile and "This is your Pepsi Hub button. Tap it to hide or show the menu, drag it to move it."
		or ("Press " .. keyName(self.ToggleKey) .. " or click this button to hide and show the menu. Ctrl+K searches everything.")
	if button and button.Visible then
		Library:ShowTooltip(message, button)
	else
		Library:Notify({ Title = "Tip", Content = message, Duration = 7 })
	end
	task.delay(7, function()
		Library:HideTooltip()
	end)
	Library:SetSetting("Onboarded", true)
end

-- ======================================================================
-- Open and close
-- ======================================================================
function Window:_buttonOffset()
	local button = self.ToggleButton and self.ToggleButton.Button
	if not button or not button.Visible then
		return nil
	end
	local center = button.AbsolutePosition + button.AbsoluteSize / 2
	local gui = self.Gui
	local rel = center - gui.AbsolutePosition
	local screen = self:_screen()
	return Vector2.new(rel.X - screen.X / 2, rel.Y - screen.Y / 2)
end

function Window:_blur(on)
	-- Glass needs the game blurred behind the open menu (stronger than "Blur the game" alone). Roblox can
	-- only blur the whole picture on phones: blurring just the part behind the window needs depth of
	-- field, which mobile does not draw, and the glass part it needs mirrors the sun.
	if on and (Settings.Blur or Settings.Glass) then
		if not self.BlurEffect or not self.BlurEffect.Parent then
			pcall(function()
				-- a blur left behind by a menu that is gone would stay on screen forever: clear it first
				for _, child in ipairs(Lighting:GetChildren()) do
					if child.Name == "PepsiUI_Blur" then
						child:Destroy()
					end
				end
				local blur = Instance.new("BlurEffect")
				blur.Name = "PepsiUI_Blur"
				blur.Size = 0
				blur.Parent = Lighting
				self.BlurEffect = blur
			end)
		end
		if self.BlurEffect then
			tween(self.BlurEffect, { Size = Settings.Glass and 24 or 14 }, 0.35)
		end
	elseif self.BlurEffect then
		tween(self.BlurEffect, { Size = 0 }, 0.25)
	end
end

function Window:SetOpen(state, instant)
	if self.Open == state then
		return
	end
	self.Open = state
	local style = Settings.OpenAnimation
	if not Settings.Animations then
		style = "None"
	end
	local from = self:_buttonOffset()
	if style == "Genie" and not from then
		style = "Pop"
	end
	self.AnimToken = (self.AnimToken or 0) + 1
	local token = self.AnimToken
	if state then
		self.Holder.Visible = true
		sfx("Open")
		self.Unread = 0
		self:_updateBadges()
		if style == "None" or instant then
			self.Animating = false
			self.Scale.Scale = self.TargetScale
			self.Holder.Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY)
		elseif style == "Genie" then
			self.Animating = true
			self.Holder.Position = UDim2.new(0.5, from.X, 0.5, from.Y)
			self.Scale.Scale = self.TargetScale * 0.06
			tween(self.Holder, { Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY) }, 0.42, Enum.EasingStyle.Quint)
			tween(self.Scale, { Scale = self.TargetScale }, 0.5, Enum.EasingStyle.Back)
		elseif style == "Slide" then
			self.Animating = true
			self.Scale.Scale = self.TargetScale
			self.Holder.Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY + 70)
			tween(self.Holder, { Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY) }, 0.45, Enum.EasingStyle.Quint)
		else
			self.Animating = true
			self.Holder.Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY)
			self.Scale.Scale = self.TargetScale * 0.9
			tween(self.Scale, { Scale = self.TargetScale }, 0.42, Enum.EasingStyle.Back)
		end
		self.CurX, self.CurY = self.PosX, self.PosY
		task.delay(0.5, function()
			if self.AnimToken == token then
				self.Animating = false
				self.Holder.Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY)
			end
		end)
		self:_blur(true)
		if Settings.Language == "" and not Library._L.Asked then
			Library._L.Asked = true
			task.delay(0.7, function()
				if Library.Unloaded or Settings.Language ~= "" then
					return
				end
				-- something else is open or the menu was closed again: ask next time it opens
				if not self.Open or self.ModalKind then
					Library._L.Asked = false
					return
				end
				self:OpenLanguages(true)
			end)
		end
	else
		sfx("Close")
		Library:CloseContextMenu()
		Library:HideTooltip()
		local hideAfter = 0.3
		if style == "None" or instant then
			hideAfter = 0
		elseif style == "Genie" then
			self.Animating = true
			tween(self.Holder, { Position = UDim2.new(0.5, from.X, 0.5, from.Y) }, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			tween(self.Scale, { Scale = self.TargetScale * 0.05 }, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			hideAfter = 0.33
		elseif style == "Slide" then
			self.Animating = true
			tween(self.Holder, { Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY + 70) }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			hideAfter = 0.26
		else
			tween(self.Scale, { Scale = self.TargetScale * 0.9 }, 0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			hideAfter = 0.18
		end
		local function hide()
			if self.AnimToken == token and not self.Open then
				self.Holder.Visible = false
				self.Animating = false
				self.Holder.Position = UDim2.new(0.5, self.PosX, 0.5, self.PosY)
			end
		end
		if hideAfter > 0 then
			task.delay(hideAfter, hide)
		else
			hide()
		end
		self:_blur(false)
	end
	if self.ToggleButton then
		self.ToggleButton.SetState(state)
	end
	self:_updateWatermark()
end

-- The top bar steps aside while it would sit on top of the open menu.
function Window:_updateWatermark()
	local bar = self.WatermarkFrame
	if not bar or not Settings.Watermark then
		return
	end
	local covering = false
	if self.Open then
		local screen = self:_screen()
		local top = screen.Y / 2 + self.PosY - self.H * self.TargetScale / 2
		local barBottom = bar.Position.Y.Scale * screen.Y + bar.Position.Y.Offset + 36
		covering = top < barBottom + 4
	end
	bar.Visible = not covering
end

function Window:Toggle()
	self:SetOpen(not self.Open)
end

function Window:SetTitle(t)
	self.Title = tostring(t)
	self.TitleLabel.Text = self.Title
	self.TopTitle.Text = self.Title
	self:_placeBrandChip()
end

-- The sidebar chip sits right after the name, or under it when the name is long.
function Window:_placeBrandChip()
	local chip = self.BrandChip
	if not chip then
		return
	end
	local nameW = math.ceil(measure(self.Title, 17).X)
	local chipW = math.ceil(measure(chip.Text, 10).X) + 14
	local room = SIDEBAR_W - 58 - 10
	if nameW + 6 + chipW <= room then
		chip.Position = UDim2.fromOffset(58 + nameW + 6, 15)
		self.TitleLabel.Size = UDim2.new(1, -66, 0, 19)
	else
		chip.Position = UDim2.fromOffset(SIDEBAR_W - 10 - chipW, 15)
		self.TitleLabel.Size = UDim2.new(1, -66 - chipW - 6, 0, 19)
	end
end

function Window:SetSubtitle(t)
	self.Subtitle = tostring(t)
	self.SubtitleLabel.Text = self.Subtitle
	self.TopSubtitle.Text = self.Subtitle
	if self.WatermarkGame then
		self.WatermarkGame.Text = self.Subtitle
	end
end

-- ======================================================================
-- Background effects
-- ======================================================================
function Window:BuildFizz()
	local layer = create("Frame", { Name = "Fizz", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = self.Decor })
	self.FizzLayer = layer
	local bubbles = {}
	for i = 1, (self.Mobile and 7 or 11) do
		local size = math.random(2, 7)
		local b = create("Frame", {
			Name = "Bubble",
			BackgroundColor3 = i % 3 == 0 and "AccentB" or "AccentA",
			BackgroundTransparency = 0.87,
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.new(math.random(), 0, math.random(), 0),
			BorderSizePixel = 0,
			Parent = layer,
		})
		corner(UDim.new(1, 0), b)
		local ring = create("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92, Thickness = 1, Parent = b })
		table.insert(bubbles, { Frame = b, Ring = ring, X = b.Position.X.Scale, Y = b.Position.Y.Scale, Speed = 0.012 + math.random() * 0.03, Phase = math.random() * 6, Sway = 0.004 + math.random() * 0.01 })
	end
	self.Bubbles = bubbles
	local function run()
		if self.FizzJob then
			return
		end
		self.FizzJob = Ticker.Add(function(dt)
			if not Settings.Fizz or Library.Unloaded then
				self.FizzJob = nil
				layer.Visible = false
				return true
			end
			if not self.Open then
				return
			end
			layer.Visible = true
			local t = os.clock()
			for _, b in ipairs(bubbles) do
				b.Y -= b.Speed * dt
				if b.Y < -0.05 then
					b.Y = 1.05
					b.X = math.random()
				end
				b.Frame.Position = UDim2.new(b.X + math.sin(t * 1.3 + b.Phase) * b.Sway, 0, b.Y, 0)
			end
		end)
	end
	self.RunFizz = run
	layer.Visible = Settings.Fizz
	if Settings.Fizz then
		run()
	end
end

-- Soft snowfall for the Christmas theme. Sits behind every element, never takes input,
-- and only runs while the menu is open.
function Window:BuildSnow()
	local layer = create("Frame", { Name = "Snow", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), Visible = false, Parent = self.Decor })
	self.SnowLayer = layer
	local flakes = {}
	for i = 1, (self.Mobile and 12 or 18) do
		local size = (i % 5 == 0) and 4 or ((i % 2 == 0) and 3 or 2)
		local f = create("Frame", {
			Name = "Flake",
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = size == 4 and 0.72 or 0.8,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.fromScale(math.random(), math.random()),
			Parent = layer,
		})
		create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		table.insert(flakes, { Frame = f, X = f.Position.X.Scale, Y = f.Position.Y.Scale, Speed = 0.018 + size * 0.006 + math.random() * 0.012, Phase = math.random() * 6.28, Sway = 0.004 + math.random() * 0.008 })
	end
	local function wanted()
		return Settings.Snow and Settings.Theme == "Christmas" and not Library.Unloaded
	end
	local function run()
		if self.SnowJob or not wanted() then
			layer.Visible = false
			return
		end
		self.SnowJob = Ticker.Add(function(dt)
			if not wanted() then
				self.SnowJob = nil
				layer.Visible = false
				return true
			end
			if not self.Open then
				return
			end
			layer.Visible = true
			local t = os.clock()
			for _, f in ipairs(flakes) do
				f.Y += f.Speed * dt
				if f.Y > 1.03 then
					f.Y = -0.03
					f.X = math.random()
				end
				f.Frame.Position = UDim2.fromScale(f.X + math.sin(t * 0.8 + f.Phase) * f.Sway, f.Y)
			end
		end)
	end
	self.RunSnow = run
	connect(Library.ThemeChanged, function()
		task.defer(run)
	end)
	run()
end

function Window:BuildCursorGlow()
	local glow, ringT = glowBlob(self.Decor, 320, "AccentA", 0.02, 10)
	glow.Visible = false
	self.CursorGlowFrame = glow
	local target, current, alpha = Vector2.zero, nil, 0
	connect(UserInputService.InputChanged, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement or not self.Open or not Settings.CursorGlow then
			return
		end
		local rel = Vector2.new(input.Position.X, input.Position.Y) - self.Main.AbsolutePosition
		local size = self.Main.AbsoluteSize
		local inside = rel.X >= 0 and rel.Y >= 0 and rel.X <= size.X and rel.Y <= size.Y
		local ratio = self:Ratio()
		target = rel / ratio
		self.GlowInside = inside
		if not self.GlowJob then
			glow.Visible = true
			self.GlowJob = Ticker.Add(function(dt)
				if not current then
					current = target
				end
				current = Vector2.new(approach(current.X, target.X, dt, 10), approach(current.Y, target.Y, dt, 10))
				alpha = approach(alpha, (self.GlowInside and Settings.CursorGlow and self.Open) and 1 or 0, dt, 6)
				glow.Position = UDim2.fromOffset(current.X, current.Y)
				-- Only touch the rings while the glow is fading in or out.
				if math.abs(alpha - (self.GlowAlpha or -1)) > 0.01 then
					self.GlowAlpha = alpha
					for _, ring in ipairs(glow:GetChildren()) do
						if ring:IsA("Frame") then
							ring.BackgroundTransparency = 1 - (1 - ringT) * alpha
						end
					end
				end
				if alpha < 0.01 and not self.GlowInside then
					glow.Visible = false
					self.GlowJob = nil
					self.GlowAlpha = nil
					return true
				end
			end)
		end
	end)
end

function Window:_onSetting(key, value)
	if key == "Snow" or key == "Theme" then
		self.RunSnow()
	elseif key == "Fizz" then
		self.FizzLayer.Visible = value
		if value then
			self.RunFizz()
		end
	elseif key == "Blur" or key == "Glass" then
		self:_blur(self.Open)
	elseif key == "MenuScale" then
		self:SetScale(value)
	elseif key == "Collapsed" then
		if value == nil then
			value = self.Mobile
		end
		self:SetSidebar(value == true)
	elseif key == "ShowButton" then
		if self.ToggleButton then
			-- Phones always keep it: it's the only way back into the menu.
			self.ToggleButton.Button.Visible = value == true or self.Mobile
		end
	elseif key == "Watermark" then
		if value then
			self:Watermark()
		elseif self.WatermarkFrame then
			self.WatermarkFrame.Visible = false
		end
	elseif key == "KeybindList" then
		if not self.Mobile then
			self:KeybindList(value)
		end
	elseif key == "NotifyPosition" or key == "NotifyStyle" then
		stackHolder()
	elseif key == "Navigation" then
		self:SetNavigation(value)
	end
end
end
local LiveStats
do

-- ======================================================================
-- Live stats shared by the top bar and the home tab
-- ======================================================================
LiveStats = { FPS = 60, Ping = 0, Started = os.clock() }
Library.LiveStats = LiveStats
do
	local frames, elapsed = 0, 0
	Ticker.Add(function(dt)
		frames += 1
		elapsed += dt
		if elapsed >= 0.5 then
			LiveStats.FPS = math.floor(frames / elapsed + 0.5)
			frames, elapsed = 0, 0
			local ok, ping = pcall(function()
				return LocalPlayer:GetNetworkPing() * 1000
			end)
			if not ok or type(ping) ~= "number" or ping <= 0 then
				ok, ping = pcall(function()
					return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
				end)
			end
			if ok and type(ping) == "number" then
				LiveStats.Ping = math.floor(ping + 0.5)
			end
		end
	end)
end

-- Moves something with mouse or finger using its Position (works the same in every screen).
local function dragWithPosition(object, handle, onDrop, onTap)
	handle.InputBegan:Connect(function(input)
		if not isPress(input) or Drag.Active then
			return
		end
		local parentSize = object.Parent.AbsoluteSize
		local p = object.Position
		local startX = p.X.Scale * parentSize.X + p.X.Offset
		local startY = p.Y.Scale * parentSize.Y + p.Y.Offset
		local start = input.Position
		local moved = false
		startDrag(input, function(move)
			local delta = move.Position - start
			if not moved and delta.Magnitude < 6 then
				return
			end
			moved = true
			local size = object.AbsoluteSize
			local a = object.AnchorPoint
			local x = math.clamp(startX + delta.X, a.X * size.X, math.max(a.X * size.X, parentSize.X - (1 - a.X) * size.X))
			local y = math.clamp(startY + delta.Y, a.Y * size.Y, math.max(a.Y * size.Y, parentSize.Y - (1 - a.Y) * size.Y))
			object.Position = UDim2.fromOffset(x, y)
		end, function()
			if moved then
				safeCall(onDrop)
			else
				safeCall(onTap)
			end
		end)
	end)
end
Library.Draggable = dragWithPosition

-- ======================================================================
-- Floating open button (big on phones, drag it anywhere, it snaps to the side)
-- ======================================================================
function Window:BuildToggleButton(opts)
	local gui = newScreen("PepsiUI_Button", 210)
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	self.ButtonGui = gui
	local size = self.Mobile and 56 or 46
	local margin = 16 + size / 2
	local saved = self.State.Button
	local function sidePosition(side, yScale)
		return side == "R" and UDim2.new(1, -margin, yScale, 0) or UDim2.new(0, margin, yScale, 0)
	end
	local button = create("TextButton", {
		Name = "Toggle",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = (type(saved) == "table" and tonumber(saved.X) and tonumber(saved.Y)) and UDim2.fromScale(math.clamp(saved.X, 0, 1), math.clamp(saved.Y, 0, 1))
			or (type(saved) == "table" and saved.Side and sidePosition(saved.Side, tonumber(saved.Y) or 0.5))
			or sidePosition("L", 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	-- Soft shadow so it reads on bright and dark games.
	for _, layer in ipairs({ { 16, 0.95 }, { 9, 0.9 }, { 4, 0.82 } }) do
		local shadow = create("Frame", {
			Name = "Shadow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 3),
			Size = UDim2.new(1, layer[1], 1, layer[1]),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = layer[2],
			Parent = button,
		})
		corner(UDim.new(1, 0), shadow)
		Library._shadow(shadow)
	end
	local custom = opts.ButtonLogo or opts.Logo
	local ring, ringGradient
	if custom == nil or custom == "Pepsi" then
		-- The Pepsi Hub logo is the button.
		local logo = pepsiLogo(button, size)
		logo.AnchorPoint = Vector2.new(0.5, 0.5)
		logo.Position = UDim2.fromScale(0.5, 0.5)
	else
		-- Someone else's logo sits on a round face with an accent ring.
		ring = create("Frame", {
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 4, 1, 4),
			BackgroundColor3 = "AccentA",
			Parent = button,
		})
		corner(UDim.new(1, 0), ring)
		ringGradient = gradient(ring, 45)
		local face = create("Frame", {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = "Background",
			ClipsDescendants = true,
			Parent = button,
		})
		corner(UDim.new(1, 0), face)
		local logo = makeLogo(face, size - 12, custom, self.Title)
		if logo then
			logo.AnchorPoint = Vector2.new(0.5, 0.5)
			logo.Position = UDim2.fromScale(0.5, 0.5)
		end
	end
	local badge = create("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = "Error",
		Text = "",
		FontFace = "Bold",
		TextSize = 11,
		TextColor3 = Color3.new(1, 1, 1),
		Visible = false,
		ZIndex = 5,
		Parent = button,
	})
	corner(UDim.new(1, 0), badge)
	stroke(badge, 0, 2, "Background")
	local scaler = create("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		tween(scaler, { Scale = 1.08 }, 0.2, Enum.EasingStyle.Back)
		sfx("Hover")
	end)
	button.MouseLeave:Connect(function()
		tween(scaler, { Scale = 1 }, 0.2)
	end)
	button.MouseButton1Down:Connect(function()
		tween(scaler, { Scale = 0.88 }, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		tween(scaler, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
	end)
	-- The button stays exactly where it's dropped (kept fully on screen) and remembers that spot.
	local function settle()
		local screen = gui.AbsoluteSize
		if screen.X < 10 then
			return
		end
		local p = button.Position
		local half = button.AbsoluteSize / 2
		local x = math.clamp(p.X.Scale * screen.X + p.X.Offset, half.X + 4, math.max(half.X + 4, screen.X - half.X - 4))
		local y = math.clamp(p.Y.Scale * screen.Y + p.Y.Offset, half.Y + 4, math.max(half.Y + 4, screen.Y - half.Y - 4))
		button.Position = UDim2.fromScale(x / screen.X, y / screen.Y)
		self.State.Button = { X = x / screen.X, Y = y / screen.Y }
		queueSave()
	end
	dragWithPosition(button, button, settle, function()
		self:Toggle()
	end)
	if not self.Mobile then
		attachTooltip(button, function()
			return (self.Open and "Hide " or "Open ") .. self.Title .. " (" .. keyName(self.ToggleKey) .. ")"
		end)
	end
	if ring then
		-- The accent ring turns slowly so it reads as alive.
		Ticker.Add(function(dt)
			if not ring.Parent then
				return true
			end
			ringGradient.Rotation = (ringGradient.Rotation + dt * (self.Open and 90 or 40)) % 360
		end)
	end
	local handle = { Button = button, Ring = ring, Badge = badge }
	function handle.SetState(open)
		if ring then
			tween(ring, { BackgroundTransparency = open and 0 or 0.35 }, 0.25)
		end
	end
	self.ToggleButton = handle
	if opts.ShowButton == false or not Settings.ShowButton then
		button.Visible = false
	end
	if self.Mobile and opts.ShowButton ~= false then
		button.Visible = true
	end
end

function Window:_updateBadges()
	local n = self.Unread or 0
	local label = n > 9 and "9+" or tostring(n)
	if self.BellBadge then
		local show = n > 0
		if show and not self.BellBadge.Visible then
			self.BellBadge.Size = UDim2.fromOffset(0, 0)
			tween(self.BellBadge, { Size = UDim2.fromOffset(16, 16) }, 0.35, Enum.EasingStyle.Back)
		end
		self.BellBadge.Visible = show
		self.BellBadge.Text = label
	end
	if self.ToggleButton then
		local badge = self.ToggleButton.Badge
		badge.Visible = n > 0 and not self.Open
		badge.Text = label
	end
end

function Window:_onNotify()
	if self.HistoryOpen then
		self:_renderHistory()
	else
		self.Unread = (self.Unread or 0) + 1
		self:_updateBadges()
		if self.Bell then
			local img = self.Bell:FindFirstChild("Icon")
			if img and Settings.Animations then
				task.spawn(function()
					for _, r in ipairs({ 14, -12, 9, -6, 3, 0 }) do
						img.Rotation = r
						task.wait(0.05)
					end
				end)
			end
		end
	end
end

-- ======================================================================
-- Top bar (watermark): name, game, fps, ping and time
-- ======================================================================
function Window:Watermark(customText)
	if self.WatermarkFrame then
		self.WatermarkFrame.Visible = true
		if customText then
			self.WatermarkGame.Text = tostring(customText)
		end
		self:_updateWatermark()
		return self.WatermarkFrame
	end
	local saved = self.State.Watermark
	local bar = create("Frame", {
		Name = "Watermark",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = type(saved) == "table" and UDim2.fromOffset(tonumber(saved[1]) or 0, tonumber(saved[2]) or 10) or UDim2.new(0.5, 0, 0, self.Mobile and 6 or 10),
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Section",
		BackgroundTransparency = 0.06,
		Active = true,
		Parent = self.ButtonGui,
	})
	corner(11, bar)
	Library._float(bar)
	stroke(bar, 0.86)
	padding(bar, 0, 14, 0, 12)
	list(bar, 9, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local dot = create("Frame", { Name = "Dot", Size = UDim2.fromOffset(8, 8), BackgroundColor3 = "AccentA", LayoutOrder = 0, Parent = bar })
	corner(UDim.new(1, 0), dot)
	gradient(dot)
	local order = 0
	local function seg(t, color, font)
		order += 1
		if order > 1 then
			create("Frame", { Name = "Sep", Size = UDim2.fromOffset(1, 14), BackgroundColor3 = "Stroke", BackgroundTransparency = 0.85, BorderSizePixel = 0, LayoutOrder = order * 2 - 1, Parent = bar })
		end
		local l = text({ Parent = bar, Text = t, Font = font or "SemiBold", Size = 13, Color = color or "Text", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 16), Order = order * 2 })
		return l
	end
	seg(self.Title, nil, "Bold")
	local gameLabel = seg(customText or (self.Subtitle ~= "" and self.Subtitle or "Roblox"), "SubText")
	local fps = seg("60 fps", "SubText", "Mono")
	local ping = seg("0 ms", "SubText", "Mono")
	local clock = seg(os.date("%H:%M"), "SubText", "Mono")
	dragWithPosition(bar, bar, function()
		self.State.Watermark = { bar.Position.X.Offset, bar.Position.Y.Offset }
		queueSave()
	end)
	local acc = 0
	Ticker.Add(function(dt)
		if not bar.Parent then
			return true
		end
		acc += dt
		if acc < 0.5 or not bar.Visible then
			return
		end
		acc = 0
		fps.Text = LiveStats.FPS .. " fps"
		ping.Text = LiveStats.Ping .. " ms"
		clock.Text = os.date("%H:%M")
		dot.BackgroundTransparency = dot.BackgroundTransparency == 0 and 0.35 or 0
	end)
	self.WatermarkFrame, self.WatermarkGame = bar, gameLabel
	self:_updateWatermark()
	return bar
end

function Window:SetWatermark(textValue)
	self:Watermark()
	self.WatermarkGame.Text = tostring(textValue)
end

-- ======================================================================
-- Keybind list (PC): your binds and whether they're on
-- ======================================================================
function Window:KeybindList(show)
	if not self.KeybindFrame then
		local saved = self.State.Keybinds
		local frame = create("Frame", {
			Name = "Keybinds",
			AnchorPoint = type(saved) == "table" and Vector2.zero or Vector2.new(1, 0),
			Position = type(saved) == "table" and UDim2.fromOffset(tonumber(saved[1]) or 16, tonumber(saved[2]) or 260) or UDim2.new(1, -16, 0.3, 0),
			Size = UDim2.fromOffset(220, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = "Section",
			BackgroundTransparency = 0.06,
			Visible = false,
			Active = true,
			Parent = self.ButtonGui,
		})
		corner(12, frame)
		Library._float(frame)
		stroke(frame, 0.86)
		padding(frame, 10, 12, 10, 12)
		list(frame, 6)
		local head = create("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = frame })
		icon(head, "keyboard", 15, "AccentA", { Position = UDim2.fromOffset(0, 2) })
		text({ Parent = head, Text = "Keybinds", Font = "Bold", Size = 14, Pos = UDim2.fromOffset(22, 0), Sz = UDim2.new(1, -22, 1, 0) })
		local rows = create("Frame", { Name = "Rows", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = frame })
		list(rows, 4)
		local empty = text({ Parent = rows, Text = "No keybinds set", Size = 12, Color = "Dim", Height = 16, Order = 999 })
		dragWithPosition(frame, head, function()
			local size = frame.AbsoluteSize
			local a = frame.AnchorPoint
			self.State.Keybinds = { frame.Position.X.Offset - a.X * size.X, frame.Position.Y.Offset - a.Y * size.Y }
			frame.AnchorPoint = Vector2.zero
			frame.Position = UDim2.fromOffset(self.State.Keybinds[1], self.State.Keybinds[2])
			queueSave()
		end)
		local pool = {}
		local acc = 1
		Ticker.Add(function(dt)
			if not frame.Parent then
				return true
			end
			acc += dt
			if acc < 0.25 or not frame.Visible then
				return
			end
			acc = 0
			local shown = 0
			for _, kb in ipairs(Library.Keybinds) do
				if kb.Value and not kb.Destroyed and not kb.HideFromList then
					shown += 1
					local row = pool[shown]
					if not row then
						local frame = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 17), LayoutOrder = shown, Parent = rows })
						local dot = create("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = "Dim", Parent = frame })
						corner(UDim.new(1, 0), dot)
						local nameLabel = text({ Parent = frame, Name = "KeyName", Text = "", Size = 13, Pos = UDim2.fromOffset(13, 0), Sz = UDim2.new(1, -83, 1, 0), Truncate = true })
						local keyLabel = text({ Parent = frame, Name = "KeyValue", Text = "", Font = "Mono", Size = 11, XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.fromScale(1, 0), Sz = UDim2.new(0, 70, 1, 0) })
						row = { Frame = frame, Dot = dot, Name = nameLabel, Key = keyLabel }
						pool[shown] = row
					end
					row.Frame.Visible = true
					local on = kb.State == true or kb.Mode == "Always"
					row.Name.Text = kb.DisplayName or kb.Name or "Keybind"
					row.Name.TextColor3 = on and Theme.Text or Theme.SubText
					row.Key.Text = "[" .. keyName(kb.Value) .. "] " .. (kb.Mode == "Hold" and "hold" or kb.Mode == "Always" and "always" or "toggle")
					row.Key.TextColor3 = on and Theme.AccentA or Theme.Dim
					row.Dot.BackgroundColor3 = on and Theme.Success or Theme.Dim
				end
			end
			for i = shown + 1, #pool do
				pool[i].Frame.Visible = false
			end
			empty.Visible = shown == 0
		end)
		self.KeybindFrame = frame
	end
	self.KeybindFrame.Visible = show ~= false
	return self.KeybindFrame
end

-- ======================================================================
-- On-screen buttons (phones): run a feature without opening the menu
-- ======================================================================
function Window:AddMobileButton(opts)
	opts = opts or {}
	local key = tostring(opts.Key or opts.Flag or opts.Name or "Button")
	self.State.MobileButtons = type(self.State.MobileButtons) == "table" and self.State.MobileButtons or {}
	local saved = self.State.MobileButtons[key]
	self.MobileButtons = self.MobileButtons or {}
	local index = 0
	for _ in pairs(self.MobileButtons) do
		index += 1
	end
	local holder = create("TextButton", {
		Name = "MobileButton",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = type(saved) == "table" and UDim2.new(tonumber(saved[1]) or 0.85, 0, tonumber(saved[2]) or 0.3, 0) or UDim2.new(0.86, 0, 0.22 + (index % 6) * 0.1, 0),
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Section",
		BackgroundTransparency = 0.08,
		Parent = self.ButtonGui,
	})
	corner(UDim.new(1, 0), holder)
	local hStroke = stroke(holder, 0.8)
	padding(holder, 0, 16, 0, 12)
	list(holder, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	-- On: the pill turns into the accent gradient (white base x gradient). Off: plain card.
	local fillGradient = Instance.new("UIGradient")
	Gradients[fillGradient] = { "AccentA", "AccentB" }
	fillGradient.Color = accentSequence()
	fillGradient.Enabled = false
	fillGradient.Parent = holder
	local img = icon(holder, opts.Icon or "zap", 18, "Text", { LayoutOrder = 1 })
	local label = text({ Parent = holder, Text = tostring(opts.Name or "Button"), Font = "SemiBold", Size = 14, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 18), Order = 2 })
	local scale = create("UIScale", { Parent = holder })
	local handle = { Frame = holder, State = opts.Default == true, Key = key }
	local function render()
		local on = handle.State and opts.Toggle ~= false
		if on then
			fillGradient.Enabled = true
			tween(holder, { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0 }, 0.2)
		else
			local alpha, color = Library._floatLook(0.08)
			tween(holder, { BackgroundColor3 = color, BackgroundTransparency = alpha }, 0.2)
			task.delay(0.2, function()
				if not handle.State then
					fillGradient.Enabled = false
				end
			end)
		end
		tween(label, { TextColor3 = on and Theme.OnAccent or Theme.Text }, 0.2)
		tween(img, { ImageColor3 = on and Theme.OnAccent or Theme.Text }, 0.2)
		tween(hStroke, { Transparency = on and 1 or 0.8 }, 0.2)
	end
	unbind(holder, "BackgroundColor3")
	painter(function()
		if holder.Parent then
			render()
		end
	end)
	function handle.Set(stateValue, silent)
		handle.State = stateValue == true
		render()
		if not silent then
			task.spawn(safeCall, opts.Callback, handle.State)
		end
	end
	function handle.Destroy()
		holder:Destroy()
		self.MobileButtons[key] = nil
		self.State.MobileButtons[key] = nil
		queueSave()
	end
	dragWithPosition(holder, holder, function()
		local screen = self.ButtonGui.AbsoluteSize
		if screen.X > 10 then
			local p = holder.Position
			self.State.MobileButtons[key] = { (p.X.Scale * screen.X + p.X.Offset) / screen.X, (p.Y.Scale * screen.Y + p.Y.Offset) / screen.Y }
			queueSave()
		end
	end, function()
		tween(scale, { Scale = 0.9 }, 0.06)
		task.delay(0.07, function()
			tween(scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		end)
		sfx(opts.Toggle == false and "Click" or (handle.State and "ToggleOff" or "ToggleOn"))
		if opts.Toggle == false then
			task.spawn(safeCall, opts.Callback, true)
		else
			handle.Set(not handle.State)
		end
	end)
	attachContext(holder, function()
		return {
			{ Header = tostring(opts.Name or "Button"), Text = "Drag to move it. This button stays until you remove it." },
			{ Name = "Remove button", Icon = "trash-2", Danger = true, Callback = function()
				handle.Destroy()
				safeCall(opts.OnRemove)
			end },
		}
	end)
	render()
	if self.MobileButtons[key] then
		self.MobileButtons[key].Destroy()
	end
	self.MobileButtons[key] = handle
	return handle
end

-- ======================================================================
-- Modal layer: dialogs, search and the notification list share it
-- ======================================================================
function Window:OpenModal(kind, opts)
	opts = opts or {}
	if self.ModalKind then
		self:CloseModal(true)
	end
	Library:CloseContextMenu()
	Library:HideTooltip()
	self.ModalKind = kind
	self.ModalDismiss = opts.Dismiss ~= false
	self.ModalOnClose = opts.OnClose
	local modal = self.Modal
	modal.Visible = true
	if opts.Dim ~= false then
		tween(modal, { BackgroundTransparency = 0.42 }, 0.22)
	else
		modal.BackgroundTransparency = 1
	end
	local layer = create("Frame", { Name = kind, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 51, Parent = modal })
	self.ModalLayer = layer
	return layer
end

function Window:CloseModal(instant)
	if not self.ModalKind then
		return
	end
	local kind = self.ModalKind
	self.ModalKind = nil
	local layer = self.ModalLayer
	self.ModalLayer = nil
	local onClose = self.ModalOnClose
	self.ModalOnClose = nil
	if kind == "History" then
		self.HistoryOpen = false
	end
	if self.ModalInput then
		self.ModalInput:Disconnect()
		self.ModalInput = nil
	end
	if instant then
		if layer then
			layer:Destroy()
		end
	else
		tween(self.Modal, { BackgroundTransparency = 1 }, 0.18)
		if layer then
			fadeItems(snapshot(layer), true, 0.15)
			local card = layer:FindFirstChild("Card")
			local cardScale = card and card:FindFirstChildOfClass("UIScale")
			if cardScale then
				tween(cardScale, { Scale = 0.94 }, 0.15)
			end
			task.delay(0.17, function()
				layer:Destroy()
				if not self.ModalKind then
					self.Modal.Visible = false
				end
			end)
		end
	end
	safeCall(onClose)
end

-- Buttons used by dialogs: the label is a child so a gradient never tints the text.
local function dialogButton(parent, label, style, order, z)
	local button = create("TextButton", {
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = style == "Danger" and "Error" or "Element",
		LayoutOrder = order or 0,
		ZIndex = z or 54,
		Parent = parent,
	})
	corner(10, button)
	padding(button, 0, 18, 0, 18)
	create("UISizeConstraint", { MinSize = Vector2.new(84, 36), Parent = button })
	local textSlot = "Text"
	if style == "Primary" then
		gradient(button)
		textSlot = "OnAccent"
	elseif style == "Danger" then
		textSlot = nil
	else
		stroke(button, 0.88)
	end
	text({ Parent = button, Text = tostring(label), Font = "SemiBold", Size = 14, Color = textSlot or Color3.new(1, 1, 1), XAlign = Enum.TextXAlignment.Center, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 36), Z = (z or 54) + 1 })
	return button
end

function Window:Dialog(opts)
	opts = opts or {}
	local layer = self:OpenModal("Dialog", { Dismiss = opts.Dismissible ~= false, OnClose = opts.OnClose })
	local width = math.min(self.Mobile and 340 or 380, self.W - 40)
	local hasIcon = opts.Icon ~= false
	local textX = hasIcon and 72 or 22
	local content = opts.Content and tostring(opts.Content) or nil
	local contentH = content and (measure(content, 13, width - textX - 22).Y + 4) or 0
	local top = math.max(hasIcon and 60 or 0, 46 + contentH)
	local inputH = opts.Input and 46 or 0
	local height = top + inputH + 18 + 36 + 20
	local card = create("TextButton", {
		Name = "Card",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = "Section",
		ZIndex = 52,
		Parent = layer,
	})
	corner(16, card)
	stroke(card, 0.82)
	local cardScale = create("UIScale", { Scale = 0.9, Parent = card })
	if hasIcon then
		local slot = opts.IconColor or nil
		local tile = create("Frame", { Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = slot or "AccentA", ZIndex = 53, Parent = card })
		corner(12, tile)
		if not slot then
			gradient(tile, 45)
		end
		icon(tile, opts.Icon or "info", 20, Color3.new(1, 1, 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 54 })
	end
	text({ Parent = card, Text = tostring(opts.Title or "Are you sure?"), Font = "Bold", Size = 17, Pos = UDim2.fromOffset(textX, 20), Sz = UDim2.new(1, -textX - 20, 0, 22), Truncate = true, Z = 53 })
	if content then
		text({ Parent = card, Text = content, Color = "SubText", Size = 13, Wrap = true, Rich = true, YAlign = Enum.TextYAlignment.Top, Pos = UDim2.fromOffset(textX, 46), Sz = UDim2.new(1, -textX - 22, 0, contentH), Z = 53 })
	end
	local box
	if opts.Input then
		local input = type(opts.Input) == "table" and opts.Input or {}
		local field = create("Frame", { Position = UDim2.fromOffset(20, top + 10), Size = UDim2.new(1, -40, 0, 36), BackgroundColor3 = "Field", ZIndex = 53, Parent = card })
		corner(10, field)
		local fieldStroke = stroke(field, 0.86)
		box = create("TextBox", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			FontFace = "Medium",
			TextSize = 14,
			TextColor3 = "Text",
			PlaceholderText = tostring(input.Placeholder or "Type here"),
			PlaceholderColor3 = "Dim",
			Text = tostring(input.Default or ""),
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 54,
			Parent = field,
		})
		box.Focused:Connect(function()
			tween(fieldStroke, { Color = Theme.AccentA, Transparency = 0.3 }, 0.15)
		end)
		box.FocusLost:Connect(function()
			tween(fieldStroke, { Color = Theme.Stroke, Transparency = 0.86 }, 0.15)
		end)
	end
	local row = create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.new(1, -40, 0, 36),
		ZIndex = 53,
		Parent = card,
	})
	list(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local buttons = opts.Buttons or { { Name = "OK", Style = "Primary" } }
	local handle = {}
	local primaryButton
	for i, b in ipairs(buttons) do
		local button = dialogButton(row, b.Name or b.Title or "OK", b.Style, i, 54)
		local scale = create("UIScale", { Parent = button })
		button.MouseEnter:Connect(function()
			tween(scale, { Scale = 1.04 }, 0.15)
			sfx("Hover")
		end)
		button.MouseLeave:Connect(function()
			tween(scale, { Scale = 1 }, 0.15)
		end)
		local function run()
			sfx(b.Style == "Danger" and "Delete" or "Click")
			local value = box and box.Text or nil
			if b.Callback then
				local ok, result = pcall(b.Callback, value)
				if not ok then
					warn("[Pepsi UI] dialog callback error: " .. tostring(result))
				elseif result == false then
					shake(card)
					return
				end
			end
			if b.Close ~= false then
				self:CloseModal()
			end
		end
		button.Activated:Connect(run)
		if b.Style == "Primary" or b.Style == "Danger" or i == #buttons then
			primaryButton = run
		end
	end
	if box then
		box.FocusLost:Connect(function(enter)
			if enter and primaryButton then
				primaryButton()
			end
		end)
		if not self.Mobile then
			task.defer(function()
				pcall(function()
					box:CaptureFocus()
				end)
			end)
		end
	end
	tween(cardScale, { Scale = 1 }, 0.38, Enum.EasingStyle.Back)
	local items = snapshot(card)
	fadeItems(items, true)
	fadeItems(items, false, 0.2)
	sfx("Pop")
	handle.Close = function()
		self:CloseModal()
	end
	handle.Input = box
	handle.Card = card
	return handle
end

function Window:Confirm(title, body, onYes, opts)
	opts = opts or {}
	return self:Dialog({
		Title = title,
		Content = body,
		Icon = opts.Icon or "triangle-alert",
		IconColor = opts.IconColor or Theme.Warning,
		Buttons = {
			{ Name = opts.No or "Cancel", Callback = opts.OnNo },
			{ Name = opts.Yes or "Yes", Style = opts.Danger == false and "Primary" or "Danger", Callback = onYes },
		},
	})
end

function Window:Prompt(title, placeholder, onDone, default)
	return self:Dialog({
		Title = title,
		Icon = "pencil",
		Input = { Placeholder = placeholder, Default = default },
		Buttons = {
			{ Name = "Cancel" },
			{ Name = "OK", Style = "Primary", Callback = onDone },
		},
	})
end

function Window:Alert(title, body)
	return self:Dialog({ Title = title, Content = body, Icon = "info", Buttons = { { Name = "Got it", Style = "Primary" } } })
end

-- ======================================================================
-- Notification history (bell)
-- ======================================================================
local function timeAgo(t)
	local d = os.time() - (t or os.time())
	if d < 10 then
		return "now"
	elseif d < 60 then
		return d .. "s"
	elseif d < 3600 then
		return math.floor(d / 60) .. "m"
	end
	return math.floor(d / 3600) .. "h"
end

function Window:ToggleHistory()
	if self.ModalKind == "History" then
		self:CloseModal()
		return
	end
	local layer = self:OpenModal("History", { Dim = false })
	self.HistoryOpen = true
	self.Unread = 0
	self:_updateBadges()
	local width = self.Mobile and 290 or 320
	local card = create("TextButton", {
		Name = "Card",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 50),
		Size = UDim2.fromOffset(width, math.min(380, self.H - 70)),
		BackgroundColor3 = "Section",
		ZIndex = 52,
		Parent = layer,
	})
	corner(14, card)
	stroke(card, 0.82)
	local cardScale = create("UIScale", { Scale = 0.94, Parent = card })
	text({ Parent = card, Text = "Notifications", Font = "Bold", Size = 15, Pos = UDim2.fromOffset(16, 12), Sz = UDim2.new(1, -100, 0, 20), Z = 53 })
	local clear = create("TextButton", {
		AutoButtonColor = false,
		Text = "Clear",
		FontFace = "SemiBold",
		TextSize = 12,
		TextColor3 = "SubText",
		BackgroundColor3 = "Element",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(56, 24),
		ZIndex = 53,
		Parent = card,
	})
	corner(8, clear)
	local scroll = create("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -48),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = "AccentA",
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 53,
		Parent = card,
	})
	padding(scroll, 2, 10, 10, 10)
	list(scroll, 6)
	self.HistoryList = scroll
	clear.Activated:Connect(function()
		sfx("Delete")
		table.clear(Library.NotifyHistory)
		self:_renderHistory()
	end)
	self:_renderHistory()
	tween(cardScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
	local items = snapshot(card)
	fadeItems(items, true)
	fadeItems(items, false, 0.18)
end

function Window:_renderHistory()
	local scroll = self.HistoryList
	if not scroll or not scroll.Parent then
		return
	end
	for _, c in ipairs(scroll:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if #Library.NotifyHistory == 0 then
		local empty = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 120), ZIndex = 54, Parent = scroll })
		icon(empty, "bell-off", 28, "Dim", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), ZIndex = 54 })
		text({ Parent = empty, Text = "Nothing here yet", Color = "Dim", Size = 13, XAlign = Enum.TextXAlignment.Center, Pos = UDim2.fromOffset(0, 64), Sz = UDim2.new(1, 0, 0, 18), Z = 54 })
		return
	end
	local width = scroll.AbsoluteSize.X > 0 and (scroll.AbsoluteSize.X / self:Ratio() - 20) or 280
	for i, entry in ipairs(Library.NotifyHistory) do
		local kind = NotifyTypes[entry.Type] or NotifyTypes.Info
		local bodyH = entry.Content ~= "" and math.min(48, measure(entry.Content, 12, width - 54).Y + 2) or 0
		local row = create("Frame", { BackgroundColor3 = "Element", BackgroundTransparency = 0.4, Size = UDim2.new(1, 0, 0, 34 + bodyH + (bodyH > 0 and 6 or 0)), LayoutOrder = i, ZIndex = 54, Parent = scroll })
		corner(10, row)
		local tile = create("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = kind.Slot or "AccentA", ZIndex = 55, Parent = row })
		corner(8, tile)
		if not kind.Slot then
			gradient(tile, 45)
		end
		icon(tile, entry.Icon or kind.Icon, 14, Color3.new(1, 1, 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 56 })
		text({ Parent = row, Text = entry.Title, Font = "SemiBold", Size = 13, Pos = UDim2.fromOffset(42, 8), Sz = UDim2.new(1, -84, 0, 16), Truncate = true, Z = 55 })
		text({ Parent = row, Text = timeAgo(entry.Time), Font = "Mono", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, -10, 0, 9), Sz = UDim2.fromOffset(40, 14), Z = 55 })
		if bodyH > 0 then
			text({ Parent = row, Text = entry.Content, Size = 12, Color = "SubText", Wrap = true, Rich = true, YAlign = Enum.TextYAlignment.Top, Pos = UDim2.fromOffset(42, 26), Sz = UDim2.new(1, -52, 0, bodyH), Z = 55 })
		end
	end
end

-- ======================================================================
-- Search / command palette (Ctrl+K): finds any tab, section or feature
-- ======================================================================
local TypeIcons = {
	Tab = "layout-grid", Page = "panel-top", Section = "layers", Toggle = "toggle-right", Slider = "sliders-horizontal",
	RangeSlider = "sliders-horizontal", Dropdown = "list", Button = "mouse-pointer-click", Textbox = "text-cursor-input",
	Keybind = "keyboard", Colorpicker = "palette", Stepper = "plus", Segmented = "toggle-left", Radio = "circle-dot",
	Checkboxes = "list-checks", Chips = "tags", Paragraph = "file-text", Progress = "loader", Console = "terminal",
}

local Unsearchable = { Label = true, Stats = true, Graph = true, Image = true, Viewport = true, Code = true, Console = true }

-- Things inside a hidden "depends on" group can't be jumped to.
local function reachable(element)
	local container = element.Container
	while container do
		if container.Dependent and container.Collapsed then
			return false
		end
		container = container.Container
	end
	return true
end

function Window:_searchIndex()
	local index = {}
	for _, tab in ipairs(self.Tabs) do
		local isSettings = tab == self.SettingsTab
		local first = #index + 1
		if not tab.Hidden then
			table.insert(index, { Name = tab.Name, Path = "Tab", Icon = tab.IconName or "layout-grid", Kind = "Tab", Search = tab.Name .. " " .. (tab.Description or ""), Run = function()
				self:SelectTab(tab)
			end })
			for p, page in ipairs(tab.Pages) do
				if #tab.Pages > 1 then
					table.insert(index, { Name = page.Name, Path = tab.Name, Icon = "panel-top", Kind = "Page", Search = page.Name, Run = function()
						self:SelectTab(tab, p)
					end })
				end
				for _, section in ipairs(page.Sections) do
					local where = tab.Name .. (#tab.Pages > 1 and (" › " .. page.Name) or "")
					if section.Name ~= "" then
						table.insert(index, { Name = section.Name, Path = where, Icon = section.IconName or "layers", Kind = "Section", Search = section.Name, Run = function()
							self:JumpTo(section)
						end })
					end
					for _, element in ipairs(section.AllElements) do
						if element.Name and element.Name ~= "" and not element.Hidden and element.Type and not Unsearchable[element.Type] and reachable(element) then
							table.insert(index, {
								Name = element.Name,
								Path = where .. (section.Name ~= "" and (" › " .. section.Name) or ""),
								Icon = TypeIcons[element.Type] or "circle-dot",
								Kind = element.Type,
								Search = element.Name .. " " .. (element.DescriptionText or ""),
								Element = element,
								Run = function()
									self:JumpTo(element)
								end,
							})
						end
					end
				end
			end
		end
		if isSettings then
			for i = first, #index do
				index[i].Settings = true
			end
		end
	end
	return index
end

function Window:OpenSearch()
	if self.ModalKind == "Search" then
		return
	end
	if not self.Open then
		self:SetOpen(true)
	end
	local layer = self:OpenModal("Search", { Dismiss = true })
	local mobile = self.Mobile
	local width = math.min(540, self.W - 40)
	local rowH = mobile and 46 or 40
	local maxRows = mobile and 5 or 8
	local footerH = mobile and 0 or 26
	local card = create("TextButton", {
		Name = "Card",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, mobile and 14 or 48),
		Size = UDim2.fromOffset(width, 52),
		BackgroundColor3 = "Section",
		ClipsDescendants = true,
		ZIndex = 52,
		Parent = layer,
	})
	corner(14, card)
	stroke(card, 0.8)
	local cardScale = create("UIScale", { Scale = 0.96, Parent = card })
	icon(card, "search", 18, "AccentA", { Position = UDim2.fromOffset(16, 17), ZIndex = 53 })
	local box = create("TextBox", {
		Name = "Query",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -100, 0, 52),
		FontFace = "Medium",
		TextSize = 15,
		TextColor3 = "Text",
		PlaceholderText = "Search features, tabs and settings...",
		PlaceholderColor3 = "Dim",
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		ZIndex = 53,
		Parent = card,
	})
	local esc = create("TextButton", {
		AutoButtonColor = false,
		Text = mobile and "Close" or "Esc",
		FontFace = "Mono",
		TextSize = 11,
		TextColor3 = "SubText",
		BackgroundColor3 = "Element",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0, 26),
		Size = UDim2.fromOffset(mobile and 52 or 40, 22),
		ZIndex = 53,
		Parent = card,
	})
	corner(6, esc)
	esc.Activated:Connect(function()
		self:CloseModal()
	end)
	create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.92, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 1), ZIndex = 53, Parent = card })
	local results = create("ScrollingFrame", {
		Name = "Results",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = "AccentA",
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 53,
		Parent = card,
	})
	padding(results, 4, 6, 4, 6)
	list(results, 2)
	local footer
	if footerH > 0 then
		footer = text({ Parent = card, Text = "↑ ↓ to move   ·   Enter to open   ·   Esc to close", Size = 11, Color = "Dim", XAlign = Enum.TextXAlignment.Center, Anchor = Vector2.new(0, 1), Pos = UDim2.new(0, 0, 1, -4), Sz = UDim2.new(1, 0, 0, 18), Z = 53 })
	end
	local index = self:_searchIndex()
	local rows, bars, matches, selected = {}, {}, {}, 1
	local function highlight()
		for i, row in ipairs(rows) do
			local on = i == selected
			tween(row, { BackgroundTransparency = on and 0.1 or 1 }, 0.1)
			if bars[i] then
				bars[i].Visible = on
			end
		end
		local row = rows[selected]
		if row then
			local top = (selected - 1) * (rowH + 2)
			local view = results.AbsoluteWindowSize.Y / math.max(0.05, self:Ratio())
			local canvas = results.CanvasPosition.Y / math.max(0.05, self:Ratio())
			if top < canvas then
				results.CanvasPosition = Vector2.new(0, top * self:Ratio())
			elseif top + rowH > canvas + view then
				results.CanvasPosition = Vector2.new(0, (top + rowH - view + 8) * self:Ratio())
			end
		end
	end
	local function activate(i)
		local m = matches[i]
		if not m then
			return
		end
		sfx("Click")
		self:CloseModal()
		task.delay(0.05, m.Run)
	end
	local function render()
		for _, row in ipairs(rows) do
			row:Destroy()
		end
		table.clear(rows)
		table.clear(bars)
		local q = box.Text
		table.clear(matches)
		for _, item in ipairs(index) do
			-- Names match loosely (letters in order); descriptions only when the words are there.
			local score = fuzzyScore(q, item.Name)
			if q ~= "" and score == 0 and (item.Search or ""):lower():find(q:lower(), 1, true) then
				score = 220
			end
			if score > 0 then
				if item.Kind == "Tab" then
					score += 40
				end
				-- The script's own features come before the menu's settings.
				if item.Settings then
					score *= 0.75
				end
				table.insert(matches, { Item = item, Score = score })
			end
		end
		table.sort(matches, function(a, b)
			return a.Score > b.Score
		end)
		for i = #matches, 41, -1 do
			matches[i] = nil
		end
		for i, m in ipairs(matches) do
			matches[i] = m.Item
		end
		if q == "" then
			-- Show tabs first when nothing is typed.
			local tabs = {}
			for _, item in ipairs(index) do
				if item.Kind == "Tab" then
					table.insert(tabs, item)
				end
			end
			matches = tabs
		end
		for i, item in ipairs(matches) do
			local row = create("TextButton", {
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = "ElementHover",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, rowH),
				LayoutOrder = i,
				ZIndex = 54,
				Parent = results,
			})
			corner(9, row)
			local bar = create("Frame", { Name = "Bar", BackgroundColor3 = "AccentA", Position = UDim2.new(0, 0, 0.5, -9), Size = UDim2.fromOffset(3, 18), Visible = false, ZIndex = 55, Parent = row })
			corner(UDim.new(1, 0), bar)
			gradient(bar, 90)
			bars[i] = bar
			local tile = create("Frame", { BackgroundColor3 = "Element", Position = UDim2.new(0, 10, 0.5, -14), Size = UDim2.fromOffset(28, 28), ZIndex = 55, Parent = row })
			corner(8, tile)
			icon(tile, item.Icon, 15, item.Kind == "Tab" and "AccentA" or "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 56 })
			text({ Parent = row, Text = item.Name, Font = "SemiBold", Size = 14, Pos = UDim2.fromOffset(48, mobile and 6 or 3), Sz = UDim2.new(1, -140, 0, 18), Truncate = true, Z = 55 })
			text({ Parent = row, Text = item.Path, Size = 11, Color = "Dim", Pos = UDim2.fromOffset(48, mobile and 25 or 21), Sz = UDim2.new(1, -140, 0, 14), Truncate = true, Z = 55 })
			text({ Parent = row, Text = item.Kind, Font = "Mono", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0.5), Pos = UDim2.new(1, -12, 0.5, 0), Sz = UDim2.fromOffset(80, 14), Z = 55 })
			row.MouseEnter:Connect(function()
				selected = i
				highlight()
			end)
			row.Activated:Connect(function()
				activate(i)
			end)
			rows[i] = row
		end
		if #matches == 0 then
			local empty = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowH * 2), ZIndex = 54, Parent = results })
			text({ Parent = empty, Text = "Nothing matches \"" .. q .. "\"", Size = 13, Color = "Dim", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Z = 55 })
			table.insert(rows, empty)
		end
		selected = math.clamp(selected, 1, math.max(1, #matches))
		local shown = math.min(math.max(#matches, #matches == 0 and 2 or 0), maxRows)
		local listH = shown * (rowH + 2) + 8
		results.Size = UDim2.new(1, 0, 0, listH)
		tween(card, { Size = UDim2.fromOffset(width, 54 + listH + footerH) }, 0.22)
		highlight()
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		selected = 1
		sfx("Type")
		render()
	end)
	box.FocusLost:Connect(function(enter)
		if enter then
			activate(selected)
		end
	end)
	self.ModalInput = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Down then
			selected = math.min(#matches, selected + 1)
			highlight()
		elseif input.KeyCode == Enum.KeyCode.Up then
			selected = math.max(1, selected - 1)
			highlight()
		end
	end)
	render()
	tween(cardScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
	if not mobile then
		task.defer(function()
			pcall(function()
				box:CaptureFocus()
			end)
		end)
	end
	return { Close = function()
		self:CloseModal()
	end }
end

-- Opens the right tab, unfolds what's folded, scrolls there and flashes it.
function Window:JumpTo(target)
	if not target then
		return
	end
	local section = target.RootSection or target
	local page = section.Page
	if not page then
		return
	end
	local tab = page.Tab
	self:SelectTab(tab, table.find(tab.Pages, page))
	local container = target.Container
	while container do
		if container.Expand then
			container:Expand(true)
		end
		container = container.Container
	end
	if target.Expand and target.Collapsed then
		target:Expand(true)
	end
	task.delay(0.35, function()
		self:ScrollTo(target.Frame)
		task.delay(0.1, function()
			if target.Highlight then
				target:Highlight()
			end
		end)
	end)
end

function Window:ScrollTo(frame, scroll, margin)
	local page = self.CurrentPage
	scroll = scroll or (page and page.Scroll)
	if not scroll or not frame or not frame.Parent then
		return
	end
	task.spawn(function()
		local desired = (margin or 12) * self:Ratio()
		local function offset()
			return frame.AbsolutePosition.Y - scroll.AbsolutePosition.Y
		end
		local start = scroll.CanvasPosition.Y
		local err = offset() - desired
		if math.abs(err) < 3 then
			return
		end
		scroll.CanvasPosition = Vector2.new(0, math.max(0, start + err))
		task.wait()
		local moved = scroll.CanvasPosition.Y - start
		local err2 = offset() - desired
		if math.abs(err2) > 3 and math.abs(moved) > 1 then
			local k = (err - err2) / moved
			if k > 0.05 then
				scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.CanvasPosition.Y + err2 / k))
			end
		end
	end)
end
end
do

-- ======================================================================
-- Sidebar entries: categories and tabs
-- ======================================================================
local TAB_H, CATEGORY_H, CATEGORY_MIN, ENTRY_GAP = 38, 26, 12, 4

function Window:_entryY(target)
	local y = 2
	for _, entry in ipairs(self.Entries) do
		if entry == target then
			return y
		end
		if entry.Frame.Visible then
			y += entry:Height() + ENTRY_GAP
		end
	end
	return y
end

function Window:_moveTabHighlight(instant)
	local tab = self.CurrentTab
	local hl = self.TabHighlight
	if not tab or tab.Hidden then
		hl.Visible = false
		return
	end
	local y = self:_entryY(tab)
	local was = hl.Visible
	hl.Visible = true
	local target = UDim2.fromOffset(10, y)
	if instant or not was then
		hl.Position = target
		hl.Size = UDim2.new(1, -20, 0, TAB_H)
	else
		-- Glide straight to the new tab at its own size (it never covers the tabs in between).
		tween(hl, { Position = target, Size = UDim2.new(1, -20, 0, TAB_H) }, 0.32, Enum.EasingStyle.Quint)
	end
	tween(self.HighlightBar, { Size = UDim2.fromOffset(3, 0) }, 0.08)
	task.delay(0.16, function()
		tween(self.HighlightBar, { Size = UDim2.fromOffset(3, 18) }, 0.35, Enum.EasingStyle.Back)
	end)
end

-- Top bar: where a tab's pill starts and how wide it is.
function Window:_topX(target)
	local x = 14
	for _, entry in ipairs(self.TopEntries) do
		if entry.Tab == target then
			return x, entry.Width
		end
		if entry.Frame.Visible then
			x += entry.Width + 4
		end
	end
	return x, 80
end

function Window:_moveTopHighlight(instant)
	local tab = self.CurrentTab
	local hl = self.TopHighlight
	if not tab or tab.Hidden or not tab.TopPill then
		hl.Visible = false
		return
	end
	local x, w = self:_topX(tab)
	local y = (self.TabsH - 30) / 2
	local was = hl.Visible
	hl.Visible = true
	if instant or not was then
		hl.Position = UDim2.fromOffset(x, y)
		hl.Size = UDim2.fromOffset(w, 30)
	else
		tween(hl, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 30) }, 0.32, Enum.EasingStyle.Quint)
	end
	task.defer(function()
		if self.Nav == "Top" and tab.TopPill.Parent then
			self:_scrollTopInto(tab)
		end
	end)
end

-- Slide the top bar so the picked tab is fully on screen (phones, many tabs).
function Window:_scrollTopInto(tab)
	local scroll = self.TopTabs
	local x, w = self:_topX(tab)
	local view = scroll.AbsoluteSize.X / math.max(0.05, self:Ratio())
	local cx = scroll.CanvasPosition.X
	local target = cx
	if x - 28 < cx then
		target = x - 28
	elseif x + w + 28 > cx + view then
		target = x + w + 28 - view
	end
	target = math.max(0, target)
	if math.abs(target - cx) > 1 then
		tween(scroll, { CanvasPosition = Vector2.new(target, 0) }, 0.3)
	end
end

function Window:Category(name)
	local window = self
	local frame = create("Frame", {
		Name = "Category",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, self.Collapsed and CATEGORY_MIN or CATEGORY_H),
		LayoutOrder = #self.Entries + 1,
		ZIndex = 4,
		Parent = self.TabItems,
	})
	Library._L.static(name)
	local label = text({ Parent = frame, Text = tostring(name):upper(), Font = "Bold", Size = 11, Color = "Dim", Pos = UDim2.fromOffset(6, 8), Sz = UDim2.new(1, -12, 0, 14), Truncate = true, Z = 4 })
	local line = create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.9, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 22, 0, 1), Visible = self.Collapsed, ZIndex = 4, Parent = frame })
	if #self.TopEntries > 0 then
		local holder = create("Frame", { Name = "Divider", BackgroundTransparency = 1, Size = UDim2.fromOffset(9, 30), LayoutOrder = #self.TopEntries + 1, ZIndex = 4, Parent = self.TopItems })
		create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1, 16), BackgroundColor3 = "Stroke", BackgroundTransparency = 0.85, BorderSizePixel = 0, ZIndex = 4, Parent = holder })
		table.insert(self.TopEntries, { Kind = "Divider", Frame = holder, Width = 9 })
	end
	local entry = { Kind = "Category", Frame = frame, Name = name }
	function entry:Height()
		return window.Collapsed and CATEGORY_MIN or CATEGORY_H
	end
	function entry:SetCollapsed(collapsed, instant)
		tween(frame, { Size = UDim2.new(1, 0, 0, collapsed and CATEGORY_MIN or CATEGORY_H) }, instant and 0 or 0.3)
		label.Visible = not collapsed
		line.Visible = collapsed
	end
	table.insert(self.Entries, entry)
	return entry
end
Window.AddCategory = Window.Category
Window.Divider = Window.Category

-- ======================================================================
-- Pages
-- ======================================================================
local function newPage(window, tab, name)
	local scroll = create("ScrollingFrame", {
		Name = "Page_" .. tostring(name),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "AccentA",
		ScrollBarImageTransparency = 0.35,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		ZIndex = 2,
		Parent = window.Pages,
	})
	padding(scroll, 6, 16, 18, 16)
	list(scroll, 12)
	local full = create("Frame", { Name = "Full", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2, Parent = scroll })
	list(full, 12)
	local columns = create("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 2, Parent = scroll })
	list(columns, 12, Enum.FillDirection.Horizontal)
	local two = window.TwoColumns ~= false
	local left = create("Frame", { Name = "Left", BackgroundTransparency = 1, Size = two and UDim2.new(0.5, -6, 0, 0) or UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2, Parent = columns })
	list(left, 12)
	local right = create("Frame", { Name = "Right", BackgroundTransparency = 1, Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = two, ZIndex = 2, Parent = columns })
	list(right, 12)
	Library._L.static(name)
	local page = { Name = tostring(name), Scroll = scroll, Full = full, Left = left, Right = right, Sections = {}, Tab = tab, Window = window, Order = 0 }
	table.insert(tab.Pages, page)
	return page
end

-- ======================================================================
-- Tabs
-- ======================================================================
function Window:Tab(opts)
	if type(opts) == "string" then
		opts = { Name = opts }
	end
	opts = opts or {}
	local window = self
	local tab = setmetatable({
		Name = tostring(opts.Name or opts.Title or "Tab"),
		Description = opts.Description or opts.Desc or "",
		IconName = opts.Icon,
		Pages = {},
		Window = window,
		Kind = "Tab",
	}, Tab)
	Library._L.static(tab.Name, tab.Description)
	local button = create("TextButton", {
		Name = "Tab_" .. tab.Name,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.new(1, 0, 0, TAB_H),
		BackgroundColor3 = "Element",
		BackgroundTransparency = 1,
		LayoutOrder = #self.Entries + 1,
		ZIndex = 4,
		Parent = self.TabItems,
	})
	corner(10, button)
	local img, hasIcon = icon(button, opts.Icon or "layout-grid", 18, "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 13, 0.5, 0), ZIndex = 5 })
	local iconGradient = Instance.new("UIGradient")
	iconGradient.Rotation = 45
	Gradients[iconGradient] = { "AccentA", "AccentB" }
	iconGradient.Color = accentSequence()
	iconGradient.Enabled = false
	iconGradient.Parent = img
	local letter
	if not hasIcon then
		img.Visible = false
		letter = text({ Parent = button, Text = tab.Name:sub(1, 1):upper(), Font = "Bold", Size = 15, Color = "SubText", XAlign = Enum.TextXAlignment.Center, Pos = UDim2.new(0, 12, 0.5, -9), Sz = UDim2.fromOffset(20, 18), Z = 5 })
	end
	local label = text({ Parent = button, Text = tab.Name, Font = "SemiBold", Size = 14, Color = "SubText", Pos = UDim2.new(0, 42, 0.5, -9), Sz = UDim2.new(1, -50, 0, 18), Truncate = true, Z = 5 })
	label.Visible = not self.Collapsed
	local badge = create("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "AccentA",
		Text = "",
		FontFace = "Bold",
		TextSize = 11,
		TextColor3 = "OnAccent",
		Visible = false,
		ZIndex = 6,
		Parent = button,
	})
	corner(UDim.new(1, 0), badge)
	padding(badge, 0, 6, 0, 6)
	local lock = icon(button, "lock", 13, "Dim", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Visible = false, ZIndex = 6 })
	local scale = create("UIScale", { Parent = img })
	tab.Button, tab.Label, tab.Icon, tab.IconGradient, tab.Letter, tab.BadgeLabel, tab.LockIcon, tab.Frame = button, label, img, iconGradient, letter, badge, lock, button

	-- The same tab as a pill in the top bar.
	local pillIconX = 12
	local pillW = math.floor(measure(tab.Name, 13).X + (hasIcon and 44 or 26))
	local pill = create("TextButton", {
		Name = "TopTab_" .. tab.Name,
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(pillW, 30),
		LayoutOrder = #self.TopEntries + 1,
		ZIndex = 5,
		Parent = self.TopItems,
	})
	local pillIcon = icon(pill, opts.Icon or "layout-grid", 15, "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, pillIconX, 0.5, 0), Visible = hasIcon, ZIndex = 6 })
	local pillGradient = Instance.new("UIGradient")
	pillGradient.Rotation = 45
	Gradients[pillGradient] = { "AccentA", "AccentB" }
	pillGradient.Color = accentSequence()
	pillGradient.Enabled = false
	pillGradient.Parent = pillIcon
	local pillLabel = text({ Parent = pill, Text = tab.Name, Font = "SemiBold", Size = 13, Color = "SubText", Pos = UDim2.fromOffset(hasIcon and 33 or 13, 0), Sz = UDim2.new(1, -(hasIcon and 33 or 13), 1, 0), Z = 6 })
	local pillDot = create("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(hasIcon and 25 or 8, 8), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = "AccentA", Visible = false, ZIndex = 7, Parent = pill })
	corner(UDim.new(1, 0), pillDot)
	stroke(pillDot, 0, 1.5, "Background")
	local pillScale = create("UIScale", { Parent = pillIcon })
	local topEntry = { Kind = "Tab", Tab = tab, Frame = pill, Width = pillW }
	table.insert(self.TopEntries, topEntry)
	tab.TopPill, tab.TopIcon, tab.TopLabel, tab.TopGradient, tab.TopDot, tab.TopEntry, tab.HasIcon = pill, pillIcon, pillLabel, pillGradient, pillDot, topEntry, hasIcon

	function tab:Height()
		return TAB_H
	end
	function tab:SetCollapsed(collapsed)
		label.Visible = not collapsed
		if self.BadgeText then
			if collapsed then
				badge.Text = ""
				badge.Size = UDim2.fromOffset(8, 8)
				badge.AutomaticSize = Enum.AutomaticSize.None
				badge.AnchorPoint = Vector2.new(0.5, 0.5)
				badge.Position = UDim2.new(0, 33, 0, 9)
			else
				badge.Text = self.BadgeText
				badge.AutomaticSize = Enum.AutomaticSize.X
				badge.Size = UDim2.fromOffset(0, 18)
				badge.AnchorPoint = Vector2.new(1, 0.5)
				badge.Position = UDim2.new(1, -8, 0.5, 0)
			end
		end
	end

	local function paintTab(smooth)
		local selected = window.CurrentTab == tab
		paint(label, { TextColor3 = selected and Theme.Text or Theme.SubText }, smooth, 0.2)
		paint(pillLabel, { TextColor3 = selected and Theme.Text or Theme.SubText }, smooth, 0.2)
		iconGradient.Enabled = selected
		pillGradient.Enabled = selected
		paint(img, { ImageColor3 = selected and Color3.new(1, 1, 1) or Theme.SubText }, smooth, 0.2)
		paint(pillIcon, { ImageColor3 = selected and Color3.new(1, 1, 1) or Theme.SubText }, smooth, 0.2)
		if letter then
			paint(letter, { TextColor3 = selected and Theme.AccentA or Theme.SubText }, smooth, 0.2)
		end
		paint(button, { BackgroundTransparency = 1 }, smooth, 0.2)
	end
	tab.Paint = paintTab
	painter(function()
		paintTab(false)
	end)

	button.MouseEnter:Connect(function()
		sfx("Hover")
		if window.CurrentTab ~= tab then
			tween(button, { BackgroundTransparency = 0.6 }, 0.15)
			tween(label, { TextColor3 = Theme.Text }, 0.15)
			tween(img, { ImageColor3 = Theme.Text }, 0.15)
		end
		tween(scale, { Scale = 1.12 }, 0.2, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		if window.CurrentTab ~= tab then
			paintTab(true)
		end
		tween(scale, { Scale = 1 }, 0.2)
	end)
	local function activate(source)
		if tab.Locked then
			shake(source)
			sfx("Error")
			Library:Notify({ Title = tab.Name .. " is locked", Content = tab.LockReason or "This tab isn't available right now.", Type = "Warning", Duration = 3 })
			return
		end
		window:SelectTab(tab)
	end
	button.Activated:Connect(function()
		activate(button)
	end)
	pill.Activated:Connect(function()
		activate(pillIcon)
	end)
	pill.MouseEnter:Connect(function()
		sfx("Hover")
		if window.CurrentTab ~= tab then
			tween(pillLabel, { TextColor3 = Theme.Text }, 0.15)
			tween(pillIcon, { ImageColor3 = Theme.Text }, 0.15)
		end
		tween(pillScale, { Scale = 1.14 }, 0.2, Enum.EasingStyle.Back)
	end)
	pill.MouseLeave:Connect(function()
		if window.CurrentTab ~= tab then
			paintTab(true)
		end
		tween(pillScale, { Scale = 1 }, 0.2)
	end)
	attachTooltip(pill, function()
		return tab.Description ~= "" and tab.Description or nil
	end)
	attachTooltip(button, function()
		if window.Collapsed then
			return tab.Name .. (tab.Description ~= "" and ("\n<font color=\"#" .. toHex(Theme.SubText) .. "\">" .. tab.Description .. "</font>") or "")
		end
		return nil
	end)

	table.insert(self.Tabs, tab)
	table.insert(self.Entries, tab)
	if opts.Badge then
		tab:SetBadge(opts.Badge)
	end
	if opts.Locked then
		tab:SetLocked(true, opts.LockReason)
	end
	-- The first tab (or the one you had open last time) opens by itself.
	task.defer(function()
		if window.CurrentTab then
			return
		end
		local pick = window.Tabs[1]
		for _, t in ipairs(window.Tabs) do
			if t.Name == window.State.Tab and not t.Locked then
				pick = t
			end
		end
		if pick then
			window:SelectTab(pick)
		end
	end)
	return tab
end
Window.AddTab = Window.Tab
Window.CreateTab = Window.Tab

function Tab:SetBadge(value)
	local tab = rawget(self, "Tab") or self
	if value == nil or value == false or value == 0 or value == "" then
		tab.BadgeText = nil
		tab.BadgeLabel.Visible = false
		tab.TopDot.Visible = false
		return
	end
	tab.BadgeText = tostring(value)
	tab.BadgeLabel.Visible = true
	tab.TopDot.Visible = true
	tab:SetCollapsed(tab.Window.Collapsed)
	tab.BadgeLabel.Size = tab.Window.Collapsed and UDim2.fromOffset(0, 0) or UDim2.fromOffset(0, 0)
	tween(tab.BadgeLabel, { Size = tab.Window.Collapsed and UDim2.fromOffset(8, 8) or UDim2.fromOffset(0, 18) }, 0.35, Enum.EasingStyle.Back)
end

function Tab:SetLocked(locked, reason)
	local tab = rawget(self, "Tab") or self
	tab.Locked = locked == true
	tab.LockReason = reason
	tab.LockIcon.Visible = tab.Locked and not tab.BadgeText
	tab.Label.TextTransparency = tab.Locked and 0.45 or 0
	tab.Icon.ImageTransparency = tab.Locked and 0.45 or 0
	tab.TopLabel.TextTransparency = tab.Locked and 0.45 or 0
	setIcon(tab.TopIcon, tab.Locked and "lock" or (tab.IconName or "layout-grid"))
end

function Tab:SetName(name)
	local tab = rawget(self, "Tab") or self
	tab.Name = tostring(name)
	tab.Label.Text = tab.Name
	tab.TopLabel.Text = tab.Name
	tab.TopEntry.Width = math.floor(measure(tab.Name, 13).X + (tab.HasIcon and 44 or 26))
	tab.TopPill.Size = UDim2.fromOffset(tab.TopEntry.Width, 30)
	tab.Window:_moveTopHighlight(true)
	if tab.Window.CurrentTab == tab then
		tab.Window.CrumbTitle.Text = tab.Name
	end
end

function Tab:SetIcon(name)
	local tab = rawget(self, "Tab") or self
	tab.IconName = name
	setIcon(tab.Icon, name)
	setIcon(tab.TopIcon, name)
end

function Tab:SetDescription(value)
	local tab = rawget(self, "Tab") or self
	tab.Description = tostring(value or "")
	if tab.Window.CurrentTab == tab then
		tab.Window.PageDesc.Text = tab.Description
	end
end

function Tab:SetVisible(visible)
	local tab = rawget(self, "Tab") or self
	tab.Hidden = not visible
	tab.Button.Visible = visible
	tab.TopPill.Visible = visible
	tab.Window:_moveTabHighlight(true)
	tab.Window:_moveTopHighlight(true)
end

function Tab:Select()
	local tab = rawget(self, "Tab") or self
	local page = rawget(self, "Page")
	tab.Window:SelectTab(tab, page and table.find(tab.Pages, page) or nil)
end

function Window:SelectTab(tab, pageIndex)
	if not tab then
		return
	end
	local previous = self.CurrentTab
	local changed = previous ~= tab
	if changed then
		sfx("Tab")
	end
	self.CurrentTab = tab
	if previous and previous ~= tab then
		previous.Paint(true)
	end
	tab.Paint(true)
	self:_moveTabHighlight(previous == nil)
	self:_moveTopHighlight(previous == nil)
	-- Keep the picked tab in view when the list scrolls.
	task.defer(function()
		local scroll = self.TabScroll
		local ratio = self:Ratio()
		local top = tab.Button.AbsolutePosition.Y - scroll.AbsolutePosition.Y
		local bottom = top + tab.Button.AbsoluteSize.Y
		if top < 0 or bottom > scroll.AbsoluteSize.Y then
			self:ScrollTo(tab.Button, scroll, 8 / math.max(0.05, ratio) * ratio)
		end
	end)
	-- Header: icon, name and the sub page crumb.
	if setIcon(self.CrumbIcon, tab.IconName or "layout-grid") then
		self.CrumbIcon.Visible = true
	else
		self.CrumbIcon.Visible = false
	end
	self.CrumbTitle.Text = tab.Name
	self.PageDesc.Text = tab.Description ~= "" and tab.Description or self.Subtitle
	if changed then
		self.CrumbTitle.TextTransparency = 1
		self.PageDesc.TextTransparency = 1
		tween(self.CrumbTitle, { TextTransparency = 0 }, 0.3)
		tween(self.PageDesc, { TextTransparency = 0 }, 0.4)
	end
	if #tab.Pages == 0 then
		-- Placeholder page; the first SubTab added later takes it over.
		newPage(self, tab, tab.Name).Auto = true
	end
	-- Sub page pills.
	for _, c in ipairs(self.SubPills:GetChildren()) do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local showBar = #tab.Pages > 1
	self.SubBar.Visible = showBar
	local headerH = self.Nav == "Top" and 0 or HEADER_H
	local barY = headerH + (self.Nav == "Top" and 10 or 0)
	self.SubBar.Position = UDim2.fromOffset(16, barY)
	local top = showBar and (barY + 42) or (headerH + (self.Nav == "Top" and 4 or 0))
	self.Pages.Position = UDim2.fromOffset(0, top)
	self.Pages.Size = UDim2.new(1, 0, 1, -top)
	if showBar then
		-- Pill widths come from the text so the highlight can slide to exact spots.
		local x = 4
		for i, page in ipairs(tab.Pages) do
			local width = math.floor(measure(page.Name, 13).X + 30)
			local pill = create("TextButton", {
				Name = "Pill" .. i,
				AutoButtonColor = false,
				Text = "",
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(width, 26),
				LayoutOrder = i,
				ZIndex = 5,
				Parent = self.SubPills,
			})
			local pillLabel = text({ Parent = pill, Text = page.Name, Font = "SemiBold", Size = 13, Color = "SubText", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Z = 6 })
			page.Pill, page.PillLabel, page.PillX, page.PillWidth = pill, pillLabel, x, width
			x += width + 4
			pill.MouseEnter:Connect(function()
				if self.CurrentPage ~= page then
					tween(pillLabel, { TextColor3 = Theme.Text }, 0.15)
				end
			end)
			pill.MouseLeave:Connect(function()
				if self.CurrentPage ~= page then
					tween(pillLabel, { TextColor3 = Theme.SubText }, 0.15)
				end
			end)
			pill.Activated:Connect(function()
				if self.CurrentPage ~= page then
					sfx("Click")
				end
				self:SelectPage(tab, i)
			end)
		end
	end
	self:SelectPage(tab, pageIndex or tab.LastPage or 1, previous ~= tab and previous or nil)
	if changed then
		self:SaveState()
	end
end

function Window:SelectPage(tab, index, fromTab)
	local page = tab.Pages[index] or tab.Pages[1]
	index = table.find(tab.Pages, page) or 1
	local previous = self.CurrentPage
	tab.LastPage = index
	for _, t in ipairs(self.Tabs) do
		for _, p in ipairs(t.Pages) do
			if p ~= page then
				p.Scroll.Visible = false
			end
		end
	end
	self.CurrentPage = page
	page.Scroll.Visible = true
	-- Slide in: up/down between tabs, sideways between sub pages.
	if previous ~= page then
		local offset
		if fromTab then
			local a = table.find(self.Tabs, fromTab) or 0
			local b = table.find(self.Tabs, tab) or 0
			offset = UDim2.fromOffset(0, b >= a and 22 or -22)
		elseif previous and previous.Tab == tab then
			local a = table.find(tab.Pages, previous) or 0
			offset = UDim2.fromOffset(index >= a and 28 or -28, 0)
		else
			offset = UDim2.fromOffset(0, 18)
		end
		page.Scroll.Position = offset
		tween(page.Scroll, { Position = UDim2.fromOffset(0, 0) }, 0.42)
	end
	local hasCrumb = #tab.Pages > 1
	self.CrumbSep.Visible = hasCrumb
	self.CrumbSub.Visible = hasCrumb
	self.CrumbSub.Text = hasCrumb and page.Name or ""
	for _, p in ipairs(tab.Pages) do
		if p.PillLabel then
			tween(p.PillLabel, { TextColor3 = p == page and Theme.Text or Theme.SubText }, 0.2)
		end
	end
	if page.Pill then
		local target = { Position = UDim2.fromOffset(page.PillX, 4), Size = UDim2.fromOffset(page.PillWidth, 26) }
		if fromTab or not previous or previous.Tab ~= tab then
			setProps(self.SubHighlight, target)
		else
			tween(self.SubHighlight, target, 0.38, Enum.EasingStyle.Back)
		end
	end
end

function Tab:SubTab(opts)
	if type(opts) == "string" then
		opts = { Name = opts }
	end
	opts = opts or {}
	local tab = rawget(self, "Tab") or self
	local name = opts.Name or opts.Title or ("Page " .. (#tab.Pages + 1))
	local page
	local first = tab.Pages[1]
	if #tab.Pages == 1 and first.Auto and #first.Sections == 0 then
		first.Auto = nil
		first.Name = tostring(name)
		Library._L.static(first.Name)
		page = first
	else
		page = newPage(tab.Window, tab, name)
	end
	page.Icon = opts.Icon
	local sub = setmetatable({ Page = page, Window = tab.Window, Tab = tab, Kind = "Page", Name = page.Name }, Tab)
	if tab.Window.CurrentTab == tab then
		tab.Window:SelectTab(tab, tab.LastPage)
	end
	return sub
end
Tab.AddPage = Tab.SubTab
Tab.AddSubTab = Tab.SubTab

local function pageOf(self)
	local tab = rawget(self, "Tab") or self
	local page = rawget(self, "Page")
	if not page then
		page = tab.Pages[1] or newPage(tab.Window, tab, tab.Name)
		self.Page = page
	end
	return tab, page
end

-- ======================================================================
-- Sections
-- ======================================================================
-- Header: icon, name, an optional line of text, and a divider across the whole card.
local function sectionHeader(section, opts, parent)
	local hasDesc = opts.Description ~= nil
	local headH = hasDesc and 36 or 20
	section.HeadH = headH
	local head = create("TextButton", {
		Name = "Header",
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, headH + 11),
		LayoutOrder = 0,
		ZIndex = 3,
		Parent = parent,
	})
	local x = 2
	if opts.Icon then
		local img, ok = icon(head, opts.Icon, 15, Color3.new(1, 1, 1), { Position = UDim2.fromOffset(2, 2), ZIndex = 3 })
		if ok then
			gradient(img, 45)
			x = 24
		else
			img:Destroy()
		end
	end
	local rightPad = opts.Collapsible and 30 or 4
	Library._L.static(section.Name, opts.Description)
	local title = text({ Parent = head, Text = section.Name, Font = "SemiBold", Size = 14, Pos = UDim2.fromOffset(x, 1), Sz = UDim2.new(1, -x - rightPad - 70, 0, 18), Truncate = true, Z = 3 })
	local desc
	if hasDesc then
		desc = text({ Parent = head, Text = tostring(opts.Description), Color = "SubText", Size = 12, Pos = UDim2.fromOffset(2, 19), Sz = UDim2.new(1, -rightPad - 4, 0, 15), Truncate = true, Z = 3 })
	end
	section.HeadDivider = create("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -12, 1, 0),
		Size = UDim2.new(1, 24, 0, 1),
		BackgroundColor3 = "Stroke",
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = head,
	})
	local badge = create("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -rightPad, 0, 2),
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Element",
		Text = "",
		FontFace = "SemiBold",
		TextSize = 11,
		TextColor3 = "SubText",
		Visible = false,
		ZIndex = 4,
		Parent = head,
	})
	corner(UDim.new(1, 0), badge)
	padding(badge, 0, 8, 0, 8)
	local chevron
	if opts.Collapsible then
		chevron = icon(head, "chevron-down", 16, "SubText", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2), ZIndex = 4 })
	end
	return head, title, desc, badge, chevron
end

local function newContainer(window, page, frame, parent, root)
	local container = setmetatable({
		Window = window,
		Page = page,
		Frame = frame,
		Elements = {},
		Count = 0,
		Container = parent,
		Kind = "Group",
	}, Section)
	container.Root = root or container
	container.RootSection = container.Root
	return container
end

function Tab:Section(opts)
	if type(opts) == "string" then
		opts = { Name = opts }
	end
	opts = opts or {}
	local tab, page = pageOf(self)
	local window = tab.Window
	page.Order += 1
	local side = opts.Side == "Right" and "Right" or (opts.Side == "Full" or opts.Full) and "Full" or "Left"
	if opts.Side == nil and not opts.Full then
		-- Alternate sides when you don't pick one.
		local left, right = 0, 0
		for _, s in ipairs(page.Sections) do
			if s.Side == "Left" then
				left += 1
			elseif s.Side == "Right" then
				right += 1
			end
		end
		side = right < left and "Right" or "Left"
	end
	local parent = side == "Full" and page.Full or ((side == "Right" and window.TwoColumns ~= false) and page.Right or page.Left)
	local frame = create("Frame", {
		Name = "Section_" .. tostring(opts.Name or ""),
		BackgroundColor3 = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = page.Order,
		ZIndex = 2,
		Parent = parent,
	})
	local plain = opts.Plain == true
	local frameStroke
	if plain then
		frame.BackgroundTransparency = 1
		unbind(frame, "BackgroundColor3")
	else
		-- Glass card: see-through, with an edge that is brighter at the top.
		glass(frame, 0, true)
		corner(12, frame)
		frameStroke = stroke(frame, 0.93)
		Library._GlassStrokes[frameStroke] = 0.93
		if Settings.Glass then
			frameStroke.Transparency = 0.8
		end
		padding(frame, 12, 12, 12, 12)
	end
	list(frame, 6)
	local body = create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		LayoutOrder = 1,
		ZIndex = 2,
		Parent = frame,
	})
	local bodyLayout = list(body, 4)
	local section = newContainer(window, page, body, nil, nil)
	section.Kind = "Section"
	section.Name = tostring(opts.Name or opts.Title or "")
	section.Side = side
	section.Shell = frame
	section.Body = body
	section.BodyLayout = bodyLayout
	section.Tab = tab
	section.IconName = opts.Icon
	section.AllElements = {}
	section.CardStroke = frameStroke
	section.Collapsible = opts.Collapsible == true
	section.Collapsed = false
	if section.Name ~= "" or opts.Icon then
		local head, title, desc, badge, chevron = sectionHeader(section, opts, frame)
		section.HeaderFrame, section.TitleLabel, section.DescLabel, section.BadgeLabel, section.Chevron = head, title, desc, badge, chevron
		if section.Collapsible then
			head.Activated:Connect(function()
				sfx("Click")
				section:Expand(section.Collapsed)
			end)
			head.MouseEnter:Connect(function()
				tween(chevron, { ImageColor3 = Theme.Text }, 0.15)
			end)
			head.MouseLeave:Connect(function()
				tween(chevron, { ImageColor3 = Theme.SubText }, 0.15)
			end)
		end
		if opts.Badge then
			section:SetBadge(opts.Badge)
		end
	end
	-- Sections keep their real frame in .Frame for layout moves, and put elements in the body.
	section.Frame = frame
	section.ElementParent = body
	table.insert(page.Sections, section)
	if opts.Collapsed then
		section:Expand(false, true)
	end
	return section
end
Tab.AddSection = Tab.Section
Tab.CreateSection = Tab.Section
function Tab:LeftSection(opts)
	opts = type(opts) == "string" and { Name = opts } or (opts or {})
	opts.Side = "Left"
	return self:Section(opts)
end
function Tab:RightSection(opts)
	opts = type(opts) == "string" and { Name = opts } or (opts or {})
	opts.Side = "Right"
	return self:Section(opts)
end
Tab.AddLeftGroupbox = Tab.LeftSection
Tab.AddRightGroupbox = Tab.RightSection

-- Fold or unfold a section (or a sub-settings group).
function Section:Expand(open, instant)
	if open == not self.Collapsed and not instant then
		return
	end
	local body = self.Body or self.Frame
	local layout = self.BodyLayout
	self.Collapsed = not open
	if self.Chevron then
		tween(self.Chevron, { Rotation = open and 0 or -90 }, instant and 0 or 0.3)
	end
	if self.HeadDivider and self.HeaderFrame then
		local t = instant and 0 or 0.25
		tween(self.HeadDivider, { BackgroundTransparency = open and 0.9 or 1 }, t)
		tween(self.HeaderFrame, { Size = UDim2.new(1, 0, 0, self.HeadH + (open and 11 or 0)) }, t)
	end
	local ratio = self.Window:Ratio()
	local contentH = layout and (layout.AbsoluteContentSize.Y / ratio) or 0
	if contentH <= 0 then
		contentH = 0
		for _, e in ipairs(self.Elements) do
			if e.Frame.Visible then
				contentH += (e.Height or 40) + 4
			end
		end
	end
	self.ExpandToken = (self.ExpandToken or 0) + 1
	local token = self.ExpandToken
	if instant or not Settings.Animations then
		body.AutomaticSize = open and Enum.AutomaticSize.Y or Enum.AutomaticSize.None
		body.Size = UDim2.new(1, 0, 0, 0)
		body.Visible = open
		return
	end
	if open then
		body.Visible = true
		body.AutomaticSize = Enum.AutomaticSize.None
		body.Size = UDim2.new(1, 0, 0, 0)
		tween(body, { Size = UDim2.new(1, 0, 0, contentH) }, 0.32)
		task.delay(0.33, function()
			if self.ExpandToken == token and not self.Collapsed then
				body.AutomaticSize = Enum.AutomaticSize.Y
				body.Size = UDim2.new(1, 0, 0, 0)
			end
		end)
	else
		body.AutomaticSize = Enum.AutomaticSize.None
		body.Size = UDim2.new(1, 0, 0, contentH)
		tween(body, { Size = UDim2.new(1, 0, 0, 0) }, 0.28)
		task.delay(0.29, function()
			if self.ExpandToken == token and self.Collapsed then
				body.Visible = false
			end
		end)
	end
end

function Section:Collapse()
	self:Expand(false)
end

function Section:SetBadge(value)
	local badge = self.BadgeLabel
	if not badge then
		return
	end
	badge.Visible = value ~= nil and value ~= false and value ~= ""
	badge.Text = tostring(value or "")
end

function Section:SetName(name)
	self.Name = tostring(name)
	if self.TitleLabel then
		self.TitleLabel.Text = self.Name
	end
end
Section.SetTitle = Section.SetName

function Section:SetVisible(visible)
	local frame = self.Shell or self.Frame
	frame.Visible = visible
	self.Hidden = not visible
end

function Section:Highlight()
	local s = self.CardStroke
	if not s then
		return
	end
	s.Color = Theme.AccentA
	s.Transparency = 0.1
	s.Thickness = 1.5
	tween(s, { Transparency = 0.93 }, 1.4, Enum.EasingStyle.Quad)
	task.delay(1.4, function()
		s.Thickness = 1
		s.Color = Theme.Stroke
	end)
end

-- A group inside a section: indent, own title, or show it only when something is on.
function Section:Group(opts)
	opts = type(opts) == "string" and { Name = opts } or (opts or {})
	self.Count += 1
	local frame = create("Frame", {
		Name = "Group",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self.Count,
		ClipsDescendants = true,
		Parent = self.ElementParent or self.Frame,
	})
	local inner = create("Frame", { Name = "Inner", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame })
	local layout = list(inner, 4)
	if opts.Indent ~= false and (opts.DependsOn or opts.Indent) then
		padding(inner, 0, 0, 0, 12)
		local line = create("Frame", { Name = "Line", BackgroundColor3 = "AccentA", BackgroundTransparency = 0.6, BorderSizePixel = 0, Position = UDim2.fromOffset(3, 4), Size = UDim2.new(0, 2, 1, -8), Parent = frame })
		corner(UDim.new(1, 0), line)
		gradient(line, 90)
	end
	if opts.Name then
		text({ Parent = inner, Text = tostring(opts.Name), Font = "SemiBold", Size = 12, Color = "SubText", Height = 16, Order = 0 })
	end
	local group = newContainer(self.Window, self.Page, inner, self, self.Root)
	group.Kind = "Group"
	group.Shell = frame
	group.Body = frame
	group.BodyLayout = layout
	group.Name = opts.Name and tostring(opts.Name) or ""
	group.Collapsed = false
	group.Height = 0
	if opts.DependsOn then
		group.Dependent = true
		local target, want = opts.DependsOn, opts.Value
		if want == nil then
			want = true
		end
		local function check()
			local v = target.Value
			local ok
			if type(want) == "function" then
				ok = want(v)
			elseif type(v) == "table" then
				ok = table.find(v, want) ~= nil
			else
				ok = v == want
			end
			group:Expand(ok == true)
		end
		target:OnChanged(check)
		local v = target.Value
		local start
		if type(want) == "function" then
			start = want(v)
		elseif type(v) == "table" then
			start = table.find(v, want) ~= nil
		else
			start = v == want
		end
		group:Expand(start == true, true)
	end
	return group
end
Section.DependencyBox = Section.Group
Section.AddDependencyBox = Section.Group

-- ======================================================================
-- Tab boxes: a section with its own little tabs
-- ======================================================================
function Tab:TabBox(opts)
	opts = type(opts) == "string" and { Name = opts } or (opts or {})
	-- The little tabs are the card's header: pills sized to their text, a highlight that
	-- slides between them and a divider underneath.
	local section = self:Section({ Side = opts.Side })
	section.Name = tostring(opts.Name or "")
	local window = section.Window
	local pillH = window.Mobile and 32 or 28
	local head = create("Frame", { Name = "TabHeader", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, pillH + 11), LayoutOrder = 0, ZIndex = 3, Parent = section.Frame })
	create("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -12, 1, 0),
		Size = UDim2.new(1, 24, 0, 1),
		BackgroundColor3 = "Stroke",
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = head,
	})
	local bar = create("ScrollingFrame", {
		Name = "TabBar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		Size = UDim2.new(1, 0, 0, pillH),
		ZIndex = 3,
		Parent = head,
	})
	local hl = create("Frame", { Name = "Highlight", BackgroundColor3 = "Element", BackgroundTransparency = 0.35, Size = UDim2.fromOffset(60, pillH), Visible = false, ZIndex = 3, Parent = bar })
	corner(8, hl)
	stroke(hl, 0.84)
	local items = create("Frame", { Name = "Items", BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4, Parent = bar })
	list(items, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local box = { Section = section, Tabs = {}, Bar = head }
	local function pillX(entry)
		local x = 0
		for _, t in ipairs(box.Tabs) do
			if t == entry then
				return x
			end
			x += t.Width + 4
		end
		return x
	end
	local function layout(animate)
		local current = box.Current
		if not current then
			hl.Visible = false
			return
		end
		local target = { Position = UDim2.fromOffset(pillX(current), 0), Size = UDim2.fromOffset(current.Width, pillH) }
		hl.Visible = true
		if animate then
			tween(hl, target, 0.3, Enum.EasingStyle.Back)
		else
			setProps(hl, target)
		end
	end
	local function selectBox(entry)
		local animate = box.Current ~= nil
		for _, t in ipairs(box.Tabs) do
			t.Frame.Visible = t == entry
			tween(t.Label, { TextColor3 = t == entry and Theme.Text or Theme.SubText }, 0.15)
		end
		box.Current = entry
		layout(animate)
	end
	function box:Tab(name)
		name = type(name) == "table" and (name.Name or name.Title) or tostring(name)
		Library._L.static(name)
		local width = math.floor(measure(name, 13).X + 28)
		local pill = create("TextButton", { Name = "Pill_" .. name, AutoButtonColor = false, Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, pillH), LayoutOrder = #self.Tabs + 1, ZIndex = 4, Parent = items })
		local label = text({ Parent = pill, Text = name, Font = "SemiBold", Size = 13, Color = "SubText", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Z = 5 })
		local frame = create("Frame", { Name = "Box_" .. name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = false, Parent = section.Body })
		list(frame, 4)
		local container = newContainer(window, section.Page, frame, section, section)
		container.Name = name
		local entry = { Pill = pill, Label = label, Frame = frame, Container = container, Width = width }
		section._boxLayout = function()
			for _, t in ipairs(box.Tabs) do
				t.Width = math.floor(measure(t.Container.Name, 13).X + 28)
				t.Pill.Size = UDim2.fromOffset(t.Width, pillH)
			end
			layout(false)
		end
		container.Expand = function()
			selectBox(entry)
		end
		table.insert(self.Tabs, entry)
		pill.MouseEnter:Connect(function()
			if box.Current ~= entry then
				tween(label, { TextColor3 = Theme.Text }, 0.12)
			end
		end)
		pill.MouseLeave:Connect(function()
			if box.Current ~= entry then
				tween(label, { TextColor3 = Theme.SubText }, 0.12)
			end
		end)
		pill.Activated:Connect(function()
			if box.Current ~= entry then
				sfx("Click")
			end
			selectBox(entry)
		end)
		if #self.Tabs == 1 then
			selectBox(entry)
		else
			layout(false)
		end
		return container
	end
	box.AddTab = box.Tab
	return box
end
Tab.AddTabbox = Tab.TabBox
Tab.AddLeftTabbox = function(self, name)
	return self:TabBox({ Name = name, Side = "Left" })
end
Tab.AddRightTabbox = function(self, name)
	return self:TabBox({ Name = name, Side = "Right" })
end
end
local Element, recentLongPress, newElement, register, hitbox, rightGroup, reserve
do

-- ======================================================================
-- Elements: what every element shares
-- ======================================================================
Element = {}
Element.__index = Element
Library.ElementClass = Element
Library.FlagChanged = Signal.new()

local function deepCopy(v)
	if typeof(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in pairs(v) do
		t[k] = deepCopy(x)
	end
	return t
end

function recentLongPress()
	return os.clock() - (Context.LongPressAt or 0) < 0.8
end

function newElement(container, kind, opts, height)
	opts = opts or {}
	local window = container.Window
	container.Count += 1
	local base = window.RowHeight
	local description = opts.Description or opts.Desc
	if description == "" then
		description = nil
	end
	local top = description and base + 16 or base
	local h = height and (height + (top - base)) or top
	-- Rows are flat: no box until you hover them or open them.
	local frame = create("Frame", {
		Name = kind .. "_" .. tostring(opts.Name or opts.Title or opts.Text or ""),
		Size = UDim2.new(1, 0, 0, h),
		BackgroundColor3 = "ElementHover",
		BackgroundTransparency = 1,
		LayoutOrder = container.Count,
		ClipsDescendants = true,
		Parent = container.ElementParent or container.Frame,
	})
	corner(8, frame)
	local s = stroke(frame, 1)
	local indicator = create("Frame", {
		Name = "Indicator",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0, top / 2),
		Size = UDim2.fromOffset(2, 0),
		BackgroundColor3 = "AccentA",
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = frame,
	})
	corner(UDim.new(1, 0), indicator)
	gradient(indicator, 90)
	local name = tostring(opts.Name or opts.Title or opts.Text or "")
	local title = text({
		Parent = frame,
		Name = "Title",
		Text = name,
		Font = "SemiBold",
		Size = 14,
		Rich = true,
		Pos = UDim2.fromOffset(12, description and 8 or (base - 18) / 2),
		Sz = UDim2.new(1, -24, 0, 18),
		Truncate = true,
		Z = 2,
	})
	local desc
	Library._L.static(name, description and tostring(description))
	if description then
		desc = text({ Parent = frame, Name = "Description", Text = tostring(description), Color = "SubText", Size = 12, Rich = true, Pos = UDim2.fromOffset(12, 27), Sz = UDim2.new(1, -24, 0, 15), Truncate = true, Z = 2 })
	end
	local e = setmetatable({
		Type = kind,
		Name = name,
		Frame = frame,
		Title = title,
		Desc = desc,
		Stroke = s,
		Indicator = indicator,
		Container = container,
		Section = container.Root,
		RootSection = container.Root,
		Page = container.Page,
		Window = window,
		Height = h,
		BaseHeight = h,
		TopHeight = top,
		Listeners = {},
		Dependents = {},
		Opts = opts,
		Tooltip = opts.Tooltip,
		DescriptionText = description and tostring(description) or nil,
		Callback = opts.Callback or opts.Changed,
		Hidden = false,
	}, Element)
	frame.MouseEnter:Connect(function()
		e:SetHover(true)
	end)
	frame.MouseLeave:Connect(function()
		e:SetHover(false)
	end)
	attachTooltip(frame, function()
		return e.Tooltip
	end)
	attachContext(frame, function()
		return e:ContextItems()
	end)
	table.insert(container.Elements, e)
	if container.Root.AllElements then
		table.insert(container.Root.AllElements, e)
	end
	if opts.Visible == false then
		e:SetVisible(false, true)
	end
	return e
end

function register(e, opts)
	local flag = opts.Flag or opts.Idx or opts.Id
	e.Flag = flag
	if flag then
		Library.Options[flag] = e
		if e.Type == "Toggle" then
			Library.Toggles[flag] = e
		end
		Library.Flags[flag] = e.Value
	end
	e.Default = deepCopy(e.Value)
	if opts.Locked or opts.Disabled then
		e:SetLocked(true, type(opts.Locked) == "string" and opts.Locked or opts.LockReason)
	end
	if opts.DependsOn then
		e:DependsOn(opts.DependsOn, opts.DependsValue)
	end
	if opts.NoSave or opts.Save == false then
		e.NoSave = true
	end
	return e
end

-- A button over the whole row, above the labels.
function hitbox(parent, z, size, pos)
	return create("TextButton", {
		Name = "Hit",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Text = "",
		Size = size or UDim2.fromScale(1, 1),
		Position = pos or UDim2.new(),
		ZIndex = z or 5,
		Parent = parent,
	})
end

function Element:_emit(value)
	if self.Flag then
		Library.Flags[self.Flag] = value
	end
	safeCall(self.Callback, value)
	for _, fn in ipairs(self.Listeners) do
		safeCall(fn, value)
	end
	Library.FlagChanged:Fire(self.Flag, value, self)
end

function Element:OnChanged(fn)
	table.insert(self.Listeners, fn)
	return self
end
Element.Changed = Element.OnChanged

function Element:Get()
	return self.Value
end
Element.GetValue = Element.Get

function Element:SetValue(...)
	if self.Set then
		return self:Set(...)
	end
end

function Element:Reset()
	if self.Set and self.Default ~= nil then
		self:Set(deepCopy(self.Default))
	end
end

function Element:ValueText()
	local v = self.Value
	if typeof(v) == "Color3" then
		return "#" .. toHex(v)
	elseif typeof(v) == "EnumItem" then
		return keyName(v)
	elseif type(v) == "table" then
		local parts = {}
		for _, x in ipairs(v) do
			table.insert(parts, tostring(x))
		end
		return table.concat(parts, self.Type == "RangeSlider" and " - " or ", ")
	end
	return tostring(v)
end

-- Row background: nothing at rest, a soft box on hover, a clearer one while open.
function Element:_restLook()
	if self.Active then
		return 0.55, 0.93
	end
	return 1, 1
end

function Element:_hoverLook()
	if self.Active then
		return 0.5, 0.92
	end
	return 0.6, 0.95
end

function Element:_paintRow(time)
	local bg, line
	if self.Hovering and not self.Locked then
		bg, line = self:_hoverLook()
	else
		bg, line = self:_restLook()
	end
	tween(self.Frame, { BackgroundTransparency = bg }, time or 0.18)
	tween(self.Stroke, { Transparency = line }, time or 0.18)
end

function Element:SetHover(on)
	if self.Locked or (Library.Mobile and on) then
		return
	end
	self.Hovering = on
	self:_paintRow()
	tween(self.Indicator, { Size = UDim2.fromOffset(2, on and 14 or 0) }, on and 0.3 or 0.2, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
end

-- Open panels (dropdowns, colour pickers...) keep the row boxed so it reads as one piece.
function Element:SetActive(on)
	self.Active = on == true
	self:_paintRow(0.22)
end

function Element:SetTitle(t)
	self.Name = tostring(t)
	self.Title.Text = self.Name
end
Element.SetText = Element.SetTitle

function Element:SetDescription(t)
	self.DescriptionText = tostring(t)
	if self.Desc then
		self.Desc.Text = self.DescriptionText
	end
end

function Element:SetTooltip(t)
	self.Tooltip = t
end

-- Height changes (dropdown opening, panels...) go through here.
function Element:_resize(h, animate)
	self.Height = h
	if self.Hidden then
		return
	end
	tween(self.Frame, { Size = UDim2.new(1, 0, 0, h) }, animate == false and 0 or 0.3)
end

function Element:SetVisible(visible, instant)
	visible = visible ~= false
	if self.Hidden == not visible and not instant then
		return
	end
	self.Hidden = not visible
	local frame = self.Frame
	if instant or not Settings.Animations then
		frame.Visible = visible
		frame.Size = UDim2.new(1, 0, 0, self.Height)
		return
	end
	if visible then
		frame.Visible = true
		frame.Size = UDim2.new(1, 0, 0, 0)
		tween(frame, { Size = UDim2.new(1, 0, 0, self.Height) }, 0.28)
	else
		tween(frame, { Size = UDim2.new(1, 0, 0, 0) }, 0.22)
		task.delay(0.23, function()
			if self.Hidden then
				frame.Visible = false
			end
		end)
	end
end

function Element:DependsOn(target, want)
	if not target or not target.OnChanged then
		return self
	end
	if want == nil then
		want = true
	end
	local function matches()
		local v = target.Value
		if type(want) == "function" then
			return want(v) == true
		elseif type(v) == "table" then
			return table.find(v, want) ~= nil
		end
		return v == want
	end
	target:OnChanged(function()
		self:SetVisible(matches())
	end)
	self:SetVisible(matches(), true)
	return self
end

function Element:SetLocked(locked, reason)
	self.Locked = locked == true
	self.LockReason = reason
	if self.Locked then
		self:SetHover(false)
		if not self.LockOverlay then
			local overlayButton = create("TextButton", {
				Name = "Lock",
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = "Section",
				BackgroundTransparency = 0.22,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 30,
				Parent = self.Frame,
			})
			corner(10, overlayButton)
			local tag = create("Frame", { Name = "Tag", BackgroundColor3 = "Field", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0, self.TopHeight / 2), Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 31, Parent = overlayButton })
			corner(UDim.new(1, 0), tag)
			stroke(tag, 0.85)
			padding(tag, 0, 10, 0, 8)
			list(tag, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
			local img = icon(tag, "lock", 12, "SubText", { LayoutOrder = 1, ZIndex = 32 })
			text({ Parent = tag, Text = "Locked", Font = "SemiBold", Size = 11, Color = "SubText", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 14), Order = 2, Z = 32 })
			overlayButton.Activated:Connect(function()
				sfx("Error")
				shake(img)
				if self.LockReason then
					Library:Notify({ Title = self.Name, Content = self.LockReason, Type = "Warning", Duration = 3 })
				end
			end)
			self.LockOverlay = overlayButton
		end
		self.LockOverlay.Visible = true
	elseif self.LockOverlay then
		self.LockOverlay.Visible = false
	end
end
function Element:SetDisabled(disabled)
	self:SetLocked(disabled, nil)
end
function Element:SetEnabled(enabled)
	self:SetLocked(not enabled, nil)
end

function Element:Highlight()
	local s = self.Stroke
	s.Color = Theme.AccentA
	s.Transparency = 0
	s.Thickness = 1.5
	tween(s, { Transparency = 0.95 }, 1.6, Enum.EasingStyle.Quad)
	self.Frame.BackgroundTransparency = 0.2
	tween(self.Frame, { BackgroundTransparency = (self:_restLook()) }, 1.2, Enum.EasingStyle.Quad)
	task.delay(1.6, function()
		s.Thickness = 1
		s.Color = Theme.Stroke
	end)
	sfx("Pop")
end

function Element:Destroy()
	self.Destroyed = true
	if self.Flag then
		Library.Options[self.Flag] = nil
		Library.Toggles[self.Flag] = nil
		Library.Flags[self.Flag] = nil
	end
	local list1 = self.Container.Elements
	local i = table.find(list1, self)
	if i then
		table.remove(list1, i)
	end
	local all = self.RootSection.AllElements
	if all then
		local j = table.find(all, self)
		if j then
			table.remove(all, j)
		end
	end
	self.Frame:Destroy()
end

function Element:ContextItems()
	local items = {}
	local info = self.Tooltip or self.DescriptionText
	table.insert(items, { Header = self.Name ~= "" and self.Name or self.Type, Text = info })
	if self.Set and self.Default ~= nil and not self.NoReset then
		table.insert(items, { Name = "Reset to default", Icon = "rotate-ccw", Callback = function()
			self:Reset()
			sfx("Back")
		end })
	end
	if self.Value ~= nil and self.Set and not self.NoCopy then
		table.insert(items, { Name = "Copy value", Icon = "copy", Callback = function()
			Library.ValueClipboard = { Type = self.Type, Value = deepCopy(self.Value) }
			copyText(self:ValueText())
			Library:Notify({ Title = "Copied", Content = self.Name .. ": " .. self:ValueText(), Duration = 2, Silent = false })
		end })
		local clip = Library.ValueClipboard
		local can = clip ~= nil and clip.Type == self.Type
		table.insert(items, { Name = "Paste value", Icon = "clipboard-paste", Disabled = not can, Callback = function()
			if can then
				self:Set(deepCopy(clip.Value))
			end
		end })
	end
	if self.Flag then
		table.insert(items, { Name = "Copy flag name", Icon = "hash", Hint = self.Flag:sub(1, 8), Callback = function()
			copyText(self.Flag)
		end })
	end
	for _, extra in ipairs(self.ExtraContext or {}) do
		table.insert(items, extra)
	end
	if #items == 1 and not info then
		return nil
	end
	return items
end

-- Right side of a row (switches, pills, swatches) laid out right to left.
function rightGroup(e)
	local group = create("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0, e.TopHeight / 2),
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 6,
		Parent = e.Frame,
	})
	list(group, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	e.Right = group
	e.RightWidth = 0
	return group
end

-- Title and description fill what the left box (TitleX) and the right group leave free.
local function fitTitle(e)
	local x = e.TitleX or 12
	local rw, extra = e.RightWidth or 0, e.ExtraRight or 0
	local used = rw + extra + ((rw > 0 and extra > 0) and 6 or 0)
	local w = -(x + 12) - (used > 0 and used + 6 or 0)
	e.Title.Position = UDim2.fromOffset(x, e.Title.Position.Y.Offset)
	e.Title.Size = UDim2.new(1, w, 0, 18)
	if e.Desc then
		e.Desc.Position = UDim2.fromOffset(x, e.Desc.Position.Y.Offset)
		e.Desc.Size = UDim2.new(1, w, 0, 15)
	end
end

function reserve(e, width)
	e.RightWidth = (e.RightWidth or 0) + width + ((e.RightWidth or 0) > 0 and 6 or 0)
	fitTitle(e)
end

-- Every toggle that follows the "Toggle style" setting.
local StyledToggles = setmetatable({}, { __mode = "k" })
Library.SettingChanged:Connect(function(key)
	if key == "ToggleStyle" then
		for e in pairs(StyledToggles) do
			if not e.Destroyed then
				e:_applyStyle()
			end
		end
	end
end)

-- ======================================================================
-- Toggle
-- ======================================================================
function Section:Toggle(opts)
	opts = opts or {}
	local e = newElement(self, "Toggle", opts)
	e.Value = opts.Default == true or opts.Value == true
	if opts.Risky then
		bind(e.Title, "TextColor3", "Warning")
	end
	local right = rightGroup(e)
	local boxSize = e.Window.Mobile and 20 or 18
	-- Only the look in use gets built; the other one is made if the setting changes.
	local box, boxStroke, boxFill, checkScale, boxScale
	local function ensureBox()
		if box then
			return
		end
		box = create("Frame", {
			Name = "Box",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0, e.Desc and 17 or e.TopHeight / 2),
			Size = UDim2.fromOffset(boxSize, boxSize),
			BackgroundColor3 = "Field",
			ZIndex = 6,
			Parent = e.Frame,
		})
		corner(5, box)
		boxStroke = stroke(box, 0.7)
		boxFill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = box })
		corner(5, boxFill)
		gradient(boxFill, 45)
		local check = icon(boxFill, "check", boxSize - 5, "OnAccent", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7 })
		checkScale = create("UIScale", { Scale = 0, Parent = check })
		boxScale = create("UIScale", { Parent = box })
		e.Box = box
	end
	local track, trackStroke, fill, shadow, knob
	local function ensureSwitch()
		if track then
			return
		end
		track = create("Frame", { Name = "Switch", Size = UDim2.fromOffset(42, 24), BackgroundColor3 = "Field", LayoutOrder = 100, ZIndex = 6, Parent = right })
		corner(UDim.new(1, 0), track)
		trackStroke = stroke(track, 0.86)
		fill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = track })
		corner(UDim.new(1, 0), fill)
		gradient(fill)
		shadow = create("Frame", { Name = "KnobShadow", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 1), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.75, ZIndex = 7, Parent = track })
		corner(UDim.new(1, 0), shadow)
		knob = create("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = "SubText", ZIndex = 8, Parent = track })
		corner(UDim.new(1, 0), knob)
		Library._shadow(shadow)
		e.KnobShadow = shadow
		e.Track, e.Knob, e.Fill = track, knob, fill
	end
	local function render(animate)
		local on = e.Value
		local t = animate and 0.25 or 0
		if box then
			paint(boxFill, { BackgroundTransparency = on and 0 or 1 }, animate, t)
			paint(boxStroke, { Transparency = on and 1 or 0.7 }, animate, t)
			if animate and e.ToggleStyle == "Checkbox" then
				tween(checkScale, { Scale = on and 1 or 0 }, on and 0.35 or 0.15, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
			else
				checkScale.Scale = on and 1 or 0
			end
		end
		if not track then
			return
		end
		paint(fill, { BackgroundTransparency = on and 0 or 1 }, animate, t)
		paint(trackStroke, { Transparency = on and 1 or 0.86 }, animate, t)
		local x = on and 21 or 3
		local color = on and Color3.new(1, 1, 1) or Theme.SubText
		if animate and Settings.Animations and e.ToggleStyle == "Switch" then
			-- The knob stretches while it moves, then snaps into place.
			tween(knob, { Size = UDim2.fromOffset(24, 18), Position = UDim2.new(0, on and 15 or 3, 0.5, 0), BackgroundColor3 = color }, 0.12, Enum.EasingStyle.Quad)
			tween(shadow, { Size = UDim2.fromOffset(24, 18), Position = UDim2.new(0, on and 15 or 3, 0.5, 1) }, 0.12, Enum.EasingStyle.Quad)
			task.delay(0.12, function()
				if e.Value == on then
					tween(knob, { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, x, 0.5, 0) }, 0.3, Enum.EasingStyle.Back)
					tween(shadow, { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, x, 0.5, 1) }, 0.3, Enum.EasingStyle.Back)
				end
			end)
		else
			setProps(knob, { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, x, 0.5, 0), BackgroundColor3 = color })
			shadow.Size = UDim2.fromOffset(18, 18)
			shadow.Position = UDim2.new(0, x, 0.5, 1)
		end
	end
	-- Style = "Checkbox"/"Switch" pins the look; otherwise it follows the Toggles setting.
	local forced = opts.Style or (opts.Checkbox == true and "Checkbox") or (opts.Switch == true and "Switch") or nil
	function e:_applyStyle()
		local style = forced or Settings.ToggleStyle
		style = style == "Switch" and "Switch" or "Checkbox"
		self.ToggleStyle = style
		if style == "Checkbox" then
			ensureBox()
		else
			ensureSwitch()
		end
		if box then
			box.Visible = style == "Checkbox"
		end
		if track then
			track.Visible = style == "Switch"
		end
		self.TitleX = style == "Checkbox" and (12 + boxSize + 10) or 12
		self.ExtraRight = style == "Switch" and 42 or 0
		fitTitle(self)
		render(false)
	end
	if not forced then
		StyledToggles[e] = true
	end
	e:_applyStyle()
	e.Render = render
	painter(function()
		render(false)
	end)
	function e:Set(value, silent)
		value = value == true
		if value == self.Value then
			return
		end
		self.Value = value
		render(true)
		if not silent then
			self:_emit(value)
		elseif self.Flag then
			Library.Flags[self.Flag] = value
		end
	end
	local hit = hitbox(e.Frame, 5, UDim2.new(1, 0, 0, e.TopHeight))
	attachContext(hit, function()
		return e:ContextItems()
	end)
	hit.InputBegan:Connect(function(input)
		if not isPress(input) or e.Locked then
			return
		end
		if e.ToggleStyle == "Switch" and knob then
			tween(knob, { Size = UDim2.fromOffset(22, 18) }, 0.1)
		elseif boxScale then
			tween(boxScale, { Scale = 0.86 }, 0.08)
		end
	end)
	hit.InputEnded:Connect(function(input)
		if not isPress(input) then
			return
		end
		if e.ToggleStyle == "Switch" and knob then
			tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.25, Enum.EasingStyle.Back)
		elseif boxScale then
			tween(boxScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		end
	end)
	hit.Activated:Connect(function(input)
		if e.Locked or recentLongPress() then
			return
		end
		e:Set(not e.Value)
		sfx(e.Value and "ToggleOn" or "ToggleOff")
		ripple(e.Frame, input, e.Value and Theme.AccentA or nil)
	end)
	e.Hit = hit

	-- Little extras on the right: a keybind, a colour, a gear for more settings.
	function e:AddKeybind(kopts)
		kopts = kopts or {}
		local kb = Library._inlineKeybind(e, right, kopts)
		reserve(e, kb.Width)
		return kb
	end
	function e:AddColorpicker(copts)
		copts = copts or {}
		local cp = Library._inlineColor(e, right, copts)
		reserve(e, 26)
		return cp
	end
	e.AddColorPicker = e.AddColorpicker
	function e:Settings(sopts)
		if self.SettingsGroup then
			return self.SettingsGroup
		end
		sopts = sopts or {}
		local gear = create("ImageButton", { Name = "Gear", AutoButtonColor = false, BackgroundTransparency = 1, Image = iconId("settings-2") or "", ImageColor3 = Theme.SubText, Size = UDim2.fromOffset(17, 17), LayoutOrder = 1, ZIndex = 7, Parent = right })
		bind(gear, "ImageColor3", "SubText")
		reserve(e, 17)
		local group = self.Container:Group({ Indent = true })
		group.Kind = "Settings"
		group.Expand = function(g, open, instant)
			Section.Expand(g, open, instant)
			tween(gear, { Rotation = open and 90 or 0 }, instant and 0 or 0.35, Enum.EasingStyle.Back)
		end
		group:Expand(sopts.Open == true, true)
		local function setOpen(open)
			group:Expand(open)
		end
		gear.Activated:Connect(function()
			sfx("Click")
			setOpen(group.Collapsed)
		end)
		gear.MouseEnter:Connect(function()
			tween(gear, { ImageColor3 = Theme.Text }, 0.15)
		end)
		gear.MouseLeave:Connect(function()
			tween(gear, { ImageColor3 = Theme.SubText }, 0.15)
		end)
		self.SettingsGroup = group
		self.ExtraContext = self.ExtraContext or {}
		table.insert(self.ExtraContext, { Name = "More settings", Icon = "settings-2", Callback = function()
			setOpen(true)
		end })
		return group
	end
	e.AddSettings = e.Settings

	register(e, opts)
	render(false)
	if e.Value then
		task.defer(function()
			safeCall(e.Callback, true)
		end)
	end
	return e
end
Section.AddToggle = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Toggle(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Text
	return self:Toggle(opts)
end
Section.Checkbox = function(self, opts)
	opts = opts or {}
	opts.Style = "Checkbox"
	return self:Toggle(opts)
end
Section.AddCheckbox = Section.Checkbox

-- ======================================================================
-- Slider
-- ======================================================================
local function makeSnap(min, max, step)
	local decimals = decimalsOf(step)
	return function(v)
		v = math.clamp(tonumber(v) or min, min, max)
		v = min + math.floor((v - min) / step + 0.5) * step
		return math.clamp(round(v, decimals), min, max)
	end, decimals
end

local function formatter(opts, decimals)
	if type(opts.Format) == "function" then
		return function(v)
			local ok, s = pcall(opts.Format, v)
			return ok and tostring(s) or tostring(v)
		end
	end
	local prefix, suffix = tostring(opts.Prefix or ""), tostring(opts.Suffix or "")
	return function(v)
		local s
		if opts.Compact then
			s = abbreviate(v)
		elseif decimals > 0 then
			s = string.format("%." .. decimals .. "f", v)
		else
			s = tostring(math.floor(v + 0.5))
		end
		return prefix .. s .. suffix
	end
end

local function sliderTrack(e, h)
	local track = create("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -14),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = "Field",
		ZIndex = 3,
		Parent = e.Frame,
	})
	corner(UDim.new(1, 0), track)
	stroke(track, 0.9)
	local fill = create("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = "AccentA", ZIndex = 4, Parent = track })
	corner(UDim.new(1, 0), fill)
	gradient(fill)
	return track, fill
end

local function sliderKnob(track)
	local knob = create("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 6,
		Parent = track,
	})
	corner(UDim.new(1, 0), knob)
	local ks = stroke(knob, 0, 2, "AccentA")
	local bubble = create("TextLabel", {
		Name = "Bubble",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -8),
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Section",
		Text = "",
		FontFace = "Mono",
		TextSize = 11,
		TextColor3 = "Text",
		Visible = false,
		ZIndex = 9,
		Parent = knob,
	})
	corner(6, bubble)
	stroke(bubble, 0.8)
	padding(bubble, 0, 7, 0, 7)
	local bubbleScale = create("UIScale", { Scale = 0, Parent = bubble })
	return knob, ks, bubble, bubbleScale
end

local function valueBox(e)
	local box = create("TextBox", {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, e.Desc and 8 or (e.Window.RowHeight - 22) / 2),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Field",
		FontFace = "Mono",
		TextSize = 12,
		TextColor3 = "Text",
		Text = "",
		ClearTextOnFocus = false,
		ZIndex = 7,
		Parent = e.Frame,
	})
	corner(7, box)
	local s = stroke(box, 0.9)
	padding(box, 0, 8, 0, 8)
	create("UISizeConstraint", { MinSize = Vector2.new(36, 22), Parent = box })
	box.Focused:Connect(function()
		tween(s, { Color = Theme.AccentA, Transparency = 0.3 }, 0.15)
	end)
	box.FocusLost:Connect(function()
		tween(s, { Color = Theme.Stroke, Transparency = 0.9 }, 0.15)
	end)
	return box
end

local function showBubble(bubble, scale, on)
	if on then
		bubble.Visible = true
		tween(scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
	else
		tween(scale, { Scale = 0 }, 0.15)
		task.delay(0.16, function()
			if scale.Scale < 0.05 then
				bubble.Visible = false
			end
		end)
	end
end

function Section:Slider(opts)
	opts = opts or {}
	local min, max = tonumber(opts.Min) or 0, tonumber(opts.Max) or 100
	if max < min then
		min, max = max, min
	end
	local step = tonumber(opts.Increment or opts.Step or opts.Rounding) or 1
	if opts.Rounding and tonumber(opts.Rounding) and opts.Rounding >= 0 and opts.Rounding % 1 == 0 and not opts.Increment then
		step = 1 / (10 ^ opts.Rounding)
	end
	local snap, decimals = makeSnap(min, max, step)
	local fmt = formatter(opts, decimals)
	local e = newElement(self, "Slider", opts, self.Window.RowHeight + 18)
	e.Min, e.Max, e.Step = min, max, step
	e.Value = snap(opts.Default or opts.Value or min)
	local box = valueBox(e)
	e.Title.Size = UDim2.new(1, -110, 0, 18)
	local track, fill = sliderTrack(e)
	local knob, knobStroke, bubble, bubbleScale = sliderKnob(track)
	if opts.Ticks then
		local count = type(opts.Ticks) == "number" and opts.Ticks or math.min(10, math.floor((max - min) / step))
		for i = 1, count - 1 do
			create("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i / count, 0.5), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = "Dim", BorderSizePixel = 0, ZIndex = 5, Parent = track })
		end
	end
	local dragging = false
	local function alphaOf(v)
		return max == min and 0 or (v - min) / (max - min)
	end
	local function render(animate)
		local a = alphaOf(e.Value)
		local t = animate and 0.12 or 0
		paint(fill, { Size = UDim2.fromScale(a, 1) }, animate and t > 0, t)
		paint(knob, { Position = UDim2.fromScale(a, 0.5) }, animate and t > 0, t)
		local label = fmt(e.Value)
		if not box:IsFocused() then
			box.Text = label
		end
		bubble.Text = label
	end
	e.Render = render
	function e:Set(value, silent)
		local v = snap(value)
		if v == self.Value then
			render(false)
			return
		end
		local old = self.Value
		self.Value = v
		render(not dragging)
		if dragging then
			sfx("Slide", 0.85 + alphaOf(v) * 0.6)
		end
		if not silent then
			self:_emit(v)
		elseif self.Flag then
			Library.Flags[self.Flag] = v
		end
		return old
	end
	function e:SetMin(v)
		min = tonumber(v) or min
		snap, decimals = makeSnap(min, max, step)
		e.Min = min
		self:Set(self.Value)
		render(false)
	end
	function e:SetMax(v)
		max = tonumber(v) or max
		snap, decimals = makeSnap(min, max, step)
		e.Max = max
		self:Set(self.Value)
		render(false)
	end
	local function fromInput(input)
		local x = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		e:Set(min + math.clamp(x, 0, 1) * (max - min))
	end
	local hit = hitbox(track, 8, UDim2.new(1, 16, 0, 30), UDim2.new(0, -8, 0.5, -15))
	local lastClick = 0
	hit.InputBegan:Connect(function(input)
		if not isPress(input) or e.Locked then
			return
		end
		local now = os.clock()
		if now - lastClick < 0.3 and e.Default ~= nil then
			e:Set(e.Default)
			sfx("Back")
			lastClick = 0
			return
		end
		lastClick = now
		dragging = true
		local scroll = e.Page and e.Page.Scroll
		if scroll then
			scroll.ScrollingEnabled = false
		end
		tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.15, Enum.EasingStyle.Back)
		showBubble(bubble, bubbleScale, true)
		fromInput(input)
		startDrag(input, fromInput, function()
			dragging = false
			if scroll then
				scroll.ScrollingEnabled = true
			end
			tween(knob, { Size = UDim2.fromOffset(14, 14) }, 0.25, Enum.EasingStyle.Back)
			showBubble(bubble, bubbleScale, false)
			render(false)
		end)
	end)
	hit.MouseEnter:Connect(function()
		if not dragging then
			tween(knob, { Size = UDim2.fromOffset(16, 16) }, 0.15)
		end
	end)
	hit.MouseLeave:Connect(function()
		if not dragging then
			tween(knob, { Size = UDim2.fromOffset(14, 14) }, 0.15)
		end
	end)
	box.Focused:Connect(function()
		box.Text = tostring(e.Value)
	end)
	box.FocusLost:Connect(function()
		local n = tonumber((box.Text:gsub("[^%d%.%-]", "")))
		if n then
			e:Set(n)
		else
			shake(box)
		end
		box.Text = fmt(e.Value)
	end)
	register(e, opts)
	render(false)
	return e
end
Section.AddSlider = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Slider(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Text
	return self:Slider(opts)
end

-- ======================================================================
-- Range slider: two handles for a "from - to" value, like 20 - 60
-- ======================================================================
function Section:RangeSlider(opts)
	opts = opts or {}
	local min, max = tonumber(opts.Min) or 0, tonumber(opts.Max) or 100
	if max < min then
		min, max = max, min
	end
	local step = tonumber(opts.Increment or opts.Step) or 1
	local gap = math.max(0, tonumber(opts.MinGap or opts.Gap) or 0)
	local snap, decimals = makeSnap(min, max, step)
	local fmt = formatter(opts, decimals)
	local e = newElement(self, "RangeSlider", opts, self.Window.RowHeight + 18)
	e.Min, e.Max, e.Step = min, max, step
	local d = opts.Default or opts.Value or { min, max }
	local low = snap(d[1] or d.Min or min)
	local high = snap(d[2] or d.Max or max)
	if low > high then
		low, high = high, low
	end
	local function pack(a, b)
		return { a, b, Min = a, Max = b }
	end
	e.Value = pack(low, high)
	local box = valueBox(e)
	e.Title.Size = UDim2.new(1, -150, 0, 18)
	local track, fill = sliderTrack(e)
	local knobA, strokeA, bubbleA, scaleA = sliderKnob(track)
	local knobB, strokeB, bubbleB, scaleB = sliderKnob(track)
	local active
	local function alphaOf(v)
		return max == min and 0 or (v - min) / (max - min)
	end
	local function render(animate)
		local a, b = alphaOf(e.Value[1]), alphaOf(e.Value[2])
		local t = animate and 0.12 or 0
		paint(fill, { Position = UDim2.fromScale(a, 0), Size = UDim2.fromScale(b - a, 1) }, animate, t)
		paint(knobA, { Position = UDim2.fromScale(a, 0.5) }, animate, t)
		paint(knobB, { Position = UDim2.fromScale(b, 0.5) }, animate, t)
		if not box:IsFocused() then
			box.Text = fmt(e.Value[1]) .. "  -  " .. fmt(e.Value[2])
		end
		bubbleA.Text = fmt(e.Value[1])
		bubbleB.Text = fmt(e.Value[2])
		-- Keep the knob you're dragging on top.
		knobA.ZIndex = active == 1 and 7 or 6
		knobB.ZIndex = active == 2 and 7 or 6
	end
	e.Render = render
	local function apply(a, b, silent)
		a, b = snap(a), snap(b)
		if a > b then
			a, b = b, a
		end
		if b - a < gap then
			if active == 1 then
				a = math.max(min, b - gap)
			else
				b = math.min(max, a + gap)
			end
		end
		if a == e.Value[1] and b == e.Value[2] then
			render(false)
			return
		end
		e.Value = pack(a, b)
		render(active == nil)
		if active then
			sfx("Slide", 0.85 + alphaOf(active == 1 and a or b) * 0.6)
		end
		if not silent then
			e:_emit(pack(a, b))
		elseif e.Flag then
			Library.Flags[e.Flag] = e.Value
		end
	end
	function e:Set(value, maybeHigh, silent)
		if type(value) == "number" then
			apply(value, tonumber(maybeHigh) or self.Value[2], silent)
		elseif type(value) == "table" then
			apply(value[1] or value.Min or self.Value[1], value[2] or value.Max or self.Value[2], maybeHigh == true or silent)
		end
	end
	function e:SetLow(v)
		apply(v, self.Value[2])
	end
	function e:SetHigh(v)
		apply(self.Value[1], v)
	end
	function e:ValueText()
		return fmt(self.Value[1]) .. " - " .. fmt(self.Value[2])
	end
	local function valueAt(input)
		local x = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		return min + math.clamp(x, 0, 1) * (max - min)
	end
	local function move(input)
		local v = valueAt(input)
		if active == 1 then
			apply(math.min(v, e.Value[2] - gap), e.Value[2])
		else
			apply(e.Value[1], math.max(v, e.Value[1] + gap))
		end
	end
	local hit = hitbox(track, 8, UDim2.new(1, 16, 0, 30), UDim2.new(0, -8, 0.5, -15))
	hit.InputBegan:Connect(function(input)
		if not isPress(input) or e.Locked then
			return
		end
		local v = valueAt(input)
		local da, db = math.abs(v - e.Value[1]), math.abs(v - e.Value[2])
		if da == db then
			active = v < e.Value[1] and 1 or 2
		else
			active = da < db and 1 or 2
		end
		local knob = active == 1 and knobA or knobB
		local bubble, bscale = active == 1 and bubbleA or bubbleB, active == 1 and scaleA or scaleB
		local scroll = e.Page and e.Page.Scroll
		if scroll then
			scroll.ScrollingEnabled = false
		end
		tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.15, Enum.EasingStyle.Back)
		showBubble(bubble, bscale, true)
		move(input)
		startDrag(input, move, function()
			if scroll then
				scroll.ScrollingEnabled = true
			end
			tween(knob, { Size = UDim2.fromOffset(14, 14) }, 0.25, Enum.EasingStyle.Back)
			showBubble(bubble, bscale, false)
			active = nil
			render(false)
		end)
	end)
	box.Focused:Connect(function()
		box.Text = tostring(e.Value[1]) .. " - " .. tostring(e.Value[2])
	end)
	box.FocusLost:Connect(function()
		local nums = {}
		for n in box.Text:gmatch("%-?%d+%.?%d*") do
			table.insert(nums, tonumber(n))
		end
		if #nums >= 2 then
			apply(nums[1], nums[2])
		elseif #nums == 1 then
			shake(box)
		end
		render(false)
	end)
	register(e, opts)
	render(false)
	return e
end
Section.Range = Section.RangeSlider
Section.DualSlider = Section.RangeSlider
Section.AddRangeSlider = Section.RangeSlider

-- ======================================================================
-- Button
-- ======================================================================
local function spinner(parent, size, slot)
	local img = icon(parent, "loader-circle", size or 16, slot or "Text", { Name = "Spinner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 9 })
	local job
	local s = {}
	function s.Set(on)
		img.Visible = on
		if on and not job then
			job = Ticker.Add(function(dt)
				if not img.Visible or not img.Parent then
					job = nil
					return true
				end
				img.Rotation = (img.Rotation + dt * 360) % 360
			end)
		end
	end
	s.Image = img
	return s
end

function Section:Button(opts, callback)
	if type(opts) == "string" then
		opts = { Name = opts, Callback = callback }
	end
	opts = opts or {}
	local e = newElement(self, "Button", opts)
	local style = opts.Style or (opts.Primary and "Primary") or (opts.Danger and "Danger") or "Default"
	e.Style = style
	local frame = e.Frame
	local iconName = opts.Icon or (style == "Default" and "chevron-right") or nil
	local iconHolder = create("Frame", { Name = "IconHolder", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0, e.TopHeight / 2), Size = UDim2.fromOffset(18, 18), ZIndex = 6, Parent = frame })
	local img = icon(iconHolder, iconName, 16, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
	if not iconName then
		img.Visible = false
	end
	local spin = spinner(iconHolder, 16)
	local progress = create("Frame", { Name = "Progress", BackgroundColor3 = "AccentA", BackgroundTransparency = 0.75, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 1, Parent = frame })
	gradient(progress)
	e.Title.Size = UDim2.new(1, -54, 0, 18)
	if e.Desc then
		e.Desc.Size = UDim2.new(1, -54, 0, 15)
	end
	local function applyStyle()
		if e.StyleGradient then
			e.StyleGradient.Enabled = style == "Primary"
		end
		if style ~= "Primary" then
			bind(frame, "BackgroundColor3", style == "Danger" and "Error" or "Element")
			bind(e.Title, "TextColor3", "Text")
			bind(img, "ImageColor3", "SubText")
			bind(e.Stroke, "Color", "Stroke")
			e.Stroke.Transparency = 0.93
			frame.BackgroundTransparency = 0.5
			if e.Desc then
				bind(e.Desc, "TextColor3", "SubText")
				e.Desc.TextTransparency = 0
			end
		end
		if style == "Primary" then
			if not e.StyleGradient then
				e.StyleGradient = gradient(frame)
			else
				unbind(frame, "BackgroundColor3")
				frame.BackgroundColor3 = Color3.new(1, 1, 1)
				e.StyleGradient.Enabled = true
			end
			frame.BackgroundTransparency = 0
			bind(e.Title, "TextColor3", "OnAccent")
			bind(img, "ImageColor3", "OnAccent")
			if e.Desc then
				bind(e.Desc, "TextColor3", "OnAccent")
				e.Desc.TextTransparency = 0.2
			end
			e.Stroke.Transparency = 1
			progress.BackgroundColor3 = Color3.new(1, 1, 1)
		elseif style == "Danger" then
			bind(frame, "BackgroundColor3", "Error")
			frame.BackgroundTransparency = 0.82
			bind(e.Title, "TextColor3", "Error")
			bind(img, "ImageColor3", "Error")
			bind(e.Stroke, "Color", "Error")
			e.Stroke.Transparency = 0.7
		elseif style == "Outline" then
			frame.BackgroundTransparency = 1
			bind(e.Stroke, "Color", "AccentA")
			e.Stroke.Transparency = 0.45
			bind(img, "ImageColor3", "AccentA")
		elseif style == "Ghost" then
			frame.BackgroundTransparency = 1
			e.Stroke.Transparency = 1
		end
	end
	applyStyle()
	-- Buttons keep a soft card so they still look pressable between flat rows.
	function e:_restLook()
		return 0.5, 0.93
	end
	function e:_hoverLook()
		return 0.2, 0.88
	end
	function e:SetHover(on)
		if self.Locked then
			return
		end
		if style == "Primary" then
			tween(frame, { BackgroundTransparency = on and 0.1 or 0 }, 0.15)
		elseif style == "Danger" then
			tween(frame, { BackgroundTransparency = on and 0.7 or 0.82 }, 0.15)
		elseif style == "Outline" or style == "Ghost" then
			tween(frame, { BackgroundTransparency = on and 0.6 or 1, BackgroundColor3 = Theme.ElementHover }, 0.15)
		else
			Element.SetHover(self, on)
		end
		if style == "Default" and iconName == "chevron-right" then
			tween(img, { Position = UDim2.new(0.5, on and 3 or 0, 0.5, 0), ImageColor3 = on and Theme.Text or Theme.SubText }, 0.2)
		end
	end
	local scaler = create("UIScale", { Parent = frame })
	local hit = hitbox(frame, 5)
	attachContext(hit, function()
		return e:ContextItems()
	end)
	e.Hit = hit
	e.NoReset, e.NoCopy = true, true

	local busy, armed, cooldownUntil = false, false, 0
	function e:SetLoading(on, label)
		busy = on == true
		spin.Set(busy)
		img.Visible = not busy and iconName ~= nil
		if label then
			self.Title.Text = busy and tostring(label) or self.Name
		elseif not busy then
			self.Title.Text = self.Name
		end
	end
	local function run()
		if busy or e.Locked then
			return
		end
		if opts.Cooldown and os.clock() < cooldownUntil then
			shake(iconHolder)
			return
		end
		if opts.Confirm and not armed then
			armed = true
			sfx("Warning", 1.2, 0.6)
			e.Title.Text = type(opts.Confirm) == "string" and opts.Confirm or "Click again to confirm"
			bind(e.Title, "TextColor3", "Warning")
			progress.BackgroundTransparency = 0.8
			progress.Size = UDim2.fromScale(1, 1)
			tween(progress, { Size = UDim2.fromScale(0, 1) }, 3, Enum.EasingStyle.Linear)
			task.delay(3, function()
				if armed then
					armed = false
					e.Title.Text = e.Name
					applyStyle()
					if style ~= "Primary" and style ~= "Danger" then
						bind(e.Title, "TextColor3", "Text")
					end
				end
			end)
			return
		end
		if armed then
			armed = false
			e.Title.Text = e.Name
			if style ~= "Primary" and style ~= "Danger" then
				bind(e.Title, "TextColor3", "Text")
			end
			applyStyle()
			progress.Size = UDim2.fromScale(0, 1)
		end
		sfx(style == "Danger" and "Delete" or "Click")
		if iconName == "chevron-right" then
			tween(img, { Position = UDim2.new(0.5, 6, 0.5, 0) }, 0.1)
			task.delay(0.1, function()
				tween(img, { Position = UDim2.new(0.5, 0, 0.5, 0) }, 0.3, Enum.EasingStyle.Back)
			end)
		end
		if opts.Cooldown then
			cooldownUntil = os.clock() + opts.Cooldown
			progress.BackgroundTransparency = 0.8
			progress.Size = UDim2.fromScale(1, 1)
			tween(progress, { Size = UDim2.fromScale(0, 1) }, opts.Cooldown, Enum.EasingStyle.Linear)
		end
		task.spawn(function()
			if opts.Loading or opts.Async then
				e:SetLoading(true)
			end
			safeCall(e.Callback)
			for _, fn in ipairs(e.Listeners) do
				safeCall(fn)
			end
			if opts.Loading or opts.Async then
				e:SetLoading(false)
			end
		end)
	end
	e.Press = run
	hit.InputBegan:Connect(function(input)
		if not isPress(input) or e.Locked then
			return
		end
		tween(scaler, { Scale = 0.975 }, 0.08)
		ripple(frame, input, style == "Primary" and Color3.new(1, 1, 1) or nil)
		if opts.Hold then
			-- Hold to run: the bar fills while you hold.
			local holdTime = tonumber(opts.Hold) or 1
			local start = os.clock()
			local done = false
			progress.BackgroundTransparency = style == "Primary" and 0.7 or 0.6
			progress.Size = UDim2.fromScale(0, 1)
			tween(progress, { Size = UDim2.fromScale(1, 1) }, holdTime, Enum.EasingStyle.Linear)
			local job
			job = Ticker.Add(function()
				if done then
					return true
				end
				if os.clock() - start >= holdTime then
					done = true
					progress.Size = UDim2.fromScale(0, 1)
					run()
					return true
				end
			end)
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					conn:Disconnect()
					if not done then
						done = true
						Ticker.Remove(job)
						tween(progress, { Size = UDim2.fromScale(0, 1) }, 0.25)
					end
				end
			end)
		end
	end)
	hit.InputEnded:Connect(function(input)
		if isPress(input) then
			tween(scaler, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
		end
	end)
	hit.Activated:Connect(function()
		if opts.Hold or recentLongPress() then
			return
		end
		run()
	end)
	function e:Fire()
		run()
	end
	function e:SetText(t)
		self:SetTitle(t)
	end
	function e:SetStyle(newStyle)
		style = newStyle
		self.Style = newStyle
		applyStyle()
	end
	register(e, opts)
	return e
end
Section.AddButton = function(self, a, b)
	if type(a) == "table" then
		return self:Button(a)
	end
	return self:Button({ Name = a, Callback = b })
end

-- Several small buttons side by side.
function Section:Buttons(list1)
	list1 = list1 or {}
	self.Count += 1
	local row = create("Frame", {
		Name = "ButtonRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, self.Window.Mobile and 40 or 34),
		LayoutOrder = self.Count,
		Parent = self.ElementParent or self.Frame,
	})
	local layout = list(row, 6, Enum.FillDirection.Horizontal)
	layout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	local out = {}
	for i, b in ipairs(list1) do
		local style = b.Style or (i == 1 and #list1 > 1 and "Primary") or "Default"
		local button = create("TextButton", {
			Name = "Button",
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = "Element",
			BackgroundTransparency = 0.35,
			Size = UDim2.new(1 / #list1, -6, 1, 0),
			LayoutOrder = i,
			ClipsDescendants = true,
			Parent = row,
		})
		corner(10, button)
		local s = stroke(button, 0.93)
		local inner = create("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Parent = button })
		list(inner, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local textSlot = style == "Primary" and "OnAccent" or (style == "Danger" and "Error") or "Text"
		local img
		if b.Icon then
			img = icon(inner, b.Icon, 15, textSlot, { LayoutOrder = 1 })
		end
		Library._L.static(b.Name or b.Title)
		local label = text({ Parent = inner, Text = tostring(b.Name or b.Title or "Button"), Font = "SemiBold", Size = 13, Color = textSlot, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 18), Order = 2 })
		if style == "Primary" then
			gradient(button)
			button.BackgroundTransparency = 0
			s.Transparency = 1
		elseif style == "Danger" then
			bind(button, "BackgroundColor3", "Error")
			button.BackgroundTransparency = 0.82
		end
		local scaler = create("UIScale", { Parent = button })
		local base = button.BackgroundTransparency
		button.MouseEnter:Connect(function()
			tween(button, { BackgroundTransparency = math.max(0, base - 0.15) }, 0.15)
			sfx("Hover")
		end)
		button.MouseLeave:Connect(function()
			tween(button, { BackgroundTransparency = base }, 0.15)
		end)
		button.InputBegan:Connect(function(input)
			if isPress(input) then
				tween(scaler, { Scale = 0.95 }, 0.08)
				ripple(button, input, style == "Primary" and Color3.new(1, 1, 1) or nil)
			end
		end)
		button.InputEnded:Connect(function(input)
			if isPress(input) then
				tween(scaler, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
			end
		end)
		button.Activated:Connect(function()
			sfx(style == "Danger" and "Delete" or "Click")
			task.spawn(safeCall, b.Callback)
		end)
		out[i] = { Button = button, Label = label, Icon = img }
	end
	return out
end
Section.ButtonRow = Section.Buttons
end
do

-- ======================================================================
-- Textbox
-- ======================================================================
function Section:Textbox(opts)
	opts = opts or {}
	local multiline = opts.Multiline or opts.MultiLine
	local R = self.Window.RowHeight
	local e = newElement(self, "Textbox", opts, multiline and (R + 66) or nil)
	e.Value = tostring(opts.Default or opts.Value or "")
	local masked = opts.Password == true or opts.Masked == true
	local revealed = false
	local field = create("Frame", {
		Name = "Field",
		BackgroundColor3 = "Field",
		ZIndex = 4,
		Parent = e.Frame,
	})
	if multiline then
		field.Position = UDim2.new(0, 10, 0, e.TopHeight - 4)
		field.Size = UDim2.new(1, -20, 1, -(e.TopHeight + 6))
	else
		field.AnchorPoint = Vector2.new(1, 0.5)
		field.Position = UDim2.new(1, -10, 0, e.TopHeight / 2)
		field.Size = UDim2.new(0.55, -10, 0, R - 12)
		e.Title.Size = UDim2.new(0.45, -12, 0, 18)
		if e.Desc then
			e.Desc.Size = UDim2.new(0.45, -12, 0, 15)
		end
	end
	corner(8, field)
	local fieldStroke = stroke(field, 0.88)
	local rightPad = 8 + (masked and 22 or 0) + (opts.Clear ~= false and 20 or 0) + ((opts.MaxLength and not multiline) and 34 or 0)
	local box = create("TextBox", {
		Name = "Input",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, multiline and 6 or 0),
		Size = multiline and UDim2.new(1, -20, 1, -12) or UDim2.new(1, -10 - rightPad, 1, 0),
		FontFace = opts.Mono and "Mono" or "Medium",
		TextSize = 13,
		TextColor3 = "Text",
		PlaceholderText = tostring(opts.Placeholder or "Type here"),
		PlaceholderColor3 = "Dim",
		Text = e.Value,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		ClearTextOnFocus = opts.ClearOnFocus == true or opts.ClearTextOnFocus == true,
		TextTruncate = multiline and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd,
		MultiLine = multiline == true,
		TextWrapped = multiline == true,
		ZIndex = 5,
		Parent = field,
	})
	local clearButton, eye, counter
	if opts.Clear ~= false and not multiline then
		clearButton = create("ImageButton", {
			Name = "Clear",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Image = iconId("x") or "",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, masked and -30 or -8, 0.5, 0),
			Size = UDim2.fromOffset(14, 14),
			ImageColor3 = Theme.Dim,
			Visible = false,
			ZIndex = 6,
			Parent = field,
		})
		bind(clearButton, "ImageColor3", "Dim")
	end
	if masked then
		eye = create("ImageButton", {
			Name = "Reveal",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Image = iconId("eye-off") or "",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(15, 15),
			ZIndex = 6,
			Parent = field,
		})
		bind(eye, "ImageColor3", "SubText")
	end
	if opts.MaxLength then
		-- Characters used / allowed, inside the field on the right.
		local x = -8 - (masked and 22 or 0) - (opts.Clear ~= false and 20 or 0)
		counter = text({ Parent = multiline and e.Frame or field, Text = "", Font = "Mono", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0.5), Pos = multiline and UDim2.new(1, -12, 0, 18) or UDim2.new(1, x, 0.5, 0), Sz = UDim2.fromOffset(40, 12), Z = 6 })
	end
	local function display()
		if box:IsFocused() then
			return
		end
		if masked and not revealed and e.Value ~= "" then
			box.Text = string.rep("•", math.min(#e.Value, 24))
		else
			box.Text = e.Value
		end
		if clearButton then
			clearButton.Visible = e.Value ~= ""
		end
		if counter then
			counter.Text = #e.Value .. "/" .. opts.MaxLength
		end
	end
	local function invalid(message)
		sfx("Error", 1.1, 0.7)
		shake(field)
		fieldStroke.Color = Theme.Error
		fieldStroke.Transparency = 0.2
		tween(fieldStroke, { Transparency = 0.88 }, 0.8)
		task.delay(0.8, function()
			fieldStroke.Color = Theme.Stroke
		end)
		if message then
			Library:Notify({ Title = e.Name ~= "" and e.Name or "Input", Content = tostring(message), Type = "Warning", Duration = 3 })
		end
	end
	function e:Set(value, enter, silent)
		value = tostring(value or "")
		if opts.MaxLength then
			value = value:sub(1, opts.MaxLength)
		end
		if (opts.Numeric or opts.Number) and value ~= "" and not tonumber(value) then
			invalid()
			display()
			return false
		end
		if opts.Validate then
			local ok, okValue, message = pcall(opts.Validate, value)
			if ok and okValue == false then
				invalid(message)
				display()
				return false
			end
		end
		local changed = value ~= self.Value
		self.Value = value
		display()
		if (changed or enter) and not silent then
			if self.Flag then
				Library.Flags[self.Flag] = value
			end
			safeCall(self.Callback, value, enter)
			for _, fn in ipairs(self.Listeners) do
				safeCall(fn, value, enter)
			end
			Library.FlagChanged:Fire(self.Flag, value, self)
		end
		return true
	end
	function e:Focus()
		pcall(function()
			box:CaptureFocus()
		end)
	end
	box.Focused:Connect(function()
		tween(fieldStroke, { Color = Theme.AccentA, Transparency = 0.25 }, 0.15)
		tween(field, { BackgroundColor3 = Theme.Background }, 0.15)
		if masked and not revealed then
			box.Text = e.Value
		end
		sfx("Click", 1.2, 0.5)
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if not box:IsFocused() then
			return
		end
		if opts.MaxLength and #box.Text > opts.MaxLength then
			box.Text = box.Text:sub(1, opts.MaxLength)
		end
		if counter then
			counter.Text = #box.Text .. "/" .. opts.MaxLength
		end
		if clearButton then
			clearButton.Visible = box.Text ~= ""
		end
		sfx("Type")
		if opts.Live or opts.Instant then
			e:Set(box.Text)
		end
	end)
	box.FocusLost:Connect(function(enter)
		tween(fieldStroke, { Color = Theme.Stroke, Transparency = 0.88 }, 0.15)
		tween(field, { BackgroundColor3 = Theme.Field }, 0.15)
		if opts.Finished and not enter then
			display()
			return
		end
		local typed = box.Text
		task.defer(function()
			e:Set(typed, enter)
		end)
	end)
	if clearButton then
		clearButton.Activated:Connect(function()
			sfx("Back")
			e:Set("")
		end)
	end
	if eye then
		eye.Activated:Connect(function()
			revealed = not revealed
			setIcon(eye, revealed and "eye" or "eye-off")
			display()
		end)
	end
	e.Box = box
	register(e, opts)
	display()
	return e
end
Section.Input = Section.Textbox
Section.TextBox = Section.Textbox
Section.AddInput = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Textbox(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Text
	return self:Textbox(opts)
end

-- ======================================================================
-- Dropdown
-- ======================================================================
local function playerNames(includeSelf)
	local names = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if includeSelf or p ~= LocalPlayer then
			table.insert(names, p.Name)
		end
	end
	table.sort(names, function(a, b)
		return a:lower() < b:lower()
	end)
	return names
end

function Section:Dropdown(opts)
	opts = opts or {}
	local e = newElement(self, "Dropdown", opts)
	local mobile = self.Window.Mobile
	local base = e.TopHeight
	local rowH = mobile and 36 or 28
	local maxRows = opts.MaxVisible or (mobile and 5 or 6)
	e.Multi = opts.Multi == true or opts.MultiSelect == true
	e.Options = {}
	e.OptionData = {}
	local playersMode = opts.Players == true or opts.SpecialType == "Player"
	local function setOptions(source)
		e.Options = {}
		e.OptionData = {}
		for _, v in ipairs(source or {}) do
			if type(v) == "table" then
				local name = tostring(v.Name or v.Title or v.Value or v[1])
				table.insert(e.Options, name)
				e.OptionData[name] = v
			else
				table.insert(e.Options, tostring(v))
			end
		end
		if opts.Sort then
			table.sort(e.Options)
		end
	end
	setOptions(playersMode and playerNames(opts.IncludeSelf) or (opts.Options or opts.Values or opts.List))
	local function normalize(value)
		if e.Multi then
			local out = {}
			if type(value) == "table" then
				for k, v in pairs(value) do
					if v == true and type(k) ~= "number" then
						table.insert(out, tostring(k))
					elseif type(k) == "number" then
						table.insert(out, tostring(v))
					end
				end
			elseif value ~= nil then
				table.insert(out, tostring(value))
			end
			return out
		end
		if type(value) == "table" then
			value = value[1]
		end
		if type(value) == "number" and e.Options[value] and not table.find(e.Options, tostring(value)) then
			value = e.Options[value]
		end
		return value ~= nil and tostring(value) or nil
	end
	e.Value = normalize(opts.Default or opts.Value)

	-- The value sits in a field with a chevron, so the row reads as "pick something".
	local fieldH = mobile and 32 or 28
	local field = create("Frame", {
		Name = "Field",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0, base / 2),
		Size = UDim2.new(0.5, -14, 0, fieldH),
		BackgroundColor3 = "Field",
		BackgroundTransparency = 0,
		ZIndex = 3,
		Parent = e.Frame,
	})
	corner(6, field)
	local fieldStroke = stroke(field, 0.92)
	local valueLabel = text({
		Parent = field,
		Name = "Value",
		Text = "",
		Color = "Text",
		Size = 13,
		Pos = UDim2.fromOffset(10, 0),
		Sz = UDim2.new(1, -36, 1, 0),
		Truncate = true,
		Z = 4,
	})
	e.Title.Size = UDim2.new(0.5, -12, 0, 18)
	if e.Desc then
		e.Desc.Size = UDim2.new(0.5, -12, 0, 15)
	end
	local chevron = icon(field, "chevron-down", 15, "SubText", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), ZIndex = 4 })
	local head = hitbox(e.Frame, 5, UDim2.new(1, 0, 0, base))
	attachContext(head, function()
		return e:ContextItems()
	end)
	local panel = create("Frame", {
		Name = "Panel",
		Position = UDim2.fromOffset(8, base),
		Size = UDim2.new(1, -16, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = e.Frame,
	})
	local useSearch = opts.Search ~= false and (opts.Search == true or #e.Options > 6 or playersMode)
	local searchH = (useSearch or e.Multi) and 34 or 0
	local tools = create("Frame", { Name = "Tools", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), Visible = searchH > 0, ZIndex = 5, Parent = panel })
	local search = create("TextBox", {
		Name = "Search",
		Size = e.Multi and UDim2.new(1, -96, 1, 0) or UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = "Field",
		FontFace = "Medium",
		TextSize = 13,
		TextColor3 = "Text",
		PlaceholderText = "Search...",
		PlaceholderColor3 = "Dim",
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = useSearch,
		ZIndex = 6,
		Parent = tools,
	})
	corner(8, search)
	padding(search, 0, 10, 0, 28)
	icon(search, "search", 13, "Dim", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -19, 0.5, 0), ZIndex = 7 })
	if not useSearch and e.Multi then
		search.Size = UDim2.new(1, -96, 1, 0)
	end
	local function toolButton(label, x, fn)
		local b = create("TextButton", {
			AutoButtonColor = false,
			Text = label,
			FontFace = "SemiBold",
			TextSize = 12,
			TextColor3 = "SubText",
			BackgroundColor3 = "Field",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, x, 0, 0),
			Size = UDim2.fromOffset(44, 28),
			ZIndex = 6,
			Parent = tools,
		})
		corner(8, b)
		b.MouseEnter:Connect(function()
			tween(b, { TextColor3 = Theme.Text }, 0.12)
		end)
		b.MouseLeave:Connect(function()
			tween(b, { TextColor3 = Theme.SubText }, 0.12)
		end)
		b.Activated:Connect(function()
			sfx("Click")
			fn()
		end)
		return b
	end
	local optionList = create("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(0, searchH),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = "AccentA",
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 5,
		Parent = panel,
	})
	list(optionList, 3)
	padding(optionList, 0, 4, 6, 0)
	local emptyLabel = text({ Parent = optionList, Text = "No options", Color = "Dim", Size = 12, Height = rowH, XAlign = Enum.TextXAlignment.Center, Order = 99999 })

	local function isSelected(v)
		if e.Multi then
			return table.find(e.Value, v) ~= nil
		end
		return e.Value == v
	end
	function e:IsSelected(v)
		return isSelected(tostring(v))
	end
	function e:GetActiveValues()
		if e.Multi then
			return table.clone(e.Value)
		end
		return e.Value and { e.Value } or {}
	end
	local function displayText()
		if e.Multi then
			if #e.Value == 0 then
				return opts.Placeholder or "None"
			elseif #e.Value <= 2 then
				return table.concat(e.Value, ", ")
			end
			return #e.Value .. " selected"
		end
		return e.Value or opts.Placeholder or "None"
	end
	function e:ValueText()
		if self.Multi then
			return table.concat(self.Value, ", ")
		end
		return tostring(self.Value or "None")
	end
	local buttons = {}
	local rows = {}
	local open = false
	local function visibleCount()
		local n = 0
		for _, b in pairs(buttons) do
			if b.Visible then
				n += 1
			end
		end
		return n
	end
	local function panelHeight()
		local shown = math.min(math.max(visibleCount(), 1), maxRows)
		return searchH + shown * (rowH + 3) + 8
	end
	local function resize(animate)
		local h = open and (base + panelHeight()) or base
		optionList.Size = UDim2.new(1, 0, 0, open and (panelHeight() - searchH) or 0)
		e:_resize(h, animate)
		tween(chevron, { Rotation = open and 180 or 0 }, 0.3, Enum.EasingStyle.Back)
		emptyLabel.Visible = visibleCount() == 0
	end
	local function paintOptions(smooth)
		valueLabel.Text = displayText()
		local empty = (e.Multi and #e.Value == 0) or (not e.Multi and e.Value == nil)
		bind(valueLabel, "TextColor3", empty and "SubText" or "Text")
		for v, b in pairs(buttons) do
			local on = isSelected(v)
			local info = rows[v]
			paint(b, { BackgroundTransparency = on and 0.55 or 1 }, smooth, 0.15)
			paint(info.Label, { TextColor3 = on and Theme.Text or Theme.SubText }, smooth, 0.15)
			if info.CheckScale then
				if smooth then
					tween(info.CheckScale, { Scale = on and 1 or 0 }, on and 0.3 or 0.12, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
				else
					info.CheckScale.Scale = on and 1 or 0
				end
			end
			if info.BoxFill then
				paint(info.BoxFill, { BackgroundTransparency = on and 0 or 1 }, smooth, 0.15)
			end
		end
	end
	painter(function()
		paintOptions(false)
	end)
	local function fire()
		local value = e.Multi and table.clone(e.Value) or e.Value
		e:_emit(value)
	end
	local function setOpen(state)
		if open == state then
			return
		end
		open = state
		e:SetActive(open)
		paint(fieldStroke, { Transparency = open and 0.85 or 0.92 }, true, 0.15)
		if open then
			sfx("Pop")
			search.Text = ""
			-- Options slide in one after another.
			local i = 0
			for _, v in ipairs(e.Options) do
				local b = buttons[v]
				local info = rows[v]
				if b and info and b.Visible and i < 8 then
					i += 1
					info.Label.Position = UDim2.fromOffset(info.Pad - 8, 0)
					info.Label.TextTransparency = 1
					task.delay(i * 0.022, function()
						tween(info.Label, { Position = UDim2.fromOffset(info.Pad, 0), TextTransparency = 0 }, 0.25)
					end)
				end
			end
		else
			sfx("Click", 0.9, 0.6)
		end
		resize(true)
	end
	function e:Open()
		setOpen(true)
	end
	function e:Close()
		setOpen(false)
	end
	local function choose(v)
		if e.Multi then
			local i = table.find(e.Value, v)
			if i then
				table.remove(e.Value, i)
				sfx("ToggleOff", 1.1, 0.7)
			else
				table.insert(e.Value, v)
				sfx("ToggleOn", 1.1, 0.7)
			end
		else
			if e.Value == v then
				if opts.AllowNull then
					e.Value = nil
				end
			else
				e.Value = v
			end
			sfx("Click")
			task.delay(0.08, function()
				setOpen(false)
			end)
		end
		paintOptions(true)
		fire()
	end
	local function build()
		for _, b in pairs(buttons) do
			b:Destroy()
		end
		buttons = {}
		rows = {}
		for i, v in ipairs(e.Options) do
			local info = {}
			local data = e.OptionData[v]
			local b = create("TextButton", {
				Name = "Option",
				AutoButtonColor = false,
				Text = "",
				Size = UDim2.new(1, 0, 0, rowH),
				BackgroundColor3 = "ElementHover",
				BackgroundTransparency = 1,
				LayoutOrder = i,
				ZIndex = 6,
				Parent = optionList,
			})
			corner(5, b)
			local pad = 10
			if e.Multi then
				local box = create("Frame", { Name = "Box", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = "Field", ZIndex = 7, Parent = b })
				corner(5, box)
				stroke(box, 0.8)
				local boxFill = create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = box })
				corner(5, boxFill)
				gradient(boxFill, 45)
				local tick = icon(boxFill, "check", 12, "OnAccent", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 8 })
				info.BoxFill = boxFill
				info.CheckScale = create("UIScale", { Scale = 0, Parent = tick })
				pad = 32
			end
			if data and data.Icon then
				local img, ok = icon(b, data.Icon, 15, "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, pad, 0.5, 0), ZIndex = 7 })
				if ok then
					pad += 22
				else
					img:Destroy()
				end
			end
			info.Pad = pad
			local label = text({ Parent = b, Name = "Label", Text = v, Size = 13, Color = "SubText", Pos = UDim2.fromOffset(pad, 0), Sz = UDim2.new(1, -pad - 30, 1, 0), Truncate = true, Z = 7 })
			if data and data.Description then
				label.Size = UDim2.new(1, -pad - 30, 0, rowH * 0.55)
				text({ Parent = b, Text = tostring(data.Description), Size = 11, Color = "Dim", Pos = UDim2.new(0, pad, 0.5, 0), Sz = UDim2.new(1, -pad - 30, 0, rowH * 0.45), Truncate = true, Z = 7 })
			end
			if not e.Multi then
				local check = icon(b, "check", 13, "Text", { Name = "Check", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), ZIndex = 7 })
				info.CheckScale = create("UIScale", { Scale = 0, Parent = check })
			end
			info.Label = label
			rows[v] = info
			b.MouseEnter:Connect(function()
				if not isSelected(v) then
					tween(b, { BackgroundTransparency = 0.55 }, 0.1)
				end
				tween(label, { TextColor3 = Theme.Text }, 0.1)
				sfx("Hover")
			end)
			b.MouseLeave:Connect(function()
				if not isSelected(v) then
					tween(b, { BackgroundTransparency = 1 }, 0.12)
					tween(label, { TextColor3 = Theme.SubText }, 0.12)
				end
			end)
			b.Activated:Connect(function()
				choose(v)
			end)
			buttons[v] = b
		end
		paintOptions(false)
	end
	if e.Multi then
		toolButton("All", -48, function()
			e.Value = {}
			for _, v in ipairs(e.Options) do
				local b = buttons[v]
				if b and b.Visible then
					table.insert(e.Value, v)
				end
			end
			paintOptions(true)
			fire()
		end)
		toolButton("None", 0, function()
			e.Value = {}
			paintOptions(true)
			fire()
		end)
	end
	head.Activated:Connect(function()
		if e.Locked or recentLongPress() then
			return
		end
		setOpen(not open)
	end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = search.Text
		for v, b in pairs(buttons) do
			b.Visible = q == "" or fuzzyScore(q, v) > 0
		end
		if open then
			resize(false)
		end
	end)
	function e:Set(value, silent)
		self.Value = normalize(value)
		if not self.Multi and self.Value ~= nil and not table.find(self.Options, self.Value) and opts.Strict then
			self.Value = nil
		end
		paintOptions(true)
		if not silent then
			fire()
		elseif self.Flag then
			Library.Flags[self.Flag] = self.Value
		end
	end
	function e:Refresh(options, keep)
		setOptions(options)
		if not keep then
			if self.Multi then
				local kept = {}
				for _, v in ipairs(self.Value) do
					if table.find(self.Options, v) then
						table.insert(kept, v)
					end
				end
				self.Value = kept
			elseif self.Value and not table.find(self.Options, self.Value) then
				self.Value = nil
			end
		end
		build()
		resize(false)
	end
	e.SetValues = e.Refresh
	e.SetOptions = e.Refresh
	function e:Add(option)
		table.insert(self.Options, tostring(option))
		build()
		resize(false)
	end
	function e:Remove(option)
		local i = table.find(self.Options, tostring(option))
		if i then
			table.remove(self.Options, i)
			build()
			resize(false)
		end
	end
	if playersMode then
		local function refresh()
			task.defer(function()
				e:Refresh(playerNames(opts.IncludeSelf), true)
			end)
		end
		connect(Players.PlayerAdded, refresh)
		connect(Players.PlayerRemoving, refresh)
	end
	build()
	register(e, opts)
	paintOptions(false)
	return e
end
Section.AddDropdown = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Dropdown(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Text
	return self:Dropdown(opts)
end
Section.PlayerDropdown = function(self, opts)
	opts = opts or {}
	opts.Players = true
	return self:Dropdown(opts)
end

-- ======================================================================
-- Keybinds
-- ======================================================================
local Listening = nil -- the keybind waiting for a key

local function keybindCore(owner, pill, label, opts)
	local kb = {
		Type = "Keybind",
		Value = toKey(opts.Default or opts.Key),
		Mode = opts.Mode or "Toggle",
		State = false,
		Name = owner and owner.Name or tostring(opts.Name or "Keybind"),
		Listeners = {},
		Owner = owner,
	}
	local pillStroke = pill:FindFirstChildOfClass("UIStroke")
	local function show()
		label.Text = Listening == kb and "..." or keyName(kb.Value)
	end
	kb.Show = show
	local function stopListening()
		if Listening == kb then
			Listening = nil
		end
		if pillStroke then
			tween(pillStroke, { Color = Theme.Stroke, Transparency = 0.86 }, 0.15)
		end
		show()
	end
	function kb.Listen()
		if Listening and Listening ~= kb then
			Listening.Stop()
		end
		Listening = kb
		show()
		sfx("Click")
		if pillStroke then
			pillStroke.Color = Theme.AccentA
			tween(pillStroke, { Transparency = 0.1 }, 0.15)
		end
		task.spawn(function()
			while Listening == kb and pill.Parent do
				if pillStroke then
					tween(pillStroke, { Transparency = 0.6 }, 0.45, Enum.EasingStyle.Sine)
				end
				task.wait(0.45)
				if Listening ~= kb then
					break
				end
				if pillStroke then
					tween(pillStroke, { Transparency = 0.05 }, 0.45, Enum.EasingStyle.Sine)
				end
				task.wait(0.45)
			end
		end)
	end
	kb.Stop = stopListening
	function kb.SetKey(key, silent)
		kb.Value = toKey(key)
		show()
		if not silent then
			safeCall(opts.ChangedCallback or opts.Changed, kb.Value)
		end
	end
	function kb.Fire(state)
		kb.State = state
		safeCall(opts.Callback, state)
		for _, fn in ipairs(kb.Listeners) do
			safeCall(fn, state)
		end
		if owner and owner.Type == "Toggle" and opts.SyncToggle ~= false then
			if kb.Mode == "Hold" then
				owner:Set(state)
			elseif state ~= nil and kb.Mode == "Toggle" then
				owner:Set(not owner.Value)
			end
		end
	end
	function kb.Matches(input)
		local v = kb.Value
		return v ~= nil and (input.KeyCode == v or input.UserInputType == v)
	end
	return kb
end

connect(UserInputService.InputBegan, function(input, processed)
	if Library.Unloaded then
		return
	end
	if Listening then
		local kb = Listening
		if input.UserInputType == Enum.UserInputType.Keyboard then
			Listening = nil
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
				kb.SetKey(nil)
				sfx("Back")
			else
				kb.SetKey(input.KeyCode)
				sfx("Success", 1.2, 0.6)
			end
			kb.Stop()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
			Listening = nil
			kb.SetKey(input.UserInputType)
			kb.Stop()
		end
		return
	end
	if processed then
		return
	end
	for _, kb in ipairs(Library.Keybinds) do
		if not kb.Destroyed and kb.Matches(input) and kb.Mode ~= "Always" then
			if kb.Mode == "Hold" then
				kb.Fire(true)
			else
				kb.Fire(not kb.State)
			end
		end
	end
end)
connect(UserInputService.InputEnded, function(input)
	if Library.Unloaded then
		return
	end
	for _, kb in ipairs(Library.Keybinds) do
		if not kb.Destroyed and kb.Mode == "Hold" and kb.State and kb.Matches(input) then
			kb.Fire(false)
		end
	end
end)

local function keyPill(parent, order)
	local pill = create("TextButton", {
		Name = "Key",
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = "Field",
		LayoutOrder = order or 10,
		ZIndex = 7,
		Parent = parent,
	})
	corner(7, pill)
	stroke(pill, 0.86)
	padding(pill, 0, 9, 0, 9)
	create("UISizeConstraint", { MinSize = Vector2.new(34, 24), Parent = pill })
	local label = text({ Parent = pill, Text = "None", Font = "Mono", Size = 12, Color = "Text", XAlign = Enum.TextXAlignment.Center, Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 24), Z = 8 })
	pill.MouseEnter:Connect(function()
		tween(pill, { BackgroundColor3 = Theme.Background }, 0.12)
	end)
	pill.MouseLeave:Connect(function()
		tween(pill, { BackgroundColor3 = Theme.Field }, 0.12)
	end)
	return pill, label
end

local function modeItems(kb, after)
	local items = {}
	for _, mode in ipairs({ "Toggle", "Hold", "Always" }) do
		table.insert(items, {
			Name = "Mode: " .. mode,
			Icon = kb.Mode == mode and "circle-check" or "circle",
			Callback = function()
				kb.Mode = mode
				if mode == "Always" then
					kb.Fire(true)
				end
				safeCall(after)
			end,
		})
	end
	table.insert(items, { Name = "Clear key", Icon = "x", Callback = function()
		kb.SetKey(nil)
	end })
	return items
end

-- Phone version: instead of a key, an on-screen button you can place anywhere.
local function mobileKeyButton(window, kb, label, name)
	label.Text = "Button"
	local handle
	local owner = kb.Owner
	local linked = owner and owner.Type == "Toggle"
	local function toggleButton()
		if handle then
			handle.Destroy()
			handle = nil
			label.Text = "Button"
			return
		end
		handle = window:AddMobileButton({
			Name = name,
			Key = "kb_" .. name,
			Icon = linked and "toggle-right" or "zap",
			Toggle = kb.Mode ~= "Hold",
			Default = linked and owner.Value or kb.State,
			Callback = function(state)
				if linked then
					owner:Set(state)
				else
					kb.Fire(state)
				end
			end,
			OnRemove = function()
				handle = nil
				label.Text = "Button"
			end,
		})
		label.Text = "On screen"
	end
	if linked then
		owner:OnChanged(function(value)
			if handle then
				handle.Set(value, true)
			end
		end)
	end
	return toggleButton
end

-- Inline keybind used by Toggle:AddKeybind.
function Library._inlineKeybind(owner, parent, opts)
	local pill, label = keyPill(parent, 5)
	local kb = keybindCore(owner, pill, label, opts)
	kb.Width = owner.Window.Mobile and 60 or 34
	kb.DisplayName = opts.Name or owner.Name
	if owner.Window.Mobile then
		local toggleButton = mobileKeyButton(owner.Window, kb, label, kb.DisplayName)
		pill.Activated:Connect(function()
			sfx("Click")
			toggleButton()
		end)
	else
		pill.Activated:Connect(kb.Listen)
		kb.Show()
	end
	pill.MouseButton2Click:Connect(function()
		Library:ContextMenu(modeItems(kb))
	end)
	table.insert(Library.Keybinds, kb)
	if opts.Flag then
		local proxy = {
			Type = "Keybind",
			Flag = opts.Flag,
			Value = kb.Value,
			Set = function(self, key)
				kb.SetKey(key)
				self.Value = kb.Value
			end,
			OnChanged = function(self, fn)
				table.insert(kb.Listeners, fn)
			end,
		}
		kb.Proxy = proxy
		Library.Options[opts.Flag] = proxy
		local oldSet = kb.SetKey
		kb.SetKey = function(key, silent)
			oldSet(key, silent)
			proxy.Value = kb.Value
			Library.Flags[opts.Flag] = kb.Value
		end
	end
	function kb:OnChanged(fn)
		table.insert(kb.Listeners, fn)
	end
	function kb:GetState()
		return kb.State
	end
	return kb
end

function Section:Keybind(opts)
	opts = opts or {}
	local e = newElement(self, "Keybind", opts)
	local right = rightGroup(e)
	local pill, label = keyPill(right, 10)
	reserve(e, 60)
	local kb = keybindCore(e, pill, label, opts)
	kb.DisplayName = e.Name
	kb.HideFromList = opts.NoUI
	e.Core = kb
	e.Value = kb.Value
	e.Mode = kb.Mode
	local modeChip = text({ Parent = right, Text = kb.Mode:sub(1, 1), Font = "Bold", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromOffset(14, 14), Order = 5 })
	reserve(e, 14)
	local function syncMode()
		e.Mode = kb.Mode
		modeChip.Text = kb.Mode:sub(1, 1)
	end
	local origSet = kb.SetKey
	kb.SetKey = function(key, silent)
		origSet(key, silent)
		e.Value = kb.Value
		if e.Flag then
			Library.Flags[e.Flag] = kb.Value
		end
		Library.FlagChanged:Fire(e.Flag, kb.Value, e)
	end
	table.insert(kb.Listeners, function(state)
		e.State = state
		for _, fn in ipairs(e.Listeners) do
			safeCall(fn, state)
		end
	end)
	if self.Window.Mobile then
		local toggleButton = mobileKeyButton(self.Window, kb, label, e.Name)
		pill.Activated:Connect(function()
			sfx("Click")
			toggleButton()
		end)
	else
		pill.Activated:Connect(function()
			if e.Locked then
				return
			end
			kb.Listen()
		end)
		kb.Show()
	end
	e.ExtraContext = modeItems(kb, syncMode)
	function e:Set(key, silent)
		kb.SetKey(key, silent)
	end
	function e:SetMode(mode)
		kb.Mode = mode
		syncMode()
	end
	function e:GetState()
		return kb.State
	end
	function e:Press()
		kb.Fire(not kb.State)
	end
	e.State = false
	table.insert(Library.Keybinds, kb)
	register(e, opts)
	if kb.Mode == "Always" then
		task.defer(kb.Fire, true)
	end
	return e
end
Section.AddKeybind = Section.Keybind
Section.AddKeyPicker = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Keybind(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Text
	return self:Keybind(opts)
end

-- ======================================================================
-- Colour picker
-- ======================================================================
Library.RecentColors = {}
local ColorPresets = {
	rgb(255, 255, 255), rgb(160, 160, 170), rgb(30, 30, 36), rgb(255, 76, 76), rgb(255, 150, 60),
	rgb(255, 214, 70), rgb(70, 220, 120), rgb(40, 200, 255), rgb(70, 110, 255), rgb(170, 110, 255), rgb(255, 110, 200),
}

local function pushRecent(c)
	local list2 = Library.RecentColors
	for i = #list2, 1, -1 do
		if toHex(list2[i]) == toHex(c) then
			table.remove(list2, i)
		end
	end
	table.insert(list2, 1, c)
	while #list2 > 6 do
		table.remove(list2)
	end
end

-- Builds the picker panel inside a host element (the picker row itself, or a toggle).
local function colorPanel(host, state, onChange)
	local frame = host.Frame
	local hasAlpha = state.Alpha ~= nil
	local svH = host.Window.Mobile and 130 or 116
	local panel = create("Frame", { Name = "ColorPanel", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, host.TopHeight), Size = UDim2.new(1, -24, 0, 0), Visible = false, ZIndex = 8, Parent = frame })
	local y = 0
	local sv = create("Frame", { Name = "SV", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, -30, 0, svH), BackgroundColor3 = Color3.fromHSV(state.H, 1, 1), ZIndex = 8, Parent = panel })
	corner(8, sv)
	local white = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8, Parent = sv })
	corner(8, white)
	create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
	local black = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 9, Parent = sv })
	corner(8, black)
	create("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90, Parent = black })
	local svKnob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 11, Parent = sv })
	corner(UDim.new(1, 0), svKnob)
	stroke(svKnob, 0, 2, Color3.new(1, 1, 1))
	local svInner = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 11, Parent = svKnob })
	corner(UDim.new(1, 0), svInner)
	local hue = create("Frame", { Name = "Hue", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y), Size = UDim2.new(0, 18, 0, svH), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8, Parent = panel })
	corner(9, hue)
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
	end
	create("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90, Parent = hue })
	local hueKnob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, state.H), Size = UDim2.new(1, 6, 0, 6), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10, Parent = hue })
	corner(UDim.new(1, 0), hueKnob)
	stroke(hueKnob, 0.4, 1, Color3.new(0, 0, 0))
	y += svH + 8
	local alphaBar, alphaFill, alphaKnob
	if hasAlpha then
		alphaBar = create("Frame", { Name = "Alpha", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = rgb(200, 200, 205), ZIndex = 8, Parent = panel })
		corner(7, alphaBar)
		alphaFill = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 9, Parent = alphaBar })
		corner(7, alphaFill)
		create("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = alphaFill })
		alphaKnob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1 - state.Alpha, 0.5), Size = UDim2.fromOffset(6, 18), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10, Parent = alphaBar })
		corner(UDim.new(1, 0), alphaKnob)
		stroke(alphaKnob, 0.4, 1, Color3.new(0, 0, 0))
		y += 22
	end
	-- Hex + RGB inputs and quick buttons.
	local inputs = create("Frame", { Name = "Inputs", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 26), ZIndex = 8, Parent = panel })
	list(inputs, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local rgbRow = create("Frame", { Name = "RGB", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y + 31), Size = UDim2.new(1, 0, 0, 26), ZIndex = 8, Parent = panel })
	list(rgbRow, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local function inputBox(size, placeholder, order, parent)
		local b = create("TextBox", {
			Size = size,
			BackgroundColor3 = "Field",
			FontFace = "Mono",
			TextSize = 12,
			TextColor3 = "Text",
			PlaceholderText = placeholder,
			PlaceholderColor3 = "Dim",
			Text = "",
			ClearTextOnFocus = false,
			LayoutOrder = order,
			ZIndex = 9,
			Parent = parent or inputs,
		})
		corner(7, b)
		stroke(b, 0.88)
		return b
	end
	-- Row one: hex (fills the space) and three quick buttons. Row two: R, G and B.
	local hexBox = inputBox(UDim2.new(1, -(3 * 26 + 3 * 5), 1, 0), "#HEX", 1)
	local rBox = inputBox(UDim2.new(1 / 3, -4, 1, 0), "R", 1, rgbRow)
	local gBox = inputBox(UDim2.new(1 / 3, -4, 1, 0), "G", 2, rgbRow)
	local bBox = inputBox(UDim2.new(1 / 3, -4, 1, 0), "B", 3, rgbRow)
	local function smallButton(glyph, order, tip, fn)
		local b = create("ImageButton", { AutoButtonColor = false, BackgroundColor3 = "Field", Image = "", Size = UDim2.fromOffset(26, 26), LayoutOrder = order, ZIndex = 9, Parent = inputs })
		corner(7, b)
		stroke(b, 0.88)
		icon(b, glyph, 13, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 10 })
		b.Activated:Connect(function()
			sfx("Click")
			fn(b)
		end)
		attachTooltip(b, tip)
		return b
	end
	local rainbowButton
	smallButton("copy", 5, "Copy colour", function()
		Library.ColorClipboard = { Color = state.Color(), Alpha = state.Alpha }
		copyText("#" .. toHex(state.Color()))
	end)
	smallButton("clipboard-paste", 6, "Paste colour", function()
		local clip = Library.ColorClipboard
		if clip then
			state.H, state.S, state.V = clip.Color:ToHSV()
			if hasAlpha and clip.Alpha then
				state.Alpha = clip.Alpha
			end
			onChange(true)
		end
	end)
	rainbowButton = smallButton("rainbow", 7, "Rainbow", function(b)
		state.Rainbow = not state.Rainbow
		tween(b, { BackgroundColor3 = state.Rainbow and Theme.AccentA or Theme.Field }, 0.2)
		onChange(true)
	end)
	y += 31 + 34
	-- Swatches: accent colours, recent picks and presets.
	local swatches = create("Frame", { Name = "Swatches", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 20), ZIndex = 8, Parent = panel })
	list(swatches, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local function renderSwatches()
		for _, c in ipairs(swatches:GetChildren()) do
			if c:IsA("GuiButton") then
				c:Destroy()
			end
		end
		local colors = { Theme.AccentA, Theme.AccentB }
		for _, c in ipairs(Library.RecentColors) do
			table.insert(colors, c)
		end
		for _, c in ipairs(ColorPresets) do
			if #colors >= 10 then
				break
			end
			table.insert(colors, c)
		end
		for i, c in ipairs(colors) do
			if i > 10 then
				break
			end
			local b = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = c, Size = UDim2.fromOffset(17, 17), LayoutOrder = i, ZIndex = 9, Parent = swatches })
			corner(UDim.new(1, 0), b)
			stroke(b, 0.75)
			local sc = create("UIScale", { Parent = b })
			b.MouseEnter:Connect(function()
				tween(sc, { Scale = 1.2 }, 0.15, Enum.EasingStyle.Back)
			end)
			b.MouseLeave:Connect(function()
				tween(sc, { Scale = 1 }, 0.15)
			end)
			b.Activated:Connect(function()
				sfx("Pop", 1.2)
				state.H, state.S, state.V = c:ToHSV()
				state.Rainbow = false
				onChange(true)
			end)
		end
	end
	y += 28
	local height = y
	local function render()
		local c = state.Color()
		sv.BackgroundColor3 = Color3.fromHSV(state.H, 1, 1)
		svKnob.Position = UDim2.fromScale(state.S, 1 - state.V)
		svInner.BackgroundColor3 = c
		hueKnob.Position = UDim2.fromScale(0.5, state.H)
		if hasAlpha then
			alphaFill.BackgroundColor3 = c
			alphaKnob.Position = UDim2.fromScale(1 - state.Alpha, 0.5)
		end
		if not hexBox:IsFocused() then
			hexBox.Text = "#" .. toHex(c)
		end
		local r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)
		if not rBox:IsFocused() then
			rBox.Text = tostring(r)
		end
		if not gBox:IsFocused() then
			gBox.Text = tostring(g)
		end
		if not bBox:IsFocused() then
			bBox.Text = tostring(b)
		end
		rainbowButton.BackgroundColor3 = state.Rainbow and Theme.AccentA or Theme.Field
	end
	local function pressable(object, update)
		local hit = hitbox(object, 12)
		hit.InputBegan:Connect(function(input)
			if not isPress(input) then
				return
			end
			state.Rainbow = false
			local scroll = host.Page and host.Page.Scroll
			if scroll then
				scroll.ScrollingEnabled = false
			end
			update(input)
			startDrag(input, update, function()
				if scroll then
					scroll.ScrollingEnabled = true
				end
				onChange(false, true)
			end)
		end)
	end
	pressable(sv, function(input)
		state.S = math.clamp((input.Position.X - sv.AbsolutePosition.X) / math.max(1, sv.AbsoluteSize.X), 0, 1)
		state.V = 1 - math.clamp((input.Position.Y - sv.AbsolutePosition.Y) / math.max(1, sv.AbsoluteSize.Y), 0, 1)
		onChange(false)
	end)
	pressable(hue, function(input)
		state.H = math.clamp((input.Position.Y - hue.AbsolutePosition.Y) / math.max(1, hue.AbsoluteSize.Y), 0, 0.999)
		onChange(false)
	end)
	if hasAlpha then
		pressable(alphaBar, function(input)
			state.Alpha = 1 - math.clamp((input.Position.X - alphaBar.AbsolutePosition.X) / math.max(1, alphaBar.AbsoluteSize.X), 0, 1)
			onChange(false)
		end)
	end
	hexBox.FocusLost:Connect(function()
		local c = fromHex(hexBox.Text)
		if c then
			state.H, state.S, state.V = c:ToHSV()
			state.Rainbow = false
			onChange(true)
		else
			shake(hexBox)
			render()
		end
	end)
	local function rgbChanged()
		local r, g, b = tonumber(rBox.Text), tonumber(gBox.Text), tonumber(bBox.Text)
		if r and g and b then
			local c = rgb(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
			state.H, state.S, state.V = c:ToHSV()
			state.Rainbow = false
			onChange(true)
		else
			render()
		end
	end
	rBox.FocusLost:Connect(rgbChanged)
	gBox.FocusLost:Connect(rgbChanged)
	bBox.FocusLost:Connect(rgbChanged)
	local api = { Panel = panel, Height = height, Render = render }
	function api.SetOpen(open)
		if open then
			renderSwatches()
			panel.Visible = true
			render()
		else
			task.delay(0.3, function()
				if not api.IsOpen then
					panel.Visible = false
				end
			end)
		end
		api.IsOpen = open
	end
	return api
end

-- A picker's state: hue, saturation, value and optional alpha.
local function colorState(color, alpha)
	local h, s, v = color:ToHSV()
	local state = { H = h, S = s, V = v, Alpha = alpha, Rainbow = false }
	function state.Color()
		return Color3.fromHSV(state.H, state.S, state.V)
	end
	return state
end

local RainbowPickers = setmetatable({}, { __mode = "k" })
Ticker.Add(function(dt)
	for picker in pairs(RainbowPickers) do
		if picker.State.Rainbow and not picker.Destroyed then
			picker.State.H = (picker.State.H + dt * 0.12) % 1
			picker.State.S = math.max(picker.State.S, 0.6)
			picker.State.V = math.max(picker.State.V, 0.8)
			picker.Changed(false, false, true)
		end
	end
end)

local function swatchFrame(parent, order, slot)
	local swatch = create("TextButton", { Name = "Swatch", AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(38, 22), BackgroundColor3 = rgb(200, 200, 205), LayoutOrder = order or 10, ZIndex = 7, ClipsDescendants = true, Parent = parent })
	corner(7, swatch)
	stroke(swatch, 0.75)
	local solid = create("Frame", { Name = "Solid", Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 8, Parent = swatch })
	local alpha = create("Frame", { Name = "Alpha", Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 8, Parent = swatch })
	return swatch, solid, alpha
end

-- Shared logic for both the standalone picker and Toggle:AddColorpicker.
local function colorController(host, opts, swatch, solid, alphaPart, isInline)
	local default = fromHex(opts.Default or opts.Color) or Theme.AccentA
	local state = colorState(default, opts.Transparency)
	local picker = { State = state, Host = host, Value = default, Transparency = opts.Transparency, Listeners = {} }
	local panel
	local open = false
	local startColor
	local function show()
		local c = state.Color()
		solid.BackgroundColor3 = c
		alphaPart.BackgroundColor3 = c
		alphaPart.BackgroundTransparency = state.Alpha or 0
	end
	local function emit()
		picker.Value = state.Color()
		picker.Transparency = state.Alpha
		safeCall(opts.Callback, picker.Value, picker.Transparency)
		for _, fn in ipairs(picker.Listeners) do
			safeCall(fn, picker.Value, picker.Transparency)
		end
	end
	function picker.Changed(fromInput, released, rainbow)
		show()
		if panel and panel.IsOpen then
			panel.Render()
		end
		if state.Rainbow then
			RainbowPickers[picker] = true
		end
		emit()
	end
	local function ensurePanel()
		if not panel then
			panel = colorPanel(host, state, picker.Changed)
		end
		return panel
	end
	function picker.SetOpen(value)
		if host.OpenPanel and host.OpenPanel ~= picker then
			host.OpenPanel.SetOpen(false)
		end
		open = value
		local p = ensurePanel()
		p.SetOpen(open)
		host.OpenPanel = open and picker or nil
		host:SetActive(host.OpenPanel ~= nil)
		host:_resize(open and (host.BaseHeight + p.Height + 6) or host.BaseHeight)
		if open then
			startColor = state.Color()
			sfx("Pop")
		else
			if startColor and toHex(startColor) ~= toHex(state.Color()) then
				pushRecent(state.Color())
			end
			sfx("Click", 0.9, 0.6)
		end
	end
	function picker.Set(color, alpha)
		color = fromHex(color)
		if not color then
			return
		end
		state.H, state.S, state.V = color:ToHSV()
		if alpha ~= nil and state.Alpha ~= nil then
			state.Alpha = math.clamp(tonumber(alpha) or 0, 0, 1)
		end
		state.Rainbow = false
		picker.Changed()
	end
	swatch.Activated:Connect(function()
		if host.Locked then
			return
		end
		picker.SetOpen(not open)
	end)
	local sc = create("UIScale", { Parent = swatch })
	swatch.MouseEnter:Connect(function()
		tween(sc, { Scale = 1.08 }, 0.15, Enum.EasingStyle.Back)
	end)
	swatch.MouseLeave:Connect(function()
		tween(sc, { Scale = 1 }, 0.15)
	end)
	if opts.Rainbow then
		state.Rainbow = true
		RainbowPickers[picker] = true
	end
	show()
	return picker
end

function Library._inlineColor(owner, parent, opts)
	local swatch, solid, alphaPart = swatchFrame(parent, 4)
	swatch.Size = UDim2.fromOffset(30, 20)
	local picker = colorController(owner, opts, swatch, solid, alphaPart, true)
	local api = { Type = "Colorpicker", Value = picker.Value, Transparency = picker.Transparency, Picker = picker }
	table.insert(picker.Listeners, function(c, a)
		api.Value, api.Transparency = c, a
		if api.Flag then
			Library.Flags[api.Flag] = c
		end
	end)
	function api:Set(c, a)
		picker.Set(c, a)
	end
	api.SetValue = api.Set
	api.SetValueRGB = api.Set
	function api:OnChanged(fn)
		table.insert(picker.Listeners, fn)
	end
	if opts.Flag then
		api.Flag = opts.Flag
		Library.Options[opts.Flag] = api
		Library.Flags[opts.Flag] = api.Value
	end
	api.Default = picker.Value
	return api
end

function Section:Colorpicker(opts)
	opts = opts or {}
	local e = newElement(self, "Colorpicker", opts)
	local right = rightGroup(e)
	local swatch, solid, alphaPart = swatchFrame(right, 10)
	reserve(e, 38)
	local hexLabel = text({ Parent = right, Text = "", Font = "Mono", Size = 11, Color = "Dim", XAlign = Enum.TextXAlignment.Right, Sz = UDim2.fromOffset(58, 14), Order = 5 })
	reserve(e, 58)
	local head = hitbox(e.Frame, 5, UDim2.new(1, 0, 0, e.TopHeight))
	attachContext(head, function()
		return e:ContextItems()
	end)
	local picker = colorController(e, opts, swatch, solid, alphaPart, false)
	e.Picker = picker
	e.Value = picker.Value
	e.Transparency = picker.Transparency
	local function sync(c, a)
		e.Value, e.Transparency = c, a
		hexLabel.Text = "#" .. toHex(c)
		if e.Flag then
			Library.Flags[e.Flag] = c
		end
		for _, fn in ipairs(e.Listeners) do
			safeCall(fn, c, a)
		end
		Library.FlagChanged:Fire(e.Flag, c, e)
	end
	table.insert(picker.Listeners, sync)
	hexLabel.Text = "#" .. toHex(e.Value)
	head.Activated:Connect(function()
		if e.Locked or recentLongPress() then
			return
		end
		picker.SetOpen(e.OpenPanel ~= picker)
	end)
	function e:Set(color, alpha)
		picker.Set(color, alpha)
	end
	e.SetValueRGB = e.Set
	function e:SetRainbow(on)
		picker.State.Rainbow = on == true
		picker.Changed()
	end
	register(e, opts)
	return e
end
Section.ColorPicker = Section.Colorpicker
Section.AddColorPicker = function(self, idx, opts)
	if type(idx) == "table" then
		return self:Colorpicker(idx)
	end
	opts = opts or {}
	opts.Flag = idx
	opts.Name = opts.Name or opts.Title or opts.Text
	return self:Colorpicker(opts)
end
end
do

-- ======================================================================
-- Blocks: elements that size themselves to their content
-- ======================================================================
local function newBlock(container, kind, opts, card)
	opts = opts or {}
	if kind ~= "GameRow" then
		Library._L.static(opts.Name, opts.Title, opts.Content, opts.Text, opts.Desc, opts.Description)
	end
	container.Count += 1
	local frame = create("Frame", {
		Name = kind,
		BackgroundColor3 = "Element",
		BackgroundTransparency = card == false and 1 or 0.6,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = container.Count,
		ClipsDescendants = true,
		Parent = container.ElementParent or container.Frame,
	})
	local s
	if card ~= false then
		corner(10, frame)
		s = stroke(frame, 0.94)
	else
		s = stroke(frame, 1)
	end
	local e = setmetatable({
		Type = kind,
		Name = tostring(opts.Name or opts.Title or ""),
		Frame = frame,
		Stroke = s,
		Indicator = create("Frame", { Name = "Indicator", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Parent = frame }),
		Container = container,
		Section = container.Root,
		RootSection = container.Root,
		Page = container.Page,
		Window = container.Window,
		Height = 40,
		BaseHeight = 40,
		TopHeight = 40,
		Listeners = {},
		Opts = opts,
		Tooltip = opts.Tooltip,
		Auto = true,
		Hidden = false,
		NoReset = true,
		NoCopy = true,
	}, Element)
	e.Title = create("TextLabel", { Visible = false, Parent = frame })
	if card ~= false then
		frame.MouseEnter:Connect(function()
			tween(frame, { BackgroundTransparency = 0.3 }, 0.18)
		end)
		frame.MouseLeave:Connect(function()
			tween(frame, { BackgroundTransparency = 0.45 }, 0.18)
		end)
	end
	attachTooltip(frame, function()
		return e.Tooltip
	end)
	table.insert(container.Elements, e)
	if container.Root.AllElements then
		table.insert(container.Root.AllElements, e)
	end
	return e
end

-- Auto sized blocks just show or hide.
local baseSetVisible = Element.SetVisible
function Element:SetVisible(visible, instant)
	if self.Auto then
		self.Hidden = visible == false
		self.Frame.Visible = visible ~= false
		return
	end
	return baseSetVisible(self, visible, instant)
end

-- ======================================================================
-- Stepper: - value +
-- ======================================================================
function Section:Stepper(opts)
	opts = opts or {}
	local e = newElement(self, "Stepper", opts)
	local min, max = tonumber(opts.Min) or -math.huge, tonumber(opts.Max) or math.huge
	if min > max then
		min, max = max, min
	end
	local step = tonumber(opts.Step or opts.Increment) or 1
	local decimals = decimalsOf(step)
	e.Value = math.clamp(tonumber(opts.Default or opts.Value) or math.max(0, min), min, max)
	local right = rightGroup(e)
	local holder = create("Frame", { Name = "Stepper", BackgroundColor3 = "Field", Size = UDim2.fromOffset(112, 28), LayoutOrder = 10, ZIndex = 6, Parent = right })
	corner(9, holder)
	stroke(holder, 0.88)
	reserve(e, 112)
	local function sideButton(glyph, x, anchor)
		local b = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = "Element", BackgroundTransparency = 1, AnchorPoint = Vector2.new(anchor, 0), Position = UDim2.new(anchor, x, 0, 0), Size = UDim2.fromOffset(30, 28), ZIndex = 7, Parent = holder })
		corner(9, b)
		local img = icon(b, glyph, 14, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 8 })
		b.MouseEnter:Connect(function()
			tween(b, { BackgroundTransparency = 0.3 }, 0.12)
			tween(img, { ImageColor3 = Theme.Text }, 0.12)
		end)
		b.MouseLeave:Connect(function()
			tween(b, { BackgroundTransparency = 1 }, 0.12)
			tween(img, { ImageColor3 = Theme.SubText }, 0.12)
		end)
		return b, img
	end
	local minus = sideButton("minus", 0, 0)
	local plus = sideButton("plus", 0, 1)
	local box = create("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -60, 1, 0),
		FontFace = "Mono",
		TextSize = 13,
		TextColor3 = "Text",
		Text = "",
		ClearTextOnFocus = false,
		ZIndex = 7,
		Parent = holder,
	})
	local function label(v)
		local s = decimals > 0 and string.format("%." .. decimals .. "f", v) or tostring(math.floor(v + 0.5))
		return tostring(opts.Prefix or "") .. s .. tostring(opts.Suffix or "")
	end
	local scale = create("UIScale", { Parent = box })
	local function render(direction)
		box.Text = label(e.Value)
		if direction and Settings.Animations then
			box.Position = UDim2.fromOffset(30, direction * -6)
			tween(box, { Position = UDim2.fromOffset(30, 0) }, 0.2, Enum.EasingStyle.Back)
			scale.Scale = 1.15
			tween(scale, { Scale = 1 }, 0.2)
		end
	end
	function e:Set(value, silent)
		local v = math.clamp(round(tonumber(value) or self.Value, decimals), min, max)
		if v == self.Value then
			render()
			return
		end
		local direction = v > self.Value and 1 or -1
		self.Value = v
		render(direction)
		if not silent then
			self:_emit(v)
		end
	end
	local function repeater(button, delta)
		button.InputBegan:Connect(function(input)
			if not isPress(input) or e.Locked then
				return
			end
			local alive = true
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					alive = false
					conn:Disconnect()
				end
			end)
			e:Set(e.Value + delta)
			sfx("Click", delta > 0 and 1.1 or 0.9)
			task.spawn(function()
				task.wait(0.4)
				local wait = 0.12
				while alive and button.Parent do
					e:Set(e.Value + delta)
					sfx("Slide", delta > 0 and 1.3 or 1)
					task.wait(wait)
					wait = math.max(0.03, wait * 0.85)
				end
			end)
		end)
	end
	repeater(minus, -step)
	repeater(plus, step)
	box.FocusLost:Connect(function()
		local n = tonumber((box.Text:gsub("[^%d%.%-]", "")))
		if n then
			e:Set(n)
		else
			shake(holder)
		end
		render()
	end)
	register(e, opts)
	render()
	return e
end
Section.NumberInput = Section.Stepper

-- ======================================================================
-- Segmented control: a row of pills, one is picked
-- ======================================================================
function Section:Segmented(opts)
	opts = opts or {}
	local options = {}
	for _, v in ipairs(opts.Options or opts.Values or {}) do
		table.insert(options, tostring(v))
	end
	if #options == 0 then
		options = { "Off", "On" }
	end
	local textWidth = 0
	for _, v in ipairs(options) do
		textWidth = math.max(textWidth, measure(v, 12).X)
	end
	local segW = math.max(46, textWidth + 22)
	-- Short choices sit on the right of the title; longer ones get their own row.
	local inline = opts.Inline == true or (opts.Inline ~= false and #options <= 3 and segW * #options <= 130)
	local e = newElement(self, "Segmented", opts, (not inline) and (self.Window.RowHeight + 34) or nil)
	e.Options = options
	local default = opts.Default or opts.Value or options[1]
	if type(default) == "number" then
		default = options[default] or options[1]
	end
	e.Value = tostring(default)
	local bar = create("Frame", { Name = "Segments", BackgroundColor3 = "Field", ZIndex = 5, Parent = e.Frame })
	if inline then
		bar.AnchorPoint = Vector2.new(1, 0.5)
		bar.Position = UDim2.new(1, -10, 0, e.TopHeight / 2)
		bar.Size = UDim2.fromOffset(segW * #options + 6, 28)
		e.Title.Size = UDim2.new(1, -(segW * #options + 30), 0, 18)
	else
		bar.Position = UDim2.new(0, 10, 0, e.TopHeight - 4)
		bar.Size = UDim2.new(1, -20, 0, 30)
	end
	corner(9, bar)
	stroke(bar, 0.9)
	local hl = create("Frame", { Name = "Highlight", BackgroundColor3 = "AccentA", Size = UDim2.new(1 / #options, -4, 1, -6), Position = UDim2.new(0, 3, 0, 3), ZIndex = 5, Parent = bar })
	corner(7, hl)
	gradient(hl)
	local inner = create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 0), Size = UDim2.new(1, -6, 1, 0), ZIndex = 6, Parent = bar })
	local labels = {}
	for i, v in ipairs(options) do
		local b = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / #options, 0), Size = UDim2.fromScale(1 / #options, 1), ZIndex = 6, Parent = inner })
		local l = text({ Parent = b, Text = v, Font = "SemiBold", Size = 12, Color = "SubText", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1), Truncate = true, Z = 7 })
		labels[v] = l
		b.Activated:Connect(function()
			if e.Locked then
				return
			end
			if e.Value ~= v then
				sfx("Click")
			end
			e:Set(v)
		end)
		b.MouseEnter:Connect(function()
			if e.Value ~= v then
				tween(l, { TextColor3 = Theme.Text }, 0.12)
			end
		end)
		b.MouseLeave:Connect(function()
			if e.Value ~= v then
				tween(l, { TextColor3 = Theme.SubText }, 0.12)
			end
		end)
	end
	local function render(animate)
		local i = table.find(options, e.Value) or 1
		local target = UDim2.new((i - 1) / #options, 3 - (i - 1) * 6 / #options, 0, 3)
		if animate and Settings.Animations then
			tween(hl, { Position = target }, 0.35, Enum.EasingStyle.Back)
		else
			hl.Position = target
		end
		hl.Size = UDim2.new(1 / #options, -6 / #options, 1, -6)
		for v, l in pairs(labels) do
			paint(l, { TextColor3 = v == e.Value and Theme.OnAccent or Theme.SubText }, animate, 0.2)
		end
	end
	painter(function()
		render(false)
	end)
	function e:Set(value, silent)
		if type(value) == "number" then
			value = options[value]
		end
		value = tostring(value)
		if not table.find(options, value) or value == self.Value then
			return
		end
		self.Value = value
		render(true)
		if not silent then
			self:_emit(value)
		end
	end
	register(e, opts)
	render(false)
	return e
end
Section.SegmentedControl = Section.Segmented
Section.Switcher = Section.Segmented

-- ======================================================================
-- Radio (one of many) and Checkboxes (many of many)
-- ======================================================================
local function choiceList(self, opts, multi)
	opts = opts or {}
	local options = {}
	for _, v in ipairs(opts.Options or opts.Values or {}) do
		table.insert(options, tostring(v))
	end
	local rowH = self.Window.Mobile and 34 or 28
	local e = newElement(self, multi and "Checkboxes" or "Radio", opts, self.Window.RowHeight + #options * rowH)
	e.Options = options
	if multi then
		e.Value = {}
		for k, v in pairs(opts.Default or {}) do
			if v == true then
				table.insert(e.Value, tostring(k))
			elseif type(k) == "number" then
				table.insert(e.Value, tostring(v))
			end
		end
	else
		e.Value = opts.Default ~= nil and tostring(opts.Default) or options[1]
	end
	local holder = create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, e.TopHeight - 6), Size = UDim2.new(1, -20, 0, #options * rowH), ZIndex = 4, Parent = e.Frame })
	local rows = {}
	for i, v in ipairs(options) do
		local b = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = "ElementHover", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, (i - 1) * rowH), Size = UDim2.new(1, 0, 0, rowH - 2), ZIndex = 5, Parent = holder })
		corner(7, b)
		local mark = create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = "Field", ZIndex = 6, Parent = b })
		corner(multi and UDim.new(0, 5) or UDim.new(1, 0), mark)
		local markStroke = stroke(mark, 0.75)
		local dot = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = multi and UDim2.fromScale(1, 1) or UDim2.fromOffset(8, 8), BackgroundColor3 = "AccentA", ZIndex = 7, Parent = mark })
		corner(multi and UDim.new(0, 5) or UDim.new(1, 0), dot)
		gradient(dot, 45)
		local dotScale = create("UIScale", { Scale = 0, Parent = dot })
		if multi then
			icon(dot, "check", 11, "OnAccent", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 8 })
		end
		local l = text({ Parent = b, Text = v, Size = 13, Color = "SubText", Pos = UDim2.fromOffset(30, 0), Sz = UDim2.new(1, -36, 1, 0), Truncate = true, Z = 6 })
		rows[v] = { Button = b, Scale = dotScale, Label = l, Stroke = markStroke }
		b.MouseEnter:Connect(function()
			tween(b, { BackgroundTransparency = 0.6 }, 0.1)
		end)
		b.MouseLeave:Connect(function()
			tween(b, { BackgroundTransparency = 1 }, 0.12)
		end)
		b.Activated:Connect(function()
			if e.Locked then
				return
			end
			if multi then
				local list3 = table.clone(e.Value)
				local idx = table.find(list3, v)
				if idx then
					table.remove(list3, idx)
				else
					table.insert(list3, v)
				end
				sfx(idx and "ToggleOff" or "ToggleOn", 1.15, 0.7)
				e:Set(list3)
			else
				if e.Value ~= v then
					sfx("Click")
				end
				e:Set(v)
			end
		end)
	end
	local function isOn(v)
		if multi then
			return table.find(e.Value, v) ~= nil
		end
		return e.Value == v
	end
	local function render(animate)
		for v, r in pairs(rows) do
			local on = isOn(v)
			if animate and Settings.Animations then
				tween(r.Scale, { Scale = on and 1 or 0 }, on and 0.3 or 0.15, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
			else
				r.Scale.Scale = on and 1 or 0
			end
			paint(r.Label, { TextColor3 = on and Theme.Text or Theme.SubText }, animate, 0.15)
			paint(r.Stroke, { Transparency = on and 1 or 0.75 }, animate, 0.15)
		end
	end
	painter(function()
		render(false)
	end)
	function e:Set(value, silent)
		if multi then
			local out = {}
			for k, v in pairs(type(value) == "table" and value or {}) do
				if v == true then
					table.insert(out, tostring(k))
				elseif type(k) == "number" and table.find(options, tostring(v)) then
					table.insert(out, tostring(v))
				end
			end
			self.Value = out
			render(true)
			if not silent then
				self:_emit(table.clone(out))
			end
		else
			value = tostring(value)
			if not table.find(options, value) or value == self.Value then
				return
			end
			self.Value = value
			render(true)
			if not silent then
				self:_emit(value)
			end
		end
	end
	register(e, opts)
	render(false)
	return e
end

function Section:Radio(opts)
	return choiceList(self, opts, false)
end
Section.RadioGroup = Section.Radio
function Section:Checkboxes(opts)
	return choiceList(self, opts, true)
end
Section.CheckboxGroup = Section.Checkboxes

-- ======================================================================
-- Chips: tags that wrap onto new lines
-- ======================================================================
function Section:Chips(opts)
	opts = opts or {}
	local e = newBlock(self, "Chips", opts)
	padding(e.Frame, 10, 10, 10, 10)
	list(e.Frame, 8)
	e.Name = tostring(opts.Name or "")
	if e.Name ~= "" then
		text({ Parent = e.Frame, Text = e.Name, Font = "SemiBold", Size = 14, Height = 18, Order = 1 })
	end
	e.Multi = opts.Multi ~= false
	e.Options = {}
	for _, v in ipairs(opts.Options or opts.Values or {}) do
		table.insert(e.Options, tostring(v))
	end
	if e.Multi then
		e.Value = {}
		for _, v in ipairs(type(opts.Default) == "table" and opts.Default or {}) do
			table.insert(e.Value, tostring(v))
		end
	else
		e.Value = opts.Default and tostring(opts.Default) or nil
	end
	e.Callback = opts.Callback
	local wrap = create("Frame", { Name = "Wrap", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = e.Frame })
	local layout = list(wrap, 6, Enum.FillDirection.Horizontal)
	pcall(function()
		layout.Wraps = true
	end)
	local chips = {}
	local function isOn(v)
		if e.Multi then
			return table.find(e.Value, v) ~= nil
		end
		return e.Value == v
	end
	local function render(animate)
		for v, c in pairs(chips) do
			local on = isOn(v)
			paint(c.Fill, { BackgroundTransparency = on and 0 or 1 }, animate, 0.18)
			paint(c.Label, { TextColor3 = on and Theme.OnAccent or Theme.SubText }, animate, 0.18)
			paint(c.Stroke, { Transparency = on and 1 or 0.82 }, animate, 0.18)
		end
	end
	painter(function()
		render(false)
	end)
	local function build()
		for _, c in pairs(chips) do
			c.Button:Destroy()
		end
		chips = {}
		for i, v in ipairs(e.Options) do
			-- The label carries the side padding so the fill always covers the whole chip.
			local b = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = "Field", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, Parent = wrap })
			corner(UDim.new(1, 0), b)
			local s = stroke(b, 0.82)
			local fill = create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = b })
			corner(UDim.new(1, 0), fill)
			gradient(fill)
			local l = text({ Parent = b, Text = v, Font = "SemiBold", Size = 12, Color = "SubText", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 28), Z = 2 })
			padding(l, 0, 13, 0, 13)
			local sc = create("UIScale", { Parent = b })
			b.Activated:Connect(function()
				if e.Locked then
					return
				end
				tween(sc, { Scale = 0.92 }, 0.06)
				task.delay(0.07, function()
					tween(sc, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
				end)
				if e.Multi then
					local list4 = table.clone(e.Value)
					local idx = table.find(list4, v)
					if idx then
						table.remove(list4, idx)
					else
						table.insert(list4, v)
					end
					sfx(idx and "ToggleOff" or "ToggleOn", 1.2, 0.6)
					e:Set(list4)
				else
					sfx("Click")
					if e.Value == v then
						e:Set(nil)
					else
						e:Set(v)
					end
				end
			end)
			chips[v] = { Button = b, Fill = fill, Label = l, Stroke = s }
		end
		render(false)
	end
	function e:Set(value, silent)
		if self.Multi then
			local out = {}
			for _, v in ipairs(type(value) == "table" and value or {}) do
				table.insert(out, tostring(v))
			end
			self.Value = out
		else
			self.Value = value ~= nil and tostring(value) or nil
		end
		render(true)
		if not silent then
			self:_emit(self.Multi and table.clone(self.Value) or self.Value)
		end
	end
	function e:Refresh(options)
		self.Options = {}
		for _, v in ipairs(options or {}) do
			table.insert(self.Options, tostring(v))
		end
		build()
	end
	build()
	e.NoReset, e.NoCopy = false, false
	register(e, opts)
	return e
end
Section.Tags = Section.Chips

-- ======================================================================
-- Text blocks
-- ======================================================================
function Section:Paragraph(opts, content)
	if type(opts) == "string" then
		opts = { Title = opts, Content = content }
	end
	opts = opts or {}
	local e = newBlock(self, "Paragraph", opts)
	padding(e.Frame, 10, 12, 11, 12)
	list(e.Frame, 4)
	local x = 0
	local headRow
	if opts.Icon then
		headRow = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1, Parent = e.Frame })
		local img, ok = icon(headRow, opts.Icon, 16, "AccentA", { Position = UDim2.fromOffset(0, 1) })
		if ok then
			x = 22
		else
			img:Destroy()
		end
	end
	local titleText = tostring(opts.Title or opts.Name or "")
	local title = text({ Parent = headRow or e.Frame, Text = titleText, Font = "Bold", Size = 14, Rich = true, Pos = UDim2.fromOffset(x, 0), Sz = UDim2.new(1, -x, 0, 18), Truncate = true, Order = 1 })
	title.Visible = titleText ~= ""
	if headRow then
		headRow.Visible = titleText ~= "" or x > 0
	end
	local body = text({
		Parent = e.Frame,
		Text = tostring(opts.Content or opts.Text or opts.Desc or ""),
		Color = "SubText",
		Size = 13,
		Wrap = true,
		Rich = true,
		YAlign = Enum.TextYAlignment.Top,
		Auto = Enum.AutomaticSize.Y,
		Sz = UDim2.new(1, 0, 0, 0),
		Order = 2,
	})
	e.Name = titleText
	e.Body = body
	e.TitleLabel = title
	function e:SetContent(t)
		body.Text = tostring(t)
	end
	e.SetDesc = e.SetContent
	e.SetText = e.SetContent
	function e:SetTitle(t)
		title.Text = tostring(t)
		title.Visible = tostring(t) ~= ""
		self.Name = tostring(t)
	end
	function e:Set(titleValue, contentValue)
		if contentValue ~= nil then
			self:SetTitle(titleValue)
			self:SetContent(contentValue)
		else
			self:SetContent(titleValue)
		end
	end
	return e
end
Section.AddParagraph = Section.Paragraph

function Section:Label(value, opts)
	if type(value) == "table" then
		opts = value
		value = opts.Text or opts.Name or opts.Title
	end
	opts = opts or {}
	local e = newBlock(self, "Label", opts, false)
	padding(e.Frame, 2, 4, 2, 4)
	local row = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = e.Frame })
	local x = 0
	if opts.Icon then
		local img, ok = icon(row, opts.Icon, 14, opts.Color or "SubText", { Position = UDim2.fromOffset(0, 2) })
		if ok then
			x = 20
		else
			img:Destroy()
		end
	end
	local label = text({
		Parent = row,
		Text = tostring(value or ""),
		Color = opts.Color or "SubText",
		Size = opts.Size or 13,
		Wrap = true,
		Rich = true,
		XAlign = opts.Center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Auto = Enum.AutomaticSize.Y,
		Pos = UDim2.fromOffset(x, 0),
		Sz = UDim2.new(1, -x, 0, 0),
	})
	e.Label = label
	e.Name = tostring(value or "")
	function e:SetText(t)
		label.Text = tostring(t)
		self.Name = tostring(t)
	end
	e.Set = e.SetText
	e.SetTitle = e.SetText
	return e
end
Section.AddLabel = Section.Label

function Section:Divider(label)
	if type(label) == "table" then
		label = label.Text or label.Name or label.Title
	end
	self.Count += 1
	local frame = create("Frame", { Name = "Divider", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, label and 20 or 9), LayoutOrder = self.Count, Parent = self.ElementParent or self.Frame })
	if label then
		local l = text({ Parent = frame, Text = tostring(label):upper(), Font = "Bold", Size = 10, Color = "Dim", XAlign = Enum.TextXAlignment.Center, Anchor = Vector2.new(0.5, 0.5), Pos = UDim2.fromScale(0.5, 0.5), Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 14) })
		local w = measure(tostring(label):upper(), 10).X / 2 + 10
		create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.9, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.new(0.5, -w - 2, 0, 1), Parent = frame })
		create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.9, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.new(0.5, -w - 2, 0, 1), Parent = frame })
		l.Name = "Label"
	else
		create("Frame", { BackgroundColor3 = "Stroke", BackgroundTransparency = 0.9, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.new(1, -4, 0, 1), Parent = frame })
	end
	return { Frame = frame, SetVisible = function(_, v)
		frame.Visible = v
	end }
end
Section.AddDivider = Section.Divider

function Section:Spacer(height)
	self.Count += 1
	local frame = create("Frame", { Name = "Spacer", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, tonumber(height) or 8), LayoutOrder = self.Count, Parent = self.ElementParent or self.Frame })
	return { Frame = frame }
end

-- ======================================================================
-- Media
-- ======================================================================
function Section:Image(opts)
	if type(opts) ~= "table" then
		opts = { Image = opts }
	end
	local e = newBlock(self, "Image", opts)
	padding(e.Frame, 8, 8, 8, 8)
	list(e.Frame, 6)
	local img = create("ImageLabel", {
		BackgroundColor3 = "Field",
		Image = iconId(opts.Image or opts.Id) or tostring(opts.Image or ""),
		ScaleType = opts.ScaleType or Enum.ScaleType.Crop,
		Size = UDim2.new(1, 0, 0, tonumber(opts.Height) or 140),
		LayoutOrder = 1,
		Parent = e.Frame,
	})
	corner(8, img)
	if opts.Caption then
		text({ Parent = e.Frame, Text = tostring(opts.Caption), Size = 12, Color = "SubText", Wrap = true, Auto = Enum.AutomaticSize.Y, Sz = UDim2.new(1, 0, 0, 0), Order = 2 })
	end
	e.Image = img
	function e:SetImage(id)
		img.Image = iconId(id) or tostring(id)
	end
	e.Set = e.SetImage
	return e
end

-- Shows a model (or your character) you can spin around.
function Section:Viewport(opts)
	opts = opts or {}
	local e = newBlock(self, "Viewport", opts)
	padding(e.Frame, 8, 8, 8, 8)
	local height = tonumber(opts.Height) or 180
	local vp = create("ViewportFrame", {
		BackgroundColor3 = "Field",
		Size = UDim2.new(1, 0, 0, height),
		Ambient = rgb(180, 180, 190),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -0.5),
		Parent = e.Frame,
	})
	corner(8, vp)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	local model, angle, dragging = nil, 0, false
	local center, distance = Vector3.zero, 8
	local function load(object)
		if model then
			model:Destroy()
			model = nil
		end
		if object == nil or object == "Character" then
			object = LocalPlayer.Character
		end
		if typeof(object) ~= "Instance" then
			return
		end
		local ok, clone = pcall(function()
			local old = object.Archivable
			object.Archivable = true
			local c = object:Clone()
			object.Archivable = old
			return c
		end)
		if not ok or not clone then
			return
		end
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		clone.Parent = vp
		model = clone
		pcall(function()
			local cf, size = clone:GetBoundingBox()
			center = cf.Position
			distance = math.max(size.X, size.Y, size.Z) * 1.6 + 2
		end)
	end
	load(opts.Object or opts.Model)
	local hit = hitbox(vp, 3)
	hit.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		dragging = true
		local start, startAngle = input.Position, angle
		local scroll = e.Page and e.Page.Scroll
		if scroll then
			scroll.ScrollingEnabled = false
		end
		startDrag(input, function(m)
			angle = startAngle + (m.Position.X - start.X) * 0.012
		end, function()
			dragging = false
			if scroll then
				scroll.ScrollingEnabled = true
			end
		end)
	end)
	Ticker.Add(function(dt)
		if not vp.Parent then
			return true
		end
		if not dragging and opts.Spin ~= false then
			angle += dt * 0.6
		end
		local pos = center + Vector3.new(math.sin(angle) * distance, distance * 0.15, math.cos(angle) * distance)
		cam.CFrame = CFrame.lookAt(pos, center)
	end)
	e.ViewportFrame = vp
	function e:SetObject(object)
		load(object)
	end
	e.Set = e.SetObject
	return e
end

-- ======================================================================
-- Progress bar
-- ======================================================================
function Section:Progress(opts)
	opts = opts or {}
	local e = newElement(self, "Progress", opts, self.Window.RowHeight + 14)
	local max = math.max(tonumber(opts.Max) or 100, 1e-6)
	e.Value = math.clamp(tonumber(opts.Default or opts.Value) or 0, 0, max)
	local percent = text({ Parent = e.Frame, Text = "", Font = "Mono", Size = 12, Color = "SubText", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, -12, 0, e.Desc and 8 or (self.Window.RowHeight - 18) / 2), Sz = UDim2.fromOffset(90, 18), Z = 3 })
	e.Title.Size = UDim2.new(1, -120, 0, 18)
	local track = create("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(1, -24, 0, 8), BackgroundColor3 = "Field", ZIndex = 3, Parent = e.Frame })
	corner(UDim.new(1, 0), track)
	stroke(track, 0.9)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = "AccentA", ClipsDescendants = true, ZIndex = 4, Parent = track })
	corner(UDim.new(1, 0), fill)
	local fillGradient = gradient(fill)
	local shine = create("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = fill })
	local shineGradient = create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0), Parent = shine })
	tween(shineGradient, { Offset = Vector2.new(1, 0) }, 1.6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1)
	local function render(animate)
		local a = max > 0 and e.Value / max or 0
		paint(fill, { Size = UDim2.fromScale(a, 1) }, animate, 0.45)
		if opts.Format then
			local ok, s = pcall(opts.Format, e.Value, max)
			percent.Text = ok and tostring(s) or ""
		elseif opts.Suffix then
			percent.Text = abbreviate(e.Value) .. tostring(opts.Suffix)
		else
			percent.Text = math.floor(a * 100 + 0.5) .. "%"
		end
		if opts.Color then
			fillGradient.Enabled = false
			fill.BackgroundColor3 = typeof(opts.Color) == "Color3" and opts.Color or Theme[opts.Color] or Theme.AccentA
		end
	end
	function e:Set(value, newMax)
		if newMax then
			max = math.max(tonumber(newMax) or max, 1e-6)
		end
		self.Value = math.clamp(tonumber(value) or 0, 0, max)
		render(true)
		for _, fn in ipairs(self.Listeners) do
			safeCall(fn, self.Value)
		end
	end
	function e:SetMax(v)
		max = math.max(tonumber(v) or max, 1e-6)
		render(true)
	end
	e.NoReset = true
	e.NoSave = true
	register(e, opts)
	render(false)
	return e
end
Section.ProgressBar = Section.Progress

-- ======================================================================
-- Stat cards: little live numbers in a grid
-- ======================================================================
function Section:Stats(items, opts)
	opts = opts or {}
	if type(items) == "table" and items.Items then
		opts = items
		items = items.Items
	end
	local e = newBlock(self, "Stats", opts, false)
	local columns = opts.Columns or (self.Window.Mobile and 2 or ((self.Side == "Full") and 4 or 2))
	local grid = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = e.Frame })
	create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(6, 6),
		CellSize = UDim2.new(1 / columns, -6 + 6 / columns, 0, 58),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local cards = {}
	local function addCard(item, i)
		local card = create("Frame", { BackgroundColor3 = "Element", BackgroundTransparency = 0.4, LayoutOrder = i, Parent = grid })
		corner(10, card)
		stroke(card, 0.94)
		local tile = create("Frame", { Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = item.Color or "AccentA", BackgroundTransparency = 0.82, Parent = card })
		corner(9, tile)
		icon(tile, item.Icon or "activity", 16, item.Color or "AccentA", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		local value = text({ Parent = card, Text = tostring(item.Value or "0"), Font = "Bold", Size = 17, Pos = UDim2.fromOffset(50, 10), Sz = UDim2.new(1, -58, 0, 20), Truncate = true })
		Library._L.static(item.Name)
		local label = text({ Parent = card, Text = tostring(item.Name or ""), Size = 11, Color = "SubText", Pos = UDim2.fromOffset(50, 31), Sz = UDim2.new(1, -58, 0, 14), Truncate = true })
		cards[tostring(item.Name or i)] = { Value = value, Label = label, Current = tonumber(item.Value), Format = item.Format }
	end
	for i, item in ipairs(items or {}) do
		addCard(item, i)
	end
	-- Numbers count up/down to the new value.
	function e:Set(name, value)
		local c = cards[tostring(name)]
		if not c then
			return
		end
		local target = tonumber(value)
		local fmt = c.Format or abbreviate
		if not target or not c.Current or not Settings.Animations then
			c.Value.Text = target and fmt(target) or tostring(value)
			c.Current = target
			return
		end
		local from = c.Current
		c.Current = target
		if c.Job then
			Ticker.Remove(c.Job)
		end
		local t = 0
		c.Job = Ticker.Add(function(dt)
			t = math.min(1, t + dt / 0.6)
			local eased = 1 - (1 - t) ^ 3
			local v = from + (target - from) * eased
			c.Value.Text = fmt(math.abs(target) >= 1000 and math.floor(v + 0.5) or (target % 1 == 0 and math.floor(v + 0.5) or round(v, 2)))
			if t >= 1 then
				c.Value.Text = fmt(target)
				c.Job = nil
				return true
			end
		end)
	end
	function e:Get(name)
		local c = cards[tostring(name)]
		return c and c.Current
	end
	function e:Add(item)
		local n = 0
		for _ in pairs(cards) do
			n += 1
		end
		addCard(item, n + 1)
	end
	return e
end
Section.InfoGrid = Section.Stats
Section.StatCards = Section.Stats

-- ======================================================================
-- Graph: a live bar chart (fps, coins per minute...)
-- ======================================================================
function Section:Graph(opts)
	opts = opts or {}
	local e = newBlock(self, "Graph", opts)
	padding(e.Frame, 10, 12, 10, 12)
	local count = tonumber(opts.Bars or opts.Max) or 36
	local height = tonumber(opts.Height) or 64
	local head = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Parent = e.Frame })
	text({ Parent = head, Text = tostring(opts.Name or opts.Title or "Graph"), Font = "SemiBold", Size = 14, Sz = UDim2.new(1, -90, 1, 0), Truncate = true })
	local current = text({ Parent = head, Text = "0", Font = "Mono", Size = 12, Color = "AccentA", XAlign = Enum.TextXAlignment.Right, Anchor = Vector2.new(1, 0), Pos = UDim2.fromScale(1, 0), Sz = UDim2.new(0, 90, 1, 0) })
	local area = create("Frame", { BackgroundColor3 = "Field", BackgroundTransparency = 0.3, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, height), ClipsDescendants = true, Parent = e.Frame })
	corner(8, area)
	create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24 + height), Size = UDim2.new(1, 0, 0, 0), Parent = e.Frame })
	local bars = {}
	for i = 1, count do
		local b = create("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new((i - 1) / count, 1, 1, -2),
			Size = UDim2.new(1 / count, -2, 0, 0),
			BackgroundColor3 = "AccentA",
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Parent = area,
		})
		corner(2, b)
		bars[i] = b
	end
	local values = {}
	local suffix = tostring(opts.Suffix or "")
	local function render()
		local top = tonumber(opts.Ceiling) or 0
		for _, v in ipairs(values) do
			top = math.max(top, v)
		end
		top = math.max(top, 1e-6)
		for i = 1, count do
			local v = values[#values - count + i]
			local b = bars[i]
			if v then
				local h = math.max(2, (v / top) * (height - 6))
				paint(b, { Size = UDim2.new(1 / count, -2, 0, h) }, true, 0.2)
				b.BackgroundTransparency = i == count and 0 or 0.25 + (1 - i / count) * 0.45
			else
				b.Size = UDim2.new(1 / count, -2, 0, 0)
			end
		end
	end
	function e:Push(v)
		v = tonumber(v) or 0
		table.insert(values, v)
		while #values > count do
			table.remove(values, 1)
		end
		current.Text = abbreviate(v) .. suffix
		render()
	end
	e.Add = e.Push
	function e:Clear()
		table.clear(values)
		render()
	end
	return e
end

-- ======================================================================
-- Console: a log you can write to
-- ======================================================================
function Section:Console(opts)
	opts = opts or {}
	local e = newBlock(self, "Console", opts)
	padding(e.Frame, 10, 10, 10, 10)
	local height = tonumber(opts.Height) or 150
	local head = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Parent = e.Frame })
	icon(head, "terminal", 15, "AccentA", { Position = UDim2.fromOffset(2, 3) })
	text({ Parent = head, Text = tostring(opts.Name or opts.Title or "Console"), Font = "SemiBold", Size = 14, Pos = UDim2.fromOffset(24, 0), Sz = UDim2.new(1, -110, 1, 0), Truncate = true })
	local function headButton(glyph, x, tip, fn)
		local b = create("ImageButton", { AutoButtonColor = false, BackgroundColor3 = "Field", Image = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 0), Size = UDim2.fromOffset(24, 22), Parent = head })
		corner(6, b)
		icon(b, glyph, 13, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		b.Activated:Connect(function()
			sfx("Click")
			fn()
		end)
		attachTooltip(b, tip)
	end
	local scroll = create("ScrollingFrame", {
		BackgroundColor3 = "Field",
		BackgroundTransparency = 0.2,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, height),
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "AccentA",
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = e.Frame,
	})
	corner(8, scroll)
	padding(scroll, 6, 8, 6, 8)
	list(scroll, 2)
	create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28 + height), Size = UDim2.new(1, 0, 0, 0), Parent = e.Frame })
	local lines = {}
	local maxLines = tonumber(opts.MaxLines) or 200
	local colors = { Info = "SubText", Success = "Success", Warning = "Warning", Error = "Error", Accent = "AccentA" }
	local order = 0
	function e:Log(message, kind)
		order += 1
		local stamp = opts.Timestamps == false and "" or ("<font color=\"#" .. toHex(Theme.Dim) .. "\">" .. os.date("%H:%M:%S") .. "</font>  ")
		local line = text({ Parent = scroll, Text = stamp .. tostring(message), Font = "Mono", Size = 12, Color = colors[kind or "Info"] or "SubText", Wrap = true, Rich = true, Auto = Enum.AutomaticSize.Y, Sz = UDim2.new(1, 0, 0, 0), Order = order })
		table.insert(lines, { Label = line, Text = os.date("%H:%M:%S") .. " " .. tostring(message) })
		while #lines > maxLines do
			table.remove(lines, 1).Label:Destroy()
		end
		task.defer(function()
			pcall(function()
				scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
			end)
		end)
	end
	e.Print = e.Log
	e.Add = e.Log
	function e:Clear()
		for _, l in ipairs(lines) do
			l.Label:Destroy()
		end
		table.clear(lines)
	end
	function e:GetText()
		local out = {}
		for _, l in ipairs(lines) do
			table.insert(out, l.Text)
		end
		return table.concat(out, "\n")
	end
	headButton("trash-2", 0, "Clear", function()
		e:Clear()
	end)
	headButton("copy", -28, "Copy all", function()
		copyText(e:GetText())
		Library:Notify({ Title = "Copied", Content = #lines .. " lines copied.", Duration = 2 })
	end)
	return e
end
Section.Log = Section.Console

-- ======================================================================
-- Code block, links and cards
-- ======================================================================
function Section:Code(opts)
	if type(opts) == "string" then
		opts = { Text = opts }
	end
	opts = opts or {}
	local e = newBlock(self, "Code", opts)
	padding(e.Frame, 10, 10, 10, 10)
	list(e.Frame, 6)
	local head = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, Parent = e.Frame })
	text({ Parent = head, Text = tostring(opts.Name or opts.Title or "Code"), Font = "SemiBold", Size = 13, Color = "SubText", Sz = UDim2.new(1, -70, 1, 0), Truncate = true })
	local copy = create("TextButton", { AutoButtonColor = false, Text = "Copy", FontFace = "SemiBold", TextSize = 12, TextColor3 = "Text", BackgroundColor3 = "Field", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(56, 22), Parent = head })
	corner(6, copy)
	stroke(copy, 0.88)
	local box = create("Frame", { BackgroundColor3 = "Field", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = e.Frame })
	corner(8, box)
	padding(box, 8, 10, 8, 10)
	local code = text({ Parent = box, Text = tostring(opts.Text or opts.Code or ""), Font = "Mono", Size = 12, Color = "Text", Wrap = true, Auto = Enum.AutomaticSize.Y, Sz = UDim2.new(1, 0, 0, 0) })
	copy.Activated:Connect(function()
		sfx("Success", 1.2, 0.6)
		if copyText(code.Text) then
			copy.Text = "Copied"
			task.delay(1.4, function()
				copy.Text = "Copy"
			end)
		end
	end)
	function e:SetText(t)
		code.Text = tostring(t)
	end
	e.Set = e.SetText
	return e
end

function Section:Link(opts)
	opts = opts or {}
	local url = tostring(opts.Url or opts.Link or "")
	return self:Button({
		Name = opts.Name or opts.Title or "Copy link",
		Description = opts.Description or url,
		Icon = opts.Icon or "link",
		Style = opts.Style,
		Tooltip = opts.Tooltip or "Copies the link",
		Callback = function()
			if copyText(url) then
				Library:Notify({ Title = "Link copied", Content = url, Type = "Success", Duration = 3 })
			else
				Library:Notify({ Title = "Couldn't copy", Content = url, Type = "Warning", Duration = 6 })
			end
			safeCall(opts.Callback, url)
		end,
	})
end
Section.Discord = function(self, opts)
	opts = type(opts) == "string" and { Url = opts } or (opts or {})
	opts.Name = opts.Name or "Join the Discord"
	opts.Icon = opts.Icon or "messages-square"
	opts.Style = opts.Style or "Primary"
	return self:Link(opts)
end

-- A highlighted card with an icon, a title, text and buttons.
function Section:Card(opts)
	opts = opts or {}
	local e = newBlock(self, "Card", opts)
	e.Frame.BackgroundTransparency = 0.2
	-- The glow sits in the top right corner and never makes the card taller.
	local glow = glowBlob(e.Frame, 200, opts.Color or "AccentA", 0.05, 5)
	glow.Position = UDim2.new(1, -30, 0, -60)
	local inner = create("Frame", { Name = "Inner", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = e.Frame })
	padding(inner, 14, 14, 14, 14)
	list(inner, 14, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	local x = 0
	if opts.Icon or opts.Image then
		local tile = create("Frame", { Name = "Tile", Size = UDim2.fromOffset(44, 44), BackgroundColor3 = opts.Color or "AccentA", LayoutOrder = 1, Parent = inner })
		corner(13, tile)
		if not opts.Color then
			gradient(tile, 45)
		end
		local img = create("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = opts.Image and (iconId(opts.Image) or tostring(opts.Image)) or "", Size = UDim2.fromScale(1, 1), Visible = opts.Image ~= nil, Parent = tile })
		corner(13, img)
		local glyph = icon(tile, opts.Icon, 22, Color3.new(1, 1, 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = opts.Image == nil })
		function e:SetImage(id)
			img.Image = iconId(id) or tostring(id)
			img.Visible = true
			glyph.Visible = false
		end
		x = 58
	end
	local textCol = create("Frame", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.new(1, -x, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = inner })
	list(textCol, 4)
	local title = text({ Parent = textCol, Text = tostring(opts.Title or opts.Name or ""), Font = "Bold", Size = 17, Rich = true, Height = 22, Truncate = true, Order = 1 })
	local body = text({ Parent = textCol, Text = tostring(opts.Content or opts.Text or ""), Size = 13, Color = "SubText", Wrap = true, Rich = true, Auto = Enum.AutomaticSize.Y, Sz = UDim2.new(1, 0, 0, 0), Order = 2 })
	if opts.Buttons then
		create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 2), LayoutOrder = 3, Parent = textCol })
		local row = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, Parent = textCol })
		list(row, 6, Enum.FillDirection.Horizontal)
		for i, b in ipairs(opts.Buttons) do
			local primary = (b.Style or (i == 1 and "Primary")) == "Primary"
			local button = create("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = primary and "AccentA" or "Element", Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, Parent = row })
			corner(9, button)
			padding(button, 0, 14, 0, 14)
			if primary then
				gradient(button)
			else
				stroke(button, 0.86)
			end
			text({ Parent = button, Text = tostring(b.Name or "Button"), Font = "SemiBold", Size = 13, Color = primary and "OnAccent" or "Text", Auto = Enum.AutomaticSize.X, Sz = UDim2.fromOffset(0, 30) })
			local sc = create("UIScale", { Parent = button })
			button.MouseEnter:Connect(function()
				tween(sc, { Scale = 1.04 }, 0.15)
			end)
			button.MouseLeave:Connect(function()
				tween(sc, { Scale = 1 }, 0.15)
			end)
			button.Activated:Connect(function()
				sfx("Click")
				task.spawn(safeCall, b.Callback)
			end)
		end
	end
	e.Name = tostring(opts.Title or opts.Name or "")
	function e:SetTitle(t)
		title.Text = tostring(t)
	end
	function e:SetContent(t)
		body.Text = tostring(t)
	end
	e.Set = e.SetContent
	e.TitleLabel, e.Body = title, body
	return e
end

-- ======================================================================
-- Supported Games page (the controller button in the header)
-- The loader hands over its game list (getgenv().PepsiHubGames), so the list is always the
-- loader's current one. Player counts come live from Roblox. No link of yours is ever opened here.
-- ======================================================================
Library.GamesDiscord = Library.GamesDiscord or "https://discord.gg/UhMJCBe8z5"

local function httpGet(url)
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	if type(req) == "function" then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if ok and type(res) == "table" and type(res.Body) == "string" and (res.StatusCode == nil or res.StatusCode < 400) then
			return res.Body
		end
	end
	local ok, body = pcall(function()
		return game:HttpGet(url, true)
	end)
	return ok and type(body) == "string" and body or nil
end

-- ======================================================================
-- Languages, part two: saved and online translations, and the picker
-- ======================================================================
do
	local L = Library._L
	local function path(code)
		return Library.Folder .. "/lang_" .. code .. ".json"
	end

	-- Loads a language: built-in words first, then what was translated before.
	function L.use(code)
		if not L.info(code) then
			code = "en"
		end
		L.Code = code
		L.Map = {}
		L.Failed = 0
		if code == "en" then
			return
		end
		local words, core = string.split(L.Words, "|"), string.split(L.Core[code] or "", "|")
		if #words == #core then
			for i, word in ipairs(words) do
				L.Map[word] = core[i]
			end
		end
		for source, value in pairs(readJSON(path(code)) or {}) do
			if type(source) == "string" and type(value) == "string" and not L.Map[source] then
				L.Map[source] = value
			end
		end
	end

	-- Names of people never leave the game, and links, tags and short codes have nothing to translate.
	local function allowed(source)
		if #source < 3 or #source > 600 or not source:find("%l") or source:find("[<>]") or source:find("://", 1, true) or source:find("discord.gg", 1, true) then
			return false
		end
		if source:find("Pepsi", 1, true) and #source < 14 then
			return false
		end
		for _, player in ipairs(Players:GetPlayers()) do
			if source:find(player.Name, 1, true) or source:find(player.DisplayName, 1, true) then
				return false
			end
		end
		return true
	end

	local function ask(code, source)
		local body = httpGet("https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=" .. code .. "&dt=t&q=" .. HttpService:UrlEncode(source))
		local ok, data = pcall(function()
			return HttpService:JSONDecode(body)
		end)
		if not ok or type(data) ~= "table" or type(data[1]) ~= "table" then
			return nil
		end
		local out = {}
		for _, part in ipairs(data[1]) do
			if type(part) == "table" and type(part[1]) == "string" then
				out[#out + 1] = part[1]
			end
		end
		return #out > 0 and table.concat(out) or nil
	end

	-- Translates whatever is still English, in packs of lines. Gives up quietly after 3 failures.
	local function work()
		local code = L.Code
		local packs, pack, size = {}, {}, 0
		for source in pairs(L.Static) do
			if not L.Map[source] and allowed(source) then
				if source:find("\n", 1, true) then
					packs[#packs + 1] = { source }
				else
					if size + #source > 1100 or #pack >= 40 then
						packs[#packs + 1] = pack
						pack, size = {}, 0
					end
					pack[#pack + 1] = source
					size += #source + 1
				end
			end
		end
		if #pack > 0 then
			packs[#packs + 1] = pack
		end
		local changed = false
		for _, lines in ipairs(packs) do
			if Library.Unloaded or L.Code ~= code or L.Failed >= 3 then
				break
			end
			local answer = ask(code, table.concat(lines, "\n"))
			if L.Code ~= code then
				return
			end
			if answer then
				local got = #lines == 1 and { answer } or string.split(answer, "\n")
				if #got == #lines then
					for i, source in ipairs(lines) do
						local value = got[i]:match("^%s*(.-)%s*$")
						if value ~= "" then
							L.Map[source] = value
							changed = true
						end
					end
				else
					L.Failed += 1
				end
			else
				L.Failed += 1
				task.wait(1)
			end
			task.wait(0.25)
		end
		if changed then
			writeJSON(path(code), L.Map)
			L.refresh()
		end
		if L.Failed >= 3 and not L.Told and not Library.Unloaded then
			L.Told = true
			Library:Notify({ Title = "Language", Content = "Some texts stay in English for now: the translator didn't answer. It tries again next time.", Type = "Warning", Duration = 6 })
		end
	end

	function L.queue()
		if L.Queued or L.Code == "en" or (L.Failed or 0) >= 3 then
			return
		end
		L.Queued = true
		task.delay(0.8, function()
			while L.Busy do
				task.wait(0.3)
			end
			L.Queued = false
			if L.Code == "en" or Library.Unloaded then
				return
			end
			L.Busy = true
			safeCall(work)
			L.Busy = false
		end)
	end

	function Library:SetLanguage(code)
		if not L.info(code) then
			return false
		end
		-- executors without files: at least remember it until the game closes
		pcall(function()
			getgenv().PepsiHubLanguage = code
		end)
		if L.Code ~= code then
			L.use(code)
			task.spawn(safeCall, L.refresh)
			L.queue()
		end
		if Settings.Language ~= code then
			self:SetSetting("Language", code)
		end
		for _, window in ipairs(self.Windows) do
			if window.LangLabel then
				window.LangLabel.Text = code:sub(1, 2):upper()
			end
		end
		return true
	end

	function Library:GetLanguage()
		return L.Code
	end

	-- Widths that depend on the text.
	function Window:_langLayout()
		for _, tab in ipairs(self.Tabs) do
			tab:SetName(tab.Name)
			for _, page in ipairs(tab.Pages) do
				for _, section in ipairs(page.Sections) do
					if section._boxLayout then
						pcall(section._boxLayout)
					end
				end
			end
		end
		if self.CurrentTab then
			self:SelectTab(self.CurrentTab, self.CurrentTab.LastPage)
		end
	end

	-- The language of the player's own Roblox, if we have it.
	local function guess()
		local ok, id = pcall(function()
			return game:GetService("LocalizationService").RobloxLocaleId
		end)
		id = ok and tostring(id):lower() or "en"
		if id:sub(1, 2) == "zh" then
			return (id:find("tw") or id:find("hant") or id:find("hk")) and "zh-TW" or "zh-CN"
		end
		local code = id:sub(1, 2)
		return code == "fi" and id:sub(1, 3) == "fil" and "tl" or (L.info(code) and code or "en")
	end

	-- Searchable list of every language. first = the one-time question on the first start.
	function Window:OpenLanguages(first)
		if self.ModalKind == "Languages" then
			self:CloseModal()
			return
		end
		local mobile = self.Mobile
		local layer = self:OpenModal("Languages", { Dismiss = true, OnClose = function()
			-- closed without picking: stay in English and never ask again
			if Settings.Language == "" then
				Library:SetLanguage("en")
			end
		end })
		local width = math.min(mobile and 430 or 460, self.W - 40)
		local height = math.min(mobile and 330 or 420, self.H - 40)
		local card = create("TextButton", {
			Name = "Card", AutoButtonColor = false, Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(width, height), BackgroundColor3 = "Section", ClipsDescendants = true, ZIndex = 52, Parent = layer,
		})
		corner(16, card)
		stroke(card, 0.82)
		local cardScale = create("UIScale", { Scale = 0.94, Parent = card })
		icon(card, "globe", 20, "AccentA", { Position = UDim2.fromOffset(18, 17), ZIndex = 53 })
		text({ Parent = card, Text = first and "Choose your language" or "Language", Font = "Bold", Size = 17, Pos = UDim2.fromOffset(48, 16), Sz = UDim2.new(1, -100, 0, 22), Truncate = true, Z = 53 })
		Library._iconButton(card, "CloseLanguages", "x", 28, function()
			self:CloseModal()
		end, { Z = 54 }).Position = UDim2.new(1, -42, 0, 13)
		local field = create("Frame", { Name = "Field", Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 0, 36), BackgroundColor3 = "Field", ZIndex = 53, Parent = card })
		corner(10, field)
		stroke(field, 0.88)
		icon(field, "search", 15, "SubText", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), ZIndex = 54 })
		local box = create("TextBox", {
			Name = "Query", BackgroundTransparency = 1, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -46, 1, 0), FontFace = "Medium", TextSize = 14,
			TextColor3 = "Text", PlaceholderText = L.get("Search"), PlaceholderColor3 = "Dim", Text = "", TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 54, Parent = field,
		})
		local scroll = create("ScrollingFrame", {
			Name = "List", Position = UDim2.fromOffset(12, 96), Size = UDim2.new(1, -24, 1, -106), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
			ScrollBarImageColor3 = "AccentA", CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 53, Parent = card,
		})
		padding(scroll, 2, 6, 4, 4)
		create("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, mobile and 46 or 44), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		local own = guess()
		local current = Settings.Language ~= "" and Settings.Language or own
		local rows = {}
		for i, entry in ipairs(L.List) do
			local code, native, english = entry[1], entry[2], entry[3]
			local on = code == current
			local row = create("TextButton", {
				Name = "Lang_" .. code, AutoButtonColor = false, Text = "", BackgroundColor3 = on and "ElementHover" or "Element", BackgroundTransparency = on and 0.1 or 0.5,
				LayoutOrder = code == own and 0 or i, ZIndex = 54, Parent = scroll,
			})
			corner(10, row)
			local line = stroke(row, on and 0.55 or 0.93)
			if on then
				bind(line, "Color", "AccentA")
			end
			-- plain labels on purpose: a language is always written in its own language
			local function plain(content, weight, size, slot, y)
				create("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -44, 0, 17), Text = content, FontFace = weight, TextSize = size, TextColor3 = slot, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 55, Parent = row })
			end
			plain(native, "SemiBold", 14, "Text", mobile and 6 or 5)
			plain(english, "Medium", 11, "SubText", mobile and 23 or 22)
			if on then
				icon(row, "check", 16, "AccentA", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), ZIndex = 55 })
			end
			row.MouseEnter:Connect(function()
				tween(row, { BackgroundTransparency = 0.1 }, 0.12)
				sfx("Hover")
			end)
			row.MouseLeave:Connect(function()
				tween(row, { BackgroundTransparency = on and 0.1 or 0.5 }, 0.15)
			end)
			row.Activated:Connect(function()
				sfx("Click")
				Library:SetLanguage(code)
				self:CloseModal()
			end)
			rows[#rows + 1] = { Row = row, Words = (native .. " " .. english .. " " .. code):lower() }
		end
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local query = box.Text:lower()
			for _, item in ipairs(rows) do
				item.Row.Visible = query == "" or item.Words:find(query, 1, true) ~= nil
			end
			scroll.CanvasPosition = Vector2.zero
		end)
		tween(cardScale, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
		local items = snapshot(card)
		fadeItems(items, true)
		fadeItems(items, false, 0.2)
		sfx("Pop")
	end
end

-- { { name, ids = { ... } }, ... } from the loader's GAMES list
local function readLoaderGames()
	local list = type(getgenv) == "function" and getgenv().PepsiHubGames or nil
	if type(list) ~= "table" then
		return nil
	end
	local games = {}
	for _, entry in ipairs(list) do
		if type(entry) == "table" and type(entry.name) == "string" and type(entry.ids) == "table" then
			local ids = {}
			for _, id in ipairs(entry.ids) do
				if tonumber(id) then
					ids[#ids + 1] = tonumber(id)
				end
			end
			if #ids > 0 then
				games[#games + 1] = { name = entry.name, ids = ids }
			end
		end
	end
	return #games > 0 and games or nil
end

-- Fills in universe, root place and live players for every game.
local function readGameStats(games)
	local all, seen = {}, {}
	for _, g in ipairs(games) do
		for _, id in ipairs(g.ids) do
			if not seen[id] then
				seen[id] = true
				all[#all + 1] = id
			end
		end
	end
	local byId = {}
	local function fetch(list)
		for i = 1, #list, 50 do
			local chunk = {}
			for j = i, math.min(i + 49, #list) do
				chunk[#chunk + 1] = string.format("%d", list[j])
			end
			local body = httpGet("https://games.roblox.com/v1/games?universeIds=" .. table.concat(chunk, ","))
			local ok, data = pcall(function()
				return HttpService:JSONDecode(body)
			end)
			if ok and type(data) == "table" and type(data.data) == "table" then
				for _, info in ipairs(data.data) do
					byId[tonumber(info.id)] = info
				end
			end
		end
	end
	fetch(all)
	-- Ids that are places instead of universes: ask Roblox which universe they belong to.
	local extra = {}
	for _, g in ipairs(games) do
		local found = false
		for _, id in ipairs(g.ids) do
			if byId[id] then
				found = true
				break
			end
		end
		if not found then
			for _, id in ipairs(g.ids) do
				local body = httpGet("https://apis.roblox.com/universes/v1/places/" .. string.format("%d", id) .. "/universe")
				local ok, data = pcall(function()
					return HttpService:JSONDecode(body)
				end)
				if ok and type(data) == "table" and tonumber(data.universeId) then
					g.extraUniverse = tonumber(data.universeId)
					extra[#extra + 1] = g.extraUniverse
					break
				end
			end
		end
	end
	if #extra > 0 then
		fetch(extra)
	end
	for _, g in ipairs(games) do
		local best
		local candidates = table.clone(g.ids)
		if g.extraUniverse then
			candidates[#candidates + 1] = g.extraUniverse
		end
		for _, id in ipairs(candidates) do
			local info = byId[id]
			if info and (not best or (tonumber(info.playing) or 0) > (tonumber(best.playing) or 0)) then
				best = info
			end
		end
		if best then
			g.universe = tonumber(best.id)
			g.place = tonumber(best.rootPlaceId)
			g.playing = tonumber(best.playing)
		end
	end
end

local function isCurrent(g)
	if g.universe and g.universe == game.GameId then
		return true
	end
	for _, id in ipairs(g.ids) do
		if id == game.GameId or id == game.PlaceId then
			return true
		end
	end
	return false
end

-- One row: icon, name, live players, Play / Active Now.
local function gameRow(section, opts)
	local e = newBlock(section, "GameRow", { Name = opts.Name })
	local frame = e.Frame
	frame.AutomaticSize = Enum.AutomaticSize.None
	frame.Size = UDim2.new(1, 0, 0, 62)
	local tile = create("Frame", { Name = "Tile", Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = "Field", Parent = frame })
	corner(11, tile)
	if opts.Image then
		local img = create("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Image = opts.Image, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Parent = tile })
		corner(11, img)
	else
		icon(tile, opts.Icon or "globe", 22, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	end
	text({ Parent = frame, Text = opts.Name, Font = "Bold", Size = 15, Pos = UDim2.fromOffset(66, 12), Sz = UDim2.new(1, -190, 0, 19), Truncate = true })
	local dot = create("Frame", { Name = "Dot", Position = UDim2.fromOffset(66, 39), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = opts.Live and "Success" or "Dim", Parent = frame })
	corner(UDim.new(1, 0), dot)
	text({ Parent = frame, Text = opts.Sub or "", Size = 12, Color = "SubText", Pos = UDim2.fromOffset(78, 33), Sz = UDim2.new(1, -200, 0, 17), Truncate = true })
	if opts.Active then
		local chip = create("Frame", { Name = "Active", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(104, 32), BackgroundColor3 = "Element", BackgroundTransparency = 0.3, Parent = frame })
		corner(9, chip)
		stroke(chip, 0.88)
		text({ Parent = chip, Text = "Active Now", Font = "SemiBold", Size = 13, Color = "Text", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1) })
	elseif opts.OnPlay then
		local button = create("TextButton", { Name = "Play", AutoButtonColor = false, Text = "", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(84, 32), BackgroundColor3 = "Element", BackgroundTransparency = 0.45, Parent = frame })
		corner(9, button)
		local s = stroke(button, 0.9)
		text({ Parent = button, Text = "Play", Font = "SemiBold", Size = 13, Color = "Text", XAlign = Enum.TextXAlignment.Center, Sz = UDim2.fromScale(1, 1) })
		local sc = create("UIScale", { Parent = button })
		button.MouseEnter:Connect(function()
			tween(button, { BackgroundColor3 = Theme.ElementHover, BackgroundTransparency = 0.1 }, 0.15)
			tween(s, { Transparency = 0.82 }, 0.15)
			sfx("Hover")
		end)
		button.MouseLeave:Connect(function()
			tween(button, { BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.45 }, 0.18)
			tween(s, { Transparency = 0.9 }, 0.18)
			tween(sc, { Scale = 1 }, 0.2)
		end)
		button.MouseButton1Down:Connect(function()
			tween(sc, { Scale = 0.92 }, 0.08)
		end)
		button.MouseButton1Up:Connect(function()
			tween(sc, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		end)
		button.Activated:Connect(function()
			sfx("Click")
			task.spawn(safeCall, opts.OnPlay)
		end)
	end
	return e
end

function Window:OpenGames()
	-- the button works as a toggle: press it again to go back to where you were
	if self.GamesTab and self.CurrentTab == self.GamesTab then
		local back = self.GamesReturn
		if back and back ~= self.GamesTab and not back.Hidden then
			self:SelectTab(back)
		end
		return
	end
	self.GamesReturn = self.CurrentTab
	local window = self
	if not self.GamesTab then
		local tab = self:Tab({ Name = "Supported Games", Icon = "gamepad-2", Description = "Every game Pepsi Hub supports" })
		tab:SetVisible(false)
		self.GamesTab = tab
		local discord = tab:Section({ Name = "Community", Icon = "messages-square", Side = "Full" })
		discord:Card({
			Icon = "messages-square",
			Title = "Join the Discord",
			Content = "Live updates, personal support, game suggestions and bug reports.",
			Buttons = {
				{ Name = "Copy Invite", Callback = function()
					if copyText(Library.GamesDiscord) then
						Library:Notify({ Title = "Discord", Content = "Invite copied. Paste it in your browser or Discord.", Type = "Success", Duration = 4 })
					else
						Library:Notify({ Title = "Discord", Content = Library.GamesDiscord, Type = "Info", Duration = 10 })
					end
				end },
			},
		})
		self.GamesList = tab:Section({ Name = "Supported Games", Icon = "gamepad-2", Side = "Full" })
		self.GamesRows = {}
	end
	self:SelectTab(self.GamesTab)
	if self.GamesLoading or (self.GamesLoadedAt and os.clock() - self.GamesLoadedAt < 30) then
		return
	end
	self.GamesLoading = true
	task.spawn(function()
		local section = window.GamesList
		local function clear()
			for _, row in ipairs(window.GamesRows) do
				pcall(function()
					row.Frame:Destroy()
				end)
			end
			window.GamesRows = {}
		end
		if not window.GamesLoadedAt then
			clear()
			local loading = gameRow(section, { Name = "Loading games...", Icon = "refresh-cw", Sub = "Getting player counts" })
			table.insert(window.GamesRows, loading)
		end
		local games = readLoaderGames()
		if games then
			pcall(readGameStats, games)
		end
		clear()
		if not games then
			section:SetName("Supported Games")
			table.insert(window.GamesRows, gameRow(section, { Name = "Couldn't load the list", Icon = "x", Sub = "Open Pepsi Hub through the loader to see the list" }))
			window.GamesLoading = false
			return
		end
		table.sort(games, function(a, b)
			local ca, cb = isCurrent(a), isCurrent(b)
			if ca ~= cb then
				return ca
			end
			return (a.playing or -1) > (b.playing or -1)
		end)
		section:SetName(("Supported Games (%d)"):format(#games))
		local inListed = false
		for _, g in ipairs(games) do
			if isCurrent(g) then
				inListed = true
			end
		end
		table.insert(window.GamesRows, gameRow(section, {
			Name = "Universal",
			Icon = "globe",
			Sub = "Every other game",
			Live = not inListed,
			Active = not inListed,
		}))
		for _, g in ipairs(games) do
			local current = isCurrent(g)
			local place = g.place
			table.insert(window.GamesRows, gameRow(section, {
				Name = g.name,
				Image = g.universe and ("rbxthumb://type=GameIcon&id=" .. string.format("%d", g.universe) .. "&w=150&h=150") or nil,
				Icon = "gamepad-2",
				Sub = g.playing and (abbreviate(g.playing) .. " playing") or "Players unknown",
				Live = g.playing ~= nil,
				Active = current,
				OnPlay = place and function()
					window:Confirm("Play " .. g.name .. "?", "You'll leave this server and join " .. g.name .. ".", function()
						Library:Notify({ Title = "Teleporting", Content = "Joining " .. g.name .. "...", Type = "Info", Duration = 5 })
						pcall(function()
							TeleportService:Teleport(place, LocalPlayer)
						end)
					end, { Icon = "gamepad-2", Yes = "Play" })
				end or nil,
			}))
		end
		window.GamesLoadedAt = os.clock()
		window.GamesLoading = false
	end)
end
end
do

-- ======================================================================
-- Configs (per game): every element with a Flag is saved
-- ======================================================================
local function encodeValue(element)
	local v = element.Value
	if element.Type == "Colorpicker" and typeof(v) == "Color3" then
		return { t = "color", v = toHex(v), a = element.Transparency }
	elseif element.Type == "Keybind" then
		local core = element.Core
		return { t = "key", v = (typeof(v) == "EnumItem") and v.Name or nil, m = core and core.Mode or element.Mode }
	elseif typeof(v) == "Color3" then
		return { t = "color", v = toHex(v) }
	elseif type(v) == "table" then
		local out = {}
		for i, x in ipairs(v) do
			out[i] = x
		end
		return { t = "list", v = out }
	end
	return { t = "value", v = v }
end

local function decodeValue(element, data)
	if type(data) ~= "table" or not element.Set then
		return
	end
	if data.t == "color" then
		local c = fromHex(data.v)
		if c then
			element:Set(c, data.a)
		end
	elseif data.t == "key" then
		element:Set(data.v)
		if data.m and element.SetMode then
			element:SetMode(data.m)
		end
	elseif data.t == "list" then
		element:Set(data.v)
	else
		element:Set(data.v)
	end
end

local function cleanName(name)
	return (tostring(name or ""):gsub("[^%w%s%-_]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Window:ConfigData()
	local data = {}
	for flag, element in pairs(Library.Options) do
		if not element.NoSave and element.Type and element.Set then
			data[flag] = encodeValue(element)
		end
	end
	return data
end

function Window:ApplyConfigData(data)
	if type(data) ~= "table" then
		return false
	end
	local count = 0
	for flag, value in pairs(data) do
		local element = Library.Options[flag]
		if element and not element.NoSave then
			local ok = pcall(decodeValue, element, value)
			if ok then
				count += 1
			end
		end
	end
	return true, count
end

function Window:ConfigList()
	local names = {}
	if not canFiles() or type(listfiles) ~= "function" then
		return names
	end
	ensureFolder(self.ConfigFolder)
	local ok, files = pcall(listfiles, self.ConfigFolder)
	if not ok or type(files) ~= "table" then
		return names
	end
	for _, path in ipairs(files) do
		local name = tostring(path):match("([^/\\]+)%.json$")
		if name then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

function Window:SaveConfig(name)
	name = cleanName(name)
	if name == "" or not canFiles() then
		return false
	end
	return writeJSON(self.ConfigFolder .. "/" .. name .. ".json", { Flags = self:ConfigData(), Saved = os.time(), Version = Library.Version })
end

function Window:LoadConfig(name)
	local data = readJSON(self.ConfigFolder .. "/" .. cleanName(name) .. ".json")
	if not data then
		return false
	end
	return self:ApplyConfigData(data.Flags or data)
end

function Window:DeleteConfig(name)
	local path = self.ConfigFolder .. "/" .. cleanName(name) .. ".json"
	if canFiles() and type(delfile) == "function" then
		local ok = pcall(delfile, path)
		return ok
	end
	return false
end

function Window:SetAutoload(name)
	if not canFiles() then
		return
	end
	ensureFolder(self.ConfigFolder)
	if name then
		pcall(writefile, self.ConfigFolder .. "/autoload.txt", cleanName(name))
	elseif type(delfile) == "function" then
		pcall(delfile, self.ConfigFolder .. "/autoload.txt")
	end
end

function Window:GetAutoload()
	if not canFiles() then
		return nil
	end
	local path = self.ConfigFolder .. "/autoload.txt"
	local okExists, exists = pcall(isfile, path)
	if not okExists or not exists then
		return nil
	end
	local ok, name = pcall(readfile, path)
	return ok and name ~= "" and name or nil
end

-- Call this after building your tabs.
function Window:LoadAutoload()
	local name = self:GetAutoload()
	if name and self:LoadConfig(name) then
		Library:Notify({ Title = "Config loaded", Content = "Autoloaded \"" .. name .. "\".", Type = "Success", Duration = 3 })
		return true
	end
	return false
end
Window.LoadAutoloadConfig = Window.LoadAutoload

function Window:ExportConfig()
	return HttpService:JSONEncode({ PepsiConfig = self:ConfigData(), Game = game.PlaceId })
end

function Window:ImportConfig(textValue)
	local ok, data = pcall(function()
		return HttpService:JSONDecode(tostring(textValue))
	end)
	if not ok or type(data) ~= "table" then
		return false
	end
	return self:ApplyConfigData(data.PepsiConfig or data.Flags or data)
end

function Window:ResetConfig()
	for _, element in pairs(Library.Options) do
		if not element.NoSave and element.Reset then
			pcall(element.Reset, element)
		end
	end
end

-- ======================================================================
-- Server helpers
-- ======================================================================
function Library:Rejoin()
	pcall(function()
		if #Players:GetPlayers() <= 1 then
			TeleportService:Teleport(game.PlaceId, LocalPlayer)
		else
			TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
		end
	end)
end

function Library:ServerHop()
	local ok, err = pcall(function()
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Desc&limit=100&excludeFullGames=true"
		local data = HttpService:JSONDecode(game:HttpGet(url))
		local choices = {}
		for _, server in ipairs(data.data or {}) do
			if server.id ~= game.JobId and (server.playing or 0) < (server.maxPlayers or 0) then
				table.insert(choices, server.id)
			end
		end
		if #choices == 0 then
			error("no other servers found")
		end
		TeleportService:TeleportToPlaceInstance(game.PlaceId, choices[math.random(1, #choices)], LocalPlayer)
	end)
	if not ok then
		Library:Notify({ Title = "Server hop", Content = "Couldn't find a server: " .. tostring(err):gsub("^.-:%d+: ", ""), Type = "Warning" })
	end
	return ok
end

-- ======================================================================
-- Ready made Settings tab
-- ======================================================================
function Window:BuildSettings(opts)
	opts = opts or {}
	local window = self
	local tab = self:Tab({ Name = opts.Name or "Settings", Icon = "settings", Description = "Look, sounds, configs and more" })
	self.SettingsTab = tab
	local look = tab:SubTab({ Name = "Interface" })
	local configsPage = tab:SubTab({ Name = "Configs" })
	local about = tab:SubTab({ Name = "About" })

	-- Settings rows stay in sync when the same setting changes somewhere else.
	local synced = {}
	local function noSave(element)
		element.NoSave = true
		local key = element.Opts and element.Opts.Setting
		if key then
			synced[key] = element
		end
		return element
	end
	Library.SettingChanged:Connect(function(key, value)
		local element = synced[key]
		if element and element.Set and not Library.Unloaded then
			local scale = element.Opts.Scale
			pcall(element.Set, element, scale and math.floor(value * scale + 0.5) or value, true)
		end
	end)

	-- ---------------- Theme ----------------
	local theme = look:Section({ Name = "Theme", Icon = "palette", Side = "Left", Description = "Pick a preset or make your own" })
	local presetOptions = table.clone(ThemeOrder)
	table.insert(presetOptions, "Custom")
	local pickers = {}
	local syncing = false
	local function syncPickers()
		syncing = true
		for slot, picker in pairs(pickers) do
			picker:Set(Theme[slot])
		end
		syncing = false
	end
	local presetDropdown = noSave(theme:Dropdown({
		Name = "Preset",
		Options = presetOptions,
		Default = Settings.Theme,
		Search = false,
		Callback = function(name)
			if name and name ~= "Custom" and Themes[name] then
				Library:SetTheme(name, true)
				syncPickers()
			end
		end,
	}))
	-- Keep the preset list and colour pickers in step when a script calls SetTheme.
	connect(Library.ThemeChanged, function()
		local name = Settings.Theme
		if presetDropdown.Value ~= name and table.find(presetOptions, name) then
			presetDropdown:Set(name, true)
			if name ~= "Custom" then
				syncPickers()
			end
		end
	end)
	noSave(theme:Toggle({ Setting = "Gradient", Name = "Gradient accents", Description = "Blend Accent into Accent 2", Default = Settings.Gradient, Callback = function(on)
		Library:SetSetting("Gradient", on)
	end }))
	local colors = look:Section({ Name = "Colours", Icon = "pipette", Side = "Left", Collapsible = true, Collapsed = true, Description = "Every colour of the menu, live" })
	for _, entry in ipairs(ThemeSlots) do
		local slot = entry[1]
		pickers[slot] = noSave(colors:Colorpicker({ Name = entry[2], Default = Theme[slot], Callback = function(c)
			if syncing then
				return
			end
			Library:SetThemeColor(slot, c)
			if presetDropdown.Value ~= "Custom" then
				presetDropdown:Set("Custom", true)
			end
		end }))
	end
	colors:Buttons({
		{ Name = "Copy theme", Icon = "copy", Style = "Default", Callback = function()
			local code = Library:ExportTheme()
			if copyText(code) then
				Library:Notify({ Title = "Theme copied", Content = "Send the code to a friend so they can paste it.", Type = "Success" })
			else
				window:Alert("Your theme code", code)
			end
		end },
		{ Name = "Paste theme", Icon = "clipboard-paste", Style = "Default", Callback = function()
			window:Prompt("Paste a theme code", "PEPSI-...", function(code)
				if Library:ImportTheme(code) then
					syncPickers()
					presetDropdown:Set("Custom", true)
					Library:Notify({ Title = "Theme applied", Type = "Success", Duration = 2 })
				else
					Library:Notify({ Title = "That code didn't work", Content = "Check you copied all of it.", Type = "Error" })
					return false
				end
			end)
		end },
	})

	-- ---------------- Window ----------------
	local look2 = look:Section({ Name = "Window", Icon = "app-window", Side = "Right" })
	local langButton = look2:Button({ Name = "Language", Description = (Library._L.info(Library._L.Code) or { "", "English" })[2], Icon = "globe", Callback = function()
		window:OpenLanguages()
	end })
	connect(Library.SettingChanged, function(key)
		if key == "Language" then
			pcall(langButton.SetDescription, langButton, (Library._L.info(Library._L.Code) or { "", "English" })[2])
		end
	end)
	local navPick = noSave(look2:Segmented({ Setting = "Navigation", Name = "Tabs", Options = { "Sidebar", "Top" }, Default = window.Nav, Callback = function(v)
		Library:SetSetting("Navigation", v)
	end }))
	noSave(look2:Segmented({ Setting = "ToggleStyle", Name = "Toggles", Options = { "Switch", "Checkbox" }, Default = Settings.ToggleStyle, Callback = function(v)
		Library:SetSetting("ToggleStyle", v)
	end }))
	noSave(look2:Slider({ Setting = "MenuScale", Scale = 100, Name = "Menu size", Min = 60, Max = 150, Default = math.floor((Settings.MenuScale or 1) * 100), Suffix = "%", Callback = function(v)
		Library:SetSetting("MenuScale", v / 100)
	end }))
	noSave(look2:Slider({ Setting = "Roundness", Scale = 100, Name = "Roundness", Min = 0, Max = 200, Default = math.floor(Settings.Roundness * 100), Suffix = "%", Callback = function(v)
		Library:SetSetting("Roundness", v / 100)
	end }))
	noSave(look2:Slider({ Setting = "Transparency", Scale = 100, Name = "Transparency", Min = 0, Max = 80, Default = math.floor(Settings.Transparency * 100), Suffix = "%", Callback = function(v)
		Library:SetSetting("Transparency", v / 100)
	end }))
	noSave(look2:Dropdown({ Setting = "Font", Name = "Font", Options = FontNames, Default = Settings.Font, Search = false, Callback = function(name)
		if name then
			Library:SetFont(name)
		end
	end }))
	noSave(look2:Toggle({ Setting = "Collapsed", Name = "Collapsed sidebar", Default = self.Collapsed, DependsOn = navPick, DependsValue = "Sidebar", Callback = function(on)
		Library:SetSetting("Collapsed", on)
	end }))
	noSave(look2:Toggle({ Setting = "Glass", Name = "Glass", Description = "Frosted glass look: the game is blurred behind the open menu and the window and its panels turn see-through", Default = Settings.Glass, Callback = function(on)
		Library:SetSetting("Glass", on)
	end }))
	noSave(look2:Toggle({ Setting = "GlassPopups", Name = "Glass popups", Description = "Notifications, the watermark, the keybind list and on-screen buttons get the see-through glass look too", Default = Settings.GlassPopups, Callback = function(on)
		Library:SetSetting("GlassPopups", on)
	end }))
	noSave(look2:Toggle({ Setting = "NoShadows", Name = "Remove shadows", Description = "Hides the soft fading shadow around the window, the open button and the switches", Default = Settings.NoShadows, Callback = function(on)
		Library:SetSetting("NoShadows", on)
	end }))
	noSave(look2:Toggle({ Setting = "NoBackShadow", Name = "Remove shadow behind UI", Description = "Takes away the dark shade behind the window, which shows through it on Glass or Transparency", Default = Settings.NoBackShadow, Callback = function(on)
		Library:SetSetting("NoBackShadow", on)
	end }))
	noSave(look2:Toggle({ Setting = "Blur", Name = "Blur the game", Description = "Blurs the background while the menu is open", Default = Settings.Blur, Callback = function(on)
		Library:SetSetting("Blur", on)
	end }))
	noSave(look2:Toggle({ Setting = "Tooltips", Name = "Tooltips", Default = Settings.Tooltips, Callback = function(on)
		Library:SetSetting("Tooltips", on)
	end }))

	-- ---------------- Motion ----------------
	local motion = look:Section({ Name = "Motion", Icon = "sparkles", Side = "Right" })
	noSave(motion:Toggle({ Setting = "Animations", Name = "Animations", Default = Settings.Animations, Callback = function(on)
		Library:SetSetting("Animations", on)
	end }))
	noSave(motion:Slider({ Setting = "AnimSpeed", Scale = 100, Name = "Animation speed", Min = 50, Max = 200, Default = math.floor(Settings.AnimSpeed * 100), Increment = 10, Suffix = "%", Callback = function(v)
		Library:SetSetting("AnimSpeed", v / 100)
	end }))
	noSave(motion:Dropdown({ Setting = "OpenAnimation", Name = "Open animation", Options = { "Genie", "Pop", "Slide", "None" }, Default = Settings.OpenAnimation, Search = false, Callback = function(v)
		if v then
			Library:SetSetting("OpenAnimation", v)
		end
	end }))
	noSave(motion:Toggle({ Setting = "SmoothDrag", Name = "Smooth dragging", Default = Settings.SmoothDrag, Callback = function(on)
		Library:SetSetting("SmoothDrag", on)
	end }))
	noSave(motion:Toggle({ Setting = "Snow", Name = "Snowfall", Tooltip = "Gentle snow behind the menu while the Christmas theme is on", Default = Settings.Snow, Callback = function(on)
		Library:SetSetting("Snow", on)
	end }))
	noSave(motion:Toggle({ Setting = "Fizz", Name = "Background bubbles", Default = Settings.Fizz, Callback = function(on)
		Library:SetSetting("Fizz", on)
	end }))
	if not self.Mobile then
		noSave(motion:Toggle({ Setting = "CursorGlow", Name = "Cursor glow", Default = Settings.CursorGlow, Callback = function(on)
			Library:SetSetting("CursorGlow", on)
		end }))
	end

	-- ---------------- Sound ----------------
	local sound = look:Section({ Name = "Sound", Icon = "volume-2", Side = "Left" })
	noSave(sound:Toggle({ Setting = "Sounds", Name = "UI sounds", Default = Settings.Sounds, Callback = function(on)
		Library:SetSetting("Sounds", on)
		if on then
			sfx("ToggleOn")
		end
	end }))
	noSave(sound:Slider({ Setting = "Volume", Scale = 100, Name = "Volume", Min = 0, Max = 100, Default = math.floor(Settings.Volume * 100), Suffix = "%", Callback = function(v)
		Library:SetSetting("Volume", v / 100)
	end }))
	noSave(sound:Toggle({ Setting = "HoverSounds", Name = "Hover sounds", Default = Settings.HoverSounds, Callback = function(on)
		Library:SetSetting("HoverSounds", on)
	end }))
	noSave(sound:Segmented({ Setting = "SoundPack", Name = "Sound pack", Options = SoundPackNames, Default = Settings.SoundPack, Callback = function(v)
		Library:SetSetting("SoundPack", v)
		task.delay(0.05, function()
			sfx("ToggleOn")
		end)
	end }))
	sound:Button({ Name = "Play test sounds", Icon = "music", Callback = function()
		for _, name in ipairs({ "Click", "ToggleOn", "ToggleOff", "Pop", "Notify" }) do
			sfx(name)
			task.wait(0.28)
		end
	end })

	-- ---------------- Notifications ----------------
	local notes = look:Section({ Name = "Notifications", Icon = "bell", Side = "Right" })
	noSave(notes:Toggle({ Setting = "Notifications", Name = "Show notifications", Default = Settings.Notifications, Callback = function(on)
		Library:SetSetting("Notifications", on)
	end }))
	noSave(notes:Segmented({ Setting = "NotifyStyle", Name = "Style", Options = { "Stack", "Island" }, Default = Settings.NotifyStyle, Callback = function(v)
		Library:SetSetting("NotifyStyle", v)
		Library:Notify({ Title = "Looks like this", Content = "Notifications now use the " .. v:lower() .. " style.", Duration = 3 })
	end }))
	noSave(notes:Dropdown({ Setting = "NotifyPosition", Name = "Position", Description = "For the stack style", Options = { "Bottom right", "Top right", "Bottom left", "Top left", "Top center" }, Default = Settings.NotifyPosition, Search = false, Callback = function(v)
		if v then
			Library:SetSetting("NotifyPosition", v)
		end
	end }))
	noSave(notes:Slider({ Setting = "NotifyDuration", Scale = 100, Name = "Duration", Min = 50, Max = 300, Default = math.floor((Settings.NotifyDuration or 1) * 100), Increment = 10, Suffix = "%", Callback = function(v)
		Library:SetSetting("NotifyDuration", v / 100)
	end }))
	notes:Button({ Name = "Send a test notification", Icon = "bell-ring", Callback = function()
		local kinds = { "Info", "Success", "Warning", "Error" }
		local kind = kinds[math.random(1, #kinds)]
		Library:Notify({ Title = kind .. " notification", Content = "This is how a " .. kind:lower() .. " message looks. Hover to pause, swipe to dismiss.", Type = kind, Buttons = Settings.NotifyStyle == "Stack" and { { Name = "Nice" }, { Name = "Dismiss" } } or nil })
	end })

	-- ---------------- Menu ----------------
	local menu = look:Section({ Name = "Menu", Icon = "panel-left", Side = "Left" })
	if not self.Mobile then
		local key = menu:Keybind({ Name = "Menu key", Default = self.ToggleKey, ChangedCallback = function(k)
			if k then
				window.ToggleKey = k
				window:SaveState()
			end
		end })
		key.Core.HideFromList = true
		noSave(key)
		local idx = table.find(Library.Keybinds, key.Core)
		if idx then
			table.remove(Library.Keybinds, idx)
		end
	end
	noSave(menu:Toggle({ Setting = "ShowButton", Name = "Floating button", Description = self.Mobile and "Always on for phones" or "The round button that opens the menu", Default = Settings.ShowButton or self.Mobile, Callback = function(on)
		Library:SetSetting("ShowButton", on or window.Mobile)
	end }))
	noSave(menu:Toggle({ Setting = "Watermark", Name = "Top bar", Description = "Name, fps, ping and time", Default = Settings.Watermark, Callback = function(on)
		Library:SetSetting("Watermark", on)
	end }))
	if not self.Mobile then
		noSave(menu:Toggle({ Setting = "KeybindList", Name = "Keybind list", Default = Settings.KeybindList, Callback = function(on)
			Library:SetSetting("KeybindList", on)
		end }))
	end
	menu:Buttons({
		{ Name = "Center menu", Icon = "move", Style = "Default", Callback = function()
			window:SetMaximized(false)
			window:SetSize(window.BaseW, window.BaseH)
			window:_setPos(0, 0)
			window:SaveState()
		end },
		{ Name = "Reset UI", Icon = "rotate-ccw", Style = "Danger", Callback = function()
			window:Confirm("Reset the UI?", "Theme, sounds and every interface setting go back to default. Your feature configs stay.", function()
				Library:ResetSettings()
				syncPickers()
				Library:Notify({ Title = "UI reset", Content = "Reopen the script to refresh every setting.", Type = "Success" })
			end, { Icon = "rotate-ccw" })
		end },
	})

	-- ---------------- Configs ----------------
	local cfg = configsPage:Section({ Name = "Configs", Icon = "folder", Side = "Left", Description = "Saved per game" })
	local nameBox = noSave(cfg:Textbox({ Name = "Config name", Placeholder = "my config", Clear = true }))
	local pick = noSave(cfg:Dropdown({ Name = "Saved configs", Options = self:ConfigList(), Placeholder = "None yet" }))
	local function chosen()
		return (nameBox.Value ~= "" and nameBox.Value) or pick.Value
	end
	local function refresh()
		pick:Refresh(window:ConfigList(), true)
	end
	cfg:Buttons({
		{ Name = "Save", Icon = "save", Style = "Primary", Callback = function()
			local n = chosen()
			if not n or n == "" then
				Library:Notify({ Title = "Configs", Content = "Type a name first.", Type = "Warning" })
				return
			end
			local exists = table.find(window:ConfigList(), cleanName(n))
			local function save()
				if window:SaveConfig(n) then
					refresh()
					pick:Set(cleanName(n), true)
					Library:Notify({ Title = "Saved", Content = "Config \"" .. cleanName(n) .. "\" saved.", Type = "Success" })
				else
					Library:Notify({ Title = "Configs", Content = "Your executor can't save files.", Type = "Error" })
				end
			end
			if exists then
				window:Confirm("Overwrite \"" .. cleanName(n) .. "\"?", "The saved config is replaced with your current settings.", save, { Danger = false, Yes = "Overwrite", Icon = "save" })
			else
				save()
			end
		end },
		{ Name = "Load", Icon = "download", Style = "Default", Callback = function()
			local n = pick.Value or chosen()
			if n and window:LoadConfig(n) then
				Library:Notify({ Title = "Loaded", Content = "Config \"" .. n .. "\" loaded.", Type = "Success" })
			else
				Library:Notify({ Title = "Configs", Content = "Pick a saved config first.", Type = "Warning" })
			end
		end },
	})
	cfg:Buttons({
		{ Name = "Refresh", Icon = "refresh-cw", Style = "Default", Callback = function()
			refresh()
		end },
		{ Name = "Delete", Icon = "trash-2", Style = "Danger", Callback = function()
			local n = pick.Value
			if not n then
				Library:Notify({ Title = "Configs", Content = "Pick a config to delete.", Type = "Warning" })
				return
			end
			window:Confirm("Delete \"" .. n .. "\"?", "The saved config file is removed for good.", function()
				window:DeleteConfig(n)
				if window:GetAutoload() == n then
					window:SetAutoload(nil)
				end
				refresh()
				pick:Set(nil, true)
			end, { Icon = "trash-2", Yes = "Delete" })
		end },
	})
	local autoLabel
	local function showAuto()
		local a = window:GetAutoload()
		autoLabel:SetText(a and ("Autoload: <b>" .. a .. "</b>") or "Autoload: none")
	end
	noSave(cfg:Toggle({ Name = "Autoload selected config", Description = "Loads it every time the script starts", Default = self:GetAutoload() ~= nil, Callback = function(on)
		if on then
			local n = pick.Value
			if n then
				window:SetAutoload(n)
				Library:Notify({ Title = "Autoload", Content = "\"" .. n .. "\" loads on start.", Type = "Success" })
			else
				Library:Notify({ Title = "Autoload", Content = "Pick a saved config first.", Type = "Warning" })
			end
		else
			window:SetAutoload(nil)
		end
		showAuto()
	end }))
	autoLabel = cfg:Label("", { Icon = "info" })
	showAuto()

	local share = configsPage:Section({ Name = "Share", Icon = "share-2", Side = "Right", Description = "Move settings between devices" })
	share:Button({ Name = "Copy config", Description = "Copies every setting as text", Icon = "clipboard-copy", Callback = function()
		local data = window:ExportConfig()
		if copyText(data) then
			Library:Notify({ Title = "Copied", Content = "Paste it on the other device with Import.", Type = "Success" })
		else
			window:Alert("Couldn't copy", "Your executor doesn't support the clipboard.")
		end
	end })
	share:Button({ Name = "Import config", Description = "Paste a copied config", Icon = "clipboard-paste", Callback = function()
		window:Prompt("Paste the config text", "{...}", function(textValue)
			local ok, count = window:ImportConfig(textValue)
			if ok then
				Library:Notify({ Title = "Imported", Content = tostring(count or 0) .. " settings applied.", Type = "Success" })
			else
				Library:Notify({ Title = "Import failed", Content = "That text isn't a config.", Type = "Error" })
				return false
			end
		end)
	end })
	share:Button({ Name = "Reset every feature", Description = "Puts every setting back to default", Icon = "rotate-ccw", Style = "Danger", Confirm = "Click again to reset everything", Callback = function()
		window:ResetConfig()
		Library:Notify({ Title = "Reset", Content = "Everything is back to default.", Type = "Success" })
	end })

	-- ---------------- About ----------------
	local info = about:Section({ Name = "", Side = "Full", Plain = true })
	info:Card({
		Title = window.Title,
		Content = string.format("Pepsi UI <b>v%s</b>  ·  %s  ·  %s", Library.Version, executorName(), window.Mobile and "Phone layout" or "PC layout"),
		Icon = "sparkles",
	})
	local server = about:Section({ Name = "Server", Icon = "server", Side = "Left" })
	server:Buttons({
		{ Name = "Rejoin", Icon = "refresh-cw", Style = "Primary", Callback = function()
			Library:Rejoin()
		end },
		{ Name = "Server hop", Icon = "shuffle", Style = "Default", Callback = function()
			Library:ServerHop()
		end },
	})
	server:Button({ Name = "Copy server id", Description = tostring(game.JobId):sub(1, 18) .. "...", Icon = "copy", Callback = function()
		copyText(game.JobId)
		Library:Notify({ Title = "Copied", Content = "Server id copied.", Type = "Success", Duration = 2 })
	end })
	local script = about:Section({ Name = "Script", Icon = "terminal", Side = "Right" })
	script:Paragraph({ Title = "Shortcuts", Content = window.Mobile and "Tap the floating button to open or hide the menu. Long press anything for more options." or ("<b>" .. keyName(window.ToggleKey) .. "</b> opens or hides the menu. <b>Ctrl+K</b> searches everything. Right click any setting for more options.") })
	script:Button({ Name = "Unload", Description = "Turns everything off and removes the menu", Icon = "power", Style = "Danger", Callback = function()
		window:Confirm("Unload?", "Every feature turns off and the menu closes.", function()
			Library:Unload()
		end, { Icon = "power", Yes = "Unload" })
	end })
	return tab
end

-- ======================================================================
-- Ready made Home tab
-- ======================================================================
function Window:BuildHome(opts)
	opts = opts or {}
	local window = self
	local tab = self:Tab({ Name = opts.Name or "Home", Icon = opts.Icon or "house", Description = opts.Description or "Welcome back" })
	local hour = tonumber(os.date("%H")) or 12
	local greeting = hour < 5 and "Good night" or hour < 12 and "Good morning" or hour < 18 and "Good afternoon" or "Good evening"
	local hero = tab:Section({ Name = "", Side = "Full", Plain = true })
	local card = hero:Card({
		Title = greeting .. ", " .. LocalPlayer.DisplayName,
		Content = "Loading game info...",
		Icon = "user-round",
		Buttons = opts.Discord and { { Name = "Join Discord", Callback = function()
			if copyText(opts.Discord) then
				Library:Notify({ Title = "Discord link copied", Content = opts.Discord, Type = "Success" })
			end
		end } } or nil,
	})
	task.spawn(function()
		pcall(function()
			local image = Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			if card.SetImage then
				card:SetImage(image)
			end
		end)
	end)
	task.spawn(function()
		local name = "this game"
		pcall(function()
			name = MarketplaceService:GetProductInfo(game.PlaceId).Name
		end)
		card:SetContent(string.format("Playing <b>%s</b>  ·  %s  ·  %d players here", name, executorName(), #Players:GetPlayers()))
	end)
	local session = tab:Section({ Name = "Session", Icon = "activity", Side = "Left" })
	local stats = session:Stats({
		{ Name = "FPS", Value = LiveStats.FPS, Icon = "gauge" },
		{ Name = "Ping", Value = LiveStats.Ping, Icon = "wifi", Format = function(v)
			return math.floor(v) .. " ms"
		end },
		{ Name = "Players", Value = #Players:GetPlayers(), Icon = "users" },
		{ Name = "Session", Value = "0:00", Icon = "timer" },
	})
	local graph = session:Graph({ Name = "Frame rate", Suffix = " fps", Height = 56, Bars = 30 })
	local acc = 0
	Ticker.Add(function(dt)
		if Library.Unloaded then
			return true
		end
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		if window.Open and window.CurrentTab == tab then
			stats:Set("FPS", LiveStats.FPS)
			stats:Set("Ping", LiveStats.Ping)
			stats:Set("Players", #Players:GetPlayers())
			stats:Set("Session", formatTime(os.clock() - LiveStats.Started))
		end
		graph:Push(LiveStats.FPS)
	end)
	if opts.Changelog then
		local log = tab:Section({ Name = "What's new", Icon = "sparkles", Side = "Right" })
		local entries = type(opts.Changelog) == "table" and opts.Changelog or { tostring(opts.Changelog) }
		for _, entry in ipairs(entries) do
			if type(entry) == "table" then
				log:Paragraph({ Title = entry.Title or entry.Version or "", Content = entry.Content or table.concat(entry.Changes or {}, "\n") })
			else
				log:Paragraph({ Content = tostring(entry) })
			end
		end
	end
	local quick = tab:Section({ Name = "Quick actions", Icon = "zap", Side = "Right" })
	quick:Buttons({
		{ Name = "Rejoin", Icon = "refresh-cw", Style = "Default", Callback = function()
			Library:Rejoin()
		end },
		{ Name = "Server hop", Icon = "shuffle", Style = "Default", Callback = function()
			Library:ServerHop()
		end },
	})
	quick:Button({ Name = "Search everything", Description = window.Mobile and "Find any feature fast" or "Or press Ctrl+K", Icon = "search", Callback = function()
		window:OpenSearch()
	end })
	if opts.Discord then
		quick:Discord({ Url = opts.Discord })
	end
	return tab
end
end
do

-- ======================================================================
-- Unload
-- ======================================================================
function Library:OnUnload(fn)
	table.insert(self.UnloadHooks, fn)
end

function Library:Unload()
	-- A cleanup hook that calls Unload again (common in scripts) must not loop.
	if self.Unloaded or self.UnloadRunning then
		return
	end
	self.UnloadRunning = true
	self.Unloading:Fire()
	-- Your cleanup runs first, while everything still exists.
	for _, fn in ipairs(self.UnloadHooks) do
		safeCall(fn)
	end
	for _, toggle in pairs(self.Toggles) do
		if toggle.Value and toggle.Opts and toggle.Opts.OffOnUnload ~= false and toggle.Opts.TurnOffOnUnload then
			pcall(toggle.Set, toggle, false)
		end
	end
	pcall(function()
		self:SaveSettings()
	end)
	self.Unloaded = true
	for _, c in ipairs(self.Connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self.Connections)
	for _, window in ipairs(self.Windows) do
		pcall(function()
			if window.BlurEffect then
				window.BlurEffect:Destroy()
			end
		end)
		pcall(function()
			window.Gui:Destroy()
		end)
		pcall(function()
			window.ButtonGui:Destroy()
		end)
	end
	pcall(function()
		if Overlay.Gui then
			Overlay.Gui:Destroy()
		end
	end)
	pcall(function()
		if soundFolder then
			soundFolder:Destroy()
		end
	end)
	pcall(function()
		local env = (type(getgenv) == "function" and getgenv()) or _G
		if rawget(env, "__PepsiUI") == self then
			env.__PepsiUI = nil
		end
	end)
end
Library.Destroy = Library.Unload

-- Shortcuts that act on the first window.
function Library:Toggle(state)
	local window = self.Windows[1]
	if window then
		if state == nil then
			window:Toggle()
		else
			window:SetOpen(state == true)
		end
	end
end

function Library:GetWindow()
	return self.Windows[1]
end

-- Window shortcuts so either style works.
function Window:Notify(...)
	return Library:Notify(...)
end
function Window:Unload()
	return Library:Unload()
end
Window.Destroy = Window.Unload

-- v1 had a filter for the open page; v2 searches everything instead.
function Window:Filter(query)
	if query and query ~= "" then
		self:OpenSearch()
		local layer = self.ModalLayer
		local card = layer and layer:FindFirstChild("Card")
		local box = card and card:FindFirstChild("Query")
		if box then
			box.Text = tostring(query)
		end
	end
end

return Library
end
