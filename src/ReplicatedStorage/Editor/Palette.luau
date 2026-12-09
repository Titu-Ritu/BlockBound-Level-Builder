--[[
	Editor palette. Each entry is one cell type from Goober Breakout's LevelBuilder legend,
	so a saved level is exactly the grid the game's builder already understands.
	shape: full | top (thin bar at top of cell) | bottom (thin bar at floor) | laser | gem | coin
]]
local Palette = {}

local INK = Color3.fromRGB(28, 20, 40)

Palette.list = {
	{ ch = "#", name = "Steel", color = Color3.fromRGB(108, 106, 122) },
	{ ch = "I", name = "Ice", color = Color3.fromRGB(165, 228, 255) },
	{ ch = "C", name = "Glass", color = Color3.fromRGB(196, 232, 246), glyph = "/", hint = "breaks after you stand on it" },
	{ ch = "=", name = "Catwalk", color = Color3.fromRGB(150, 150, 170), shape = "top", hint = "one-way: jump up through it" },
	{ ch = "B", name = "Bounce", color = Color3.fromRGB(255, 205, 45), glyph = "UP" },
	{ ch = "^", name = "Spikes", color = Color3.fromRGB(232, 62, 62), glyph = "^^" },
	{ ch = "~", name = "Acid", color = Color3.fromRGB(96, 220, 60), glyph = "~" },
	{ ch = ">", name = "Belt right", color = Color3.fromRGB(72, 72, 96), glyph = ">>" },
	{ ch = "<", name = "Belt left", color = Color3.fromRGB(72, 72, 96), glyph = "<<" },
	{ ch = "T", name = "TNT", color = Color3.fromRGB(236, 72, 52), glyph = "TNT" },
	{ ch = "X", name = "Breakable", color = Color3.fromRGB(226, 198, 140), glyph = "X", hint = "blown up by TNT" },
	{ ch = "K", name = "Crate", color = Color3.fromRGB(176, 120, 64), glyph = "K", hint = "push, carry and throw" },
	{ ch = "l", name = "Laser", color = Color3.fromRGB(255, 50, 80), shape = "laser", hint = "switches on and off" },
	{ ch = "O", name = "Teleporter", color = Color3.fromRGB(170, 90, 255), glyph = "TP", hint = "pairs in order: 1st+2nd, 3rd+4th" },
	{ ch = "G", name = "Gem", color = Color3.fromRGB(70, 236, 190), shape = "gem" },
	{ ch = "S", name = "Contraband", color = Color3.fromRGB(255, 214, 60), shape = "coin", hint = "optional secret" },
	{ ch = "P", name = "Start", color = Color3.fromRGB(240, 128, 42), glyph = "P", hint = "only one per level" },
	{ ch = "c", name = "Checkpoint", color = Color3.fromRGB(255, 214, 60), glyph = "CP" },
	{ ch = "E", name = "Exit", color = Color3.fromRGB(96, 206, 116), glyph = "EXIT" },
	{ ch = "_", name = "Plate A", color = Color3.fromRGB(255, 150, 40), shape = "bottom", glyph = "A", hint = "opens every Door A" },
	{ ch = "D", name = "Door A", color = Color3.fromRGB(255, 150, 40), glyph = "A" },
	{ ch = ",", name = "Plate B", color = Color3.fromRGB(40, 200, 230), shape = "bottom", glyph = "B", hint = "opens every Door B" },
	{ ch = "d", name = "Door B", color = Color3.fromRGB(40, 200, 230), glyph = "B" },
}

Palette.byChar = {}
for i, e in Palette.list do
	e.order = i
	Palette.byChar[e.ch] = e
end

-- every character a saved row may contain ("." = empty)
Palette.ALLOWED = "."
for _, e in Palette.list do
	Palette.ALLOWED ..= e.ch
end

local function frame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		f[k] = v
	end
	f.Parent = parent
	return f
end

-- draws one cell type filling `parent` (a cell-sized frame). px = cell size in pixels.
function Palette.draw(parent, e, z, px)
	z = z or 1
	local edge = { BorderSizePixel = 1, BorderMode = Enum.BorderMode.Inset, BorderColor3 = INK }
	local function solid(props)
		for k, v in edge do
			props[k] = v
		end
		return frame(parent, props)
	end
	local shape = e.shape or "full"
	if shape == "full" then
		solid({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = e.color, ZIndex = z })
	elseif shape == "top" then
		solid({ Size = UDim2.fromScale(1, 0.25), BackgroundColor3 = e.color, ZIndex = z })
	elseif shape == "bottom" then
		solid({ Position = UDim2.fromScale(0.08, 0.8), Size = UDim2.fromScale(0.84, 0.2), BackgroundColor3 = e.color, ZIndex = z })
	elseif shape == "laser" then
		solid({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.22, 1), BackgroundColor3 = e.color, ZIndex = z })
	elseif shape == "gem" then
		local d = solid({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.52, 0.52), Rotation = 45, BackgroundColor3 = e.color, ZIndex = z })
		frame(d, { Position = UDim2.fromScale(0.12, 0.12), Size = UDim2.fromScale(0.4, 0.4), BackgroundColor3 = e.color:Lerp(Color3.new(1, 1, 1), 0.5), ZIndex = z + 1 })
	elseif shape == "coin" then
		local d = frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), BackgroundColor3 = Color3.fromRGB(34, 32, 48), ZIndex = z })
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = d
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = utf8.char(0x2605)
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		t.TextColor3 = e.color
		t.ZIndex = z + 1
		t.Parent = d
	end
	if e.glyph and (px or 30) >= 14 then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = shape == "bottom" and UDim2.fromScale(0.5, 0.4) or UDim2.fromScale(0.5, 0.5)
		t.Size = UDim2.fromScale(0.86, shape == "bottom" and 0.5 or 0.6)
		t.Text = e.glyph
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		local lum = 0.299 * e.color.R + 0.587 * e.color.G + 0.114 * e.color.B
		t.TextColor3 = shape == "bottom" and e.color or (lum > 0.55 and INK or Color3.new(1, 1, 1))
		t.TextTransparency = 0.1
		t.ZIndex = z + 2
		t.Parent = parent
	end
end

return Palette
