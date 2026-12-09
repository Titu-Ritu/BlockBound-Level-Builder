--[[
	Goober.Ui: the one look for every screen UI (same module as in Goober Breakout).
	Prison theme: dark steel panels, ink outlines, jumpsuit-orange headers,
	warning-yellow highlights, cream text. Nothing tilted or wobbling.
]]
local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))

local Ui = {}

local C = {
	INK = Style.INK,
	PANEL = Color3.fromRGB(34, 32, 48),
	PANEL2 = Color3.fromRGB(48, 46, 66),
	SLOT = Color3.fromRGB(24, 22, 34),
	EDGE = Color3.fromRGB(78, 76, 100),
	ORANGE = Color3.fromRGB(240, 128, 42),
	YELLOW = Style.WARNING,
	CREAM = Color3.fromRGB(246, 238, 222),
	MUTED = Color3.fromRGB(152, 148, 174),
	GEM = Color3.fromRGB(70, 236, 190),
	GOLD = Style.GOLD,
	GREEN = Color3.fromRGB(96, 206, 116),
	STEEL = Color3.fromRGB(86, 92, 120),
	RED = Style.DANGER,
}
Ui.C = C
Ui.TITLE = Enum.Font.GothamBlack
Ui.BODY = Enum.Font.GothamBold
Ui.MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
Ui.RADIUS = UDim.new(0, 8)

function Ui.new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local new = Ui.new

function Ui.corner(p, r)
	return new("UICorner", { CornerRadius = r or Ui.RADIUS }, p)
end

function Ui.stroke(p, th, col)
	return new("UIStroke", { Thickness = th or 3, Color = col or C.INK, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end

function Ui.box(parent, props)
	props.BorderSizePixel = 0
	return new("Frame", props, parent)
end

function Ui.panel(parent, props, th)
	props.BackgroundColor3 = props.BackgroundColor3 or C.PANEL
	local f = Ui.box(parent, props)
	Ui.corner(f)
	Ui.stroke(f, th or 3)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 212)) }, f)
	return f
end

function Ui.label(parent, props, outline)
	props.BackgroundTransparency = 1
	props.TextColor3 = props.TextColor3 or C.CREAM
	if not props.FontFace then
		props.Font = props.Font or Ui.TITLE
	end
	if props.TextScaled == nil then
		props.TextScaled = true
	end
	local l = new("TextLabel", props, parent)
	if outline then
		new("UIStroke", { Thickness = outline, Color = C.INK }, l)
	end
	return l
end

function Ui.hazard(parent, props)
	props.BackgroundColor3 = C.INK
	props.BorderSizePixel = 0
	props.GroupTransparency = 0
	local g = new("CanvasGroup", props, parent)
	local h = 16
	for i = 0, 60 do
		Ui.box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, i * h * 1.6, 0.5, 0), Size = UDim2.fromOffset(h * 0.8, h * 6), Rotation = 40, BackgroundColor3 = C.YELLOW, ZIndex = props.ZIndex })
	end
	return g
end

local function inkFor(c)
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	return lum > 0.55 and C.INK or C.CREAM
end
Ui.inkFor = inkFor

function Ui.button(parent, text, color, props)
	props.Text = ""
	props.AutoButtonColor = false
	props.BackgroundColor3 = color
	props.BorderSizePixel = 0
	local b = new("TextButton", props, parent)
	Ui.corner(b)
	Ui.stroke(b, 3)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(236, 236, 240)),
			ColorSequenceKeypoint.new(0.781, Color3.fromRGB(170, 166, 180)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 166, 180)),
		}),
	}, b)
	local l = Ui.label(b, { Name = "Label", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.44, 0), Size = UDim2.new(1, -18, 0.5, 0), Text = string.upper(text), TextColor3 = inkFor(color), ZIndex = (props.ZIndex or 1) + 1 })
	local sc = new("UIScale", { Scale = 1 }, b)
	local function to(v)
		TweenService:Create(sc, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = v }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.04)
	end)
	b.MouseLeave:Connect(function()
		to(1)
	end)
	b.MouseButton1Down:Connect(function()
		to(0.95)
	end)
	b.MouseButton1Up:Connect(function()
		to(1.04)
	end)
	return b, l
end

-- recolour a Ui.button (keeps its label readable)
function Ui.recolor(b, color, text)
	b.BackgroundColor3 = color
	local l = b:FindFirstChild("Label")
	if l then
		l.TextColor3 = inkFor(color)
		if text then
			l.Text = string.upper(text)
		end
	end
end

function Ui.gem(parent, size, color, z)
	z = z or 1
	local d = Ui.box(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), Rotation = 45, BackgroundColor3 = color, ZIndex = z })
	Ui.corner(d, UDim.new(0.18, 0))
	local st = Ui.stroke(d, math.max(2, size * 0.12))
	local facet = Ui.box(d, { Name = "Facet", Position = UDim2.fromScale(0.14, 0.14), Size = UDim2.fromScale(0.42, 0.42), BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.45), ZIndex = z + 1 })
	Ui.corner(facet, UDim.new(0.2, 0))
	return d, st, facet
end

function Ui.tag(parent, text, color, props)
	props.BackgroundColor3 = color
	local t = Ui.box(parent, props)
	Ui.corner(t, UDim.new(0, 6))
	Ui.stroke(t, 2)
	Ui.label(t, { Name = "Label", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(1, -12, 0.62, 0), Text = text, TextColor3 = inkFor(color), ZIndex = (props.ZIndex or 1) + 1 })
	return t
end

return Ui
