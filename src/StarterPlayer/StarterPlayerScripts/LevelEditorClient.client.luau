--[[
	LevelEditorClient: paint Goober Breakout levels on a grid and save them.

	Left drag = paint with the selected block, right drag = erase, middle drag = pan.
	Keys: B brush, R box, E eraser, Ctrl+Z undo, Ctrl+Y / Ctrl+Shift+Z redo, Ctrl+S save,
	+ / - zoom, WASD / arrows pan.
	Saved levels go to the experience DataStore; switch "In game" on to add one to Goober Breakout.
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

local player = Players.LocalPlayer
local EditorFolder = ReplicatedStorage:WaitForChild("Editor")
local Ui = require(ReplicatedStorage:WaitForChild("Goober"):WaitForChild("Ui"))
local Palette = require(EditorFolder:WaitForChild("Palette"))
local RF = EditorFolder:WaitForChild("LevelEditor")
local C = Ui.C

local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Scriptable
cam.CFrame = CFrame.new(0, 5000, 0)

local gui = Ui.new("ScreenGui", { Name = "LevelEditor", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
Ui.box(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(18, 17, 27) })

------------------------------------------------------------------------
-- state
------------------------------------------------------------------------
local L = { id = nil, name = "New level", width = 60, height = 20, gemsRequired = 3, parTime = 60, published = false }
local grid = {}
local dirty = false
local tool = "brush"
local current = Palette.list[1]
local cs = 24 -- cell size in pixels
local undoStack, redoStack = {}, {}
local modalOpen = false
local PAD = 16

local function emptyGrid(W, H)
	local g = {}
	for x = 0, W - 1 do
		g[x] = {}
	end
	return g
end

------------------------------------------------------------------------
-- small widgets
------------------------------------------------------------------------
local function textbox(parent, props)
	props.BackgroundColor3 = C.SLOT
	props.TextColor3 = C.CREAM
	props.PlaceholderColor3 = C.MUTED
	props.Font = Ui.BODY
	props.TextSize = props.TextSize or 18
	props.ClearTextOnFocus = false
	props.BorderSizePixel = 0
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	local t = Ui.new("TextBox", props, parent)
	Ui.corner(t, UDim.new(0, 6))
	Ui.stroke(t, 2)
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, t)
	return t
end

local function heading(parent, text, y)
	return Ui.label(parent, { Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 18), Text = text, TextColor3 = C.ORANGE, TextXAlignment = Enum.TextXAlignment.Left })
end

------------------------------------------------------------------------
-- top bar
------------------------------------------------------------------------
local LEFT, RIGHT, TOPH = 236, 256, 60
local Y0 = GuiService:GetGuiInset().Y + 6 -- stay clear of the Roblox top bar
local top = Ui.panel(gui, { Position = UDim2.fromOffset(12, Y0), Size = UDim2.new(1, -24, 0, TOPH) })
Ui.tag(top, "LEVEL EDITOR", C.ORANGE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(150, 34) })
local nameBox = textbox(top, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 176, 0.5, 0), Size = UDim2.fromOffset(280, 38), Text = L.name, PlaceholderText = "Level name" })
local status = Ui.label(top, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 472, 0.5, 0), Size = UDim2.new(1, -472 - 560, 0, 18), Text = "", Font = Ui.BODY, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left })

local function topButton(text, color, x, w)
	return Ui.button(top, text, color, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(w, 40) })
end
local saveBtn = topButton("Save", C.ORANGE, -12, 110)
local publishBtn = topButton("In game: off", C.STEEL, -132, 170)
local levelsBtn = topButton("My levels", C.STEEL, -312, 130)
local newBtn = topButton("New", C.STEEL, -452, 96)

local statusToken = 0
local function setStatus(text, color, keep)
	statusToken += 1
	local tk = statusToken
	status.Text = text
	status.TextColor3 = color or C.MUTED
	if not keep then
		task.delay(4, function()
			if tk == statusToken then
				status.Text = dirty and "Unsaved changes" or ""
				status.TextColor3 = C.MUTED
			end
		end)
	end
end

------------------------------------------------------------------------
-- left: palette + tools
------------------------------------------------------------------------
local left = Ui.panel(gui, { Position = UDim2.fromOffset(12, Y0 + 12 + TOPH), Size = UDim2.new(0, LEFT, 1, -(Y0 + 24 + TOPH)) })
heading(left, "BLOCKS", 12)
local pal = Ui.new("ScrollingFrame", { Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 1, -212), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.MUTED, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, left)
Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(100, 40), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, pal)
Ui.new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3) }, pal)

local hintLabel = Ui.label(left, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -128), Size = UDim2.new(1, -28, 0, 34), Text = "", TextScaled = false, TextSize = 13, TextYAlignment = Enum.TextYAlignment.Top, Font = Ui.BODY, TextColor3 = C.MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })

local swatches = {}
local function selectBlock(e)
	current = e
	for ch, s in swatches do
		s.stroke.Color = ch == e.ch and C.YELLOW or C.INK
		s.stroke.Thickness = ch == e.ch and 3 or 2
	end
	hintLabel.Text = e.name .. (e.hint and (": " .. e.hint) or "")
	if tool == "erase" then
		tool = "brush"
	end
end

for _, e in Palette.list do
	local b = Ui.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.PANEL2, BorderSizePixel = 0, LayoutOrder = e.order }, pal)
	Ui.corner(b, UDim.new(0, 6))
	local st = Ui.stroke(b, 2)
	local holder = Ui.box(b, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromRGB(64, 60, 78) })
	Palette.draw(holder, e, 2, 28)
	Ui.label(b, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 40, 0.5, 0), Size = UDim2.new(1, -44, 0, 14), Text = e.name, Font = Ui.BODY, TextXAlignment = Enum.TextXAlignment.Left })
	swatches[e.ch] = { button = b, stroke = st }
	b.Activated:Connect(function()
		selectBlock(e)
		refreshTools()
	end)
end

heading(left, "TOOLS", 0).Position = UDim2.new(0, 14, 1, -118)
local toolBtns = {}
local function toolButton(id, text, i)
	local b = Ui.button(left, text, C.STEEL, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12 + (i - 1) * 72, 1, -52), Size = UDim2.fromOffset(66, 36) })
	toolBtns[id] = b
	b.Activated:Connect(function()
		tool = id
		refreshTools()
	end)
end
toolButton("brush", "Brush", 1)
toolButton("box", "Box", 2)
toolButton("erase", "Erase", 3)
function refreshTools()
	for id, b in toolBtns do
		Ui.recolor(b, id == tool and C.YELLOW or C.STEEL)
	end
end

local function smallButton(text, i)
	return Ui.button(left, text, C.PANEL2, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12 + (i - 1) * 54, 1, -10), Size = UDim2.fromOffset(48, 34) })
end
local undoBtn = smallButton("Undo", 1)
local redoBtn = smallButton("Redo", 2)
local zoomOutBtn = smallButton("-", 3)
local zoomInBtn = smallButton("+", 4)

------------------------------------------------------------------------
-- right: settings + checks
------------------------------------------------------------------------
local right = Ui.panel(gui, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, Y0 + 12 + TOPH), Size = UDim2.new(0, RIGHT, 1, -(Y0 + 24 + TOPH)) })
heading(right, "LEVEL SETTINGS", 12)
local fields = {}
local function field(key, text, y)
	Ui.label(right, { Position = UDim2.fromOffset(14, y + 9), Size = UDim2.fromOffset(120, 16), Text = text, Font = Ui.BODY, TextXAlignment = Enum.TextXAlignment.Left })
	local t = textbox(right, { Position = UDim2.new(1, -104, 0, y), Size = UDim2.fromOffset(90, 34), Text = tostring(L[key]), TextXAlignment = Enum.TextXAlignment.Center })
	fields[key] = t
	return t
end
field("width", "Width (cells)", 40)
field("height", "Height (cells)", 80)
field("gemsRequired", "Gems to open exit", 120)
field("parTime", "Par time (sec)", 160)

heading(right, "CHECKS", 214)
local checkList = Ui.box(right, { Position = UDim2.fromOffset(14, 238), Size = UDim2.new(1, -28, 0, 150), BackgroundTransparency = 1 })
Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, checkList)

heading(right, "HOW TO", 404)
Ui.label(right, {
	Position = UDim2.fromOffset(14, 428),
	Size = UDim2.new(1, -28, 0, 150),
	TextScaled = false,
	TextSize = 13,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Font = Ui.BODY,
	TextColor3 = C.MUTED,
	LineHeight = 1.2,
	Text = "Left drag: paint\nRight drag: erase\nMiddle drag or WASD: move around\n+ / - : zoom\nCtrl+Z / Ctrl+Y: undo / redo\nCtrl+S: save\n\nOne cell = 4 studs. The bottom row is the floor.",
})

------------------------------------------------------------------------
-- canvas
------------------------------------------------------------------------
local view = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(24 + LEFT, Y0 + 12 + TOPH),
	Size = UDim2.new(1, -(48 + LEFT + RIGHT), 1, -(Y0 + 24 + TOPH)),
	BackgroundColor3 = Color3.fromRGB(26, 24, 38),
	BorderSizePixel = 0,
	ScrollBarThickness = 10,
	ScrollBarImageColor3 = C.MUTED,
	ScrollingDirection = Enum.ScrollingDirection.XY,
	ElasticBehavior = Enum.ElasticBehavior.Never,
	VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
}, gui)
Ui.stroke(view, 3)
local canvas = Ui.box(view, { Position = UDim2.fromOffset(PAD, PAD), BackgroundColor3 = Color3.fromRGB(64, 60, 78) })
local lineLayer = Ui.box(canvas, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
local cellLayer = Ui.box(canvas, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
local hover = Ui.box(canvas, { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, ZIndex = 20, Visible = false })
Ui.stroke(hover, 2, C.YELLOW)
local boxPreview = Ui.box(canvas, { BackgroundColor3 = C.YELLOW, BackgroundTransparency = 0.75, ZIndex = 19, Visible = false })
Ui.stroke(boxPreview, 2, C.YELLOW)
local coordLabel = Ui.label(gui, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -(RIGHT + 40), 1, -24), Size = UDim2.fromOffset(160, 16), Text = "", Font = Ui.BODY, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

local cellViews = {}
local function key(x, y)
	return x * 1000 + y
end

local function drawCell(x, y)
	local k = key(x, y)
	if cellViews[k] then
		cellViews[k]:Destroy()
		cellViews[k] = nil
	end
	local ch = grid[x] and grid[x][y]
	if not ch then
		return
	end
	local e = Palette.byChar[ch]
	if not e then
		return
	end
	local holder = Ui.box(cellLayer, { Position = UDim2.fromOffset(x * cs, (L.height - 1 - y) * cs), Size = UDim2.fromOffset(cs, cs), BackgroundTransparency = 1, ZIndex = 3 })
	Palette.draw(holder, e, 3, cs)
	cellViews[k] = holder
end

local function redrawAll()
	local W, H = L.width, L.height
	canvas.Size = UDim2.fromOffset(W * cs, H * cs)
	view.CanvasSize = UDim2.fromOffset(W * cs + PAD * 2, H * cs + PAD * 2)
	lineLayer:ClearAllChildren()
	for x = 0, W do
		Ui.box(lineLayer, { Position = UDim2.fromOffset(x * cs, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = x % 5 == 0 and 0.84 or 0.93, ZIndex = 2 })
	end
	for y = 0, H do
		Ui.box(lineLayer, { Position = UDim2.fromOffset(0, y * cs), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = y % 5 == 0 and 0.84 or 0.93, ZIndex = 2 })
	end
	cellLayer:ClearAllChildren()
	cellViews = {}
	for x = 0, W - 1 do
		for y = 0, H - 1 do
			if grid[x][y] then
				drawCell(x, y)
			end
		end
	end
	hover.Size = UDim2.fromOffset(cs, cs)
end

------------------------------------------------------------------------
-- checks
------------------------------------------------------------------------
local function analyze()
	local n = {}
	for x = 0, L.width - 1 do
		for y = 0, L.height - 1 do
			local ch = grid[x][y]
			if ch then
				n[ch] = (n[ch] or 0) + 1
			end
		end
	end
	local function c(ch)
		return n[ch] or 0
	end
	local items = {
		{ c("P") == 1, c("P") == 0 and "Place a Start (P)" or (c("P") == 1 and "Start placed" or "Only one Start allowed") },
		{ c("E") >= 1, c("E") >= 1 and "Exit placed" or "Place an Exit" },
		{ c("G") >= L.gemsRequired, string.format("Gems: %d placed, %d needed", c("G"), L.gemsRequired) },
		{ c("O") % 2 == 0, c("O") % 2 == 0 and "Teleporters paired" or "Teleporters need pairs" },
	}
	if c("D") > 0 or c("_") > 0 then
		table.insert(items, { c("D") > 0 and c("_") > 0, "Plate A + Door A" })
	end
	if c("d") > 0 or c(",") > 0 then
		table.insert(items, { c("d") > 0 and c(",") > 0, "Plate B + Door B" })
	end
	local allOk = true
	for _, it in items do
		allOk = allOk and it[1]
	end
	return items, allOk
end

local lastOk = false
local function refreshChecks()
	checkList:ClearAllChildren()
	Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, checkList)
	local items, allOk = analyze()
	lastOk = allOk
	for i, it in items do
		local row = Ui.box(checkList, { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = i })
		local dot = Ui.box(row, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = it[1] and C.GREEN or C.RED })
		Ui.corner(dot, UDim.new(1, 0))
		Ui.stroke(dot, 2)
		Ui.label(row, { Position = UDim2.fromOffset(20, 2), Size = UDim2.new(1, -20, 1, -4), Text = it[2], Font = Ui.BODY, TextColor3 = it[1] and C.CREAM or C.MUTED, TextXAlignment = Enum.TextXAlignment.Left })
	end
end

local function refreshPublish()
	if L.published then
		Ui.recolor(publishBtn, C.GREEN, "In game: on")
	else
		Ui.recolor(publishBtn, C.STEEL, "In game: off")
	end
end

local function markDirty()
	dirty = true
	if status.Text == "" then
		status.Text = "Unsaved changes"
		status.TextColor3 = C.MUTED
	end
end

------------------------------------------------------------------------
-- editing
------------------------------------------------------------------------
local stroke = nil -- { changes = {...} } while a paint/box/erase is in progress

local function record(x, y, old, new)
	if stroke then
		table.insert(stroke.changes, { x, y, old, new })
	end
	markDirty()
end

local function setCell(x, y, ch)
	if x < 0 or y < 0 or x >= L.width or y >= L.height then
		return
	end
	local old = grid[x][y]
	if old == ch then
		return
	end
	if ch == "P" then -- only one start
		for xx = 0, L.width - 1 do
			for yy = 0, L.height - 1 do
				if grid[xx][yy] == "P" then
					record(xx, yy, "P", nil)
					grid[xx][yy] = nil
					drawCell(xx, yy)
				end
			end
		end
	end
	record(x, y, old, ch)
	grid[x][y] = ch
	drawCell(x, y)
end

local function applyChanges(changes, forward)
	if forward then
		for _, c in changes do
			grid[c[1]][c[2]] = c[4]
			drawCell(c[1], c[2])
		end
	else
		for i = #changes, 1, -1 do
			local c = changes[i]
			grid[c[1]][c[2]] = c[3]
			drawCell(c[1], c[2])
		end
	end
	markDirty()
	refreshChecks()
end

local function undo()
	local s = table.remove(undoStack)
	if s then
		applyChanges(s, false)
		table.insert(redoStack, s)
	end
end
local function redo()
	local s = table.remove(redoStack)
	if s then
		applyChanges(s, true)
		table.insert(undoStack, s)
	end
end

local function mouse()
	return UIS:GetMouseLocation()
end
local function overView(m)
	local a, s = view.AbsolutePosition, view.AbsoluteSize
	return m.X >= a.X and m.Y >= a.Y and m.X <= a.X + s.X - 12 and m.Y <= a.Y + s.Y - 12
end
local function cellAt(m)
	local rel = m - canvas.AbsolutePosition
	local x = math.floor(rel.X / cs)
	local row = math.floor(rel.Y / cs)
	return x, L.height - 1 - row
end

local function paintLine(x0, y0, x1, y1, ch)
	local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0))
	for i = 0, steps do
		local t = steps == 0 and 0 or i / steps
		setCell(math.floor(x0 + (x1 - x0) * t + 0.5), math.floor(y0 + (y1 - y0) * t + 0.5), ch)
	end
end

local function showBox(x0, y0, x1, y1)
	local ax, bx = math.min(x0, x1), math.max(x0, x1)
	local ay, by = math.min(y0, y1), math.max(y0, y1)
	boxPreview.Position = UDim2.fromOffset(ax * cs, (L.height - 1 - by) * cs)
	boxPreview.Size = UDim2.fromOffset((bx - ax + 1) * cs, (by - ay + 1) * cs)
	boxPreview.Visible = true
end

local function beginStroke(button)
	local x, y = cellAt(mouse())
	local erasing = button == Enum.UserInputType.MouseButton2 or tool == "erase"
	local ch = (not erasing) and current.ch or nil
	stroke = { changes = {}, ch = ch, start = { x, y }, last = { x, y }, box = tool == "box" and button == Enum.UserInputType.MouseButton1, button = button }
	if stroke.box then
		showBox(x, y, x, y)
	else
		setCell(x, y, ch)
	end
end

local function moveStroke()
	if not stroke then
		return
	end
	local x, y = cellAt(mouse())
	if stroke.box then
		showBox(stroke.start[1], stroke.start[2], x, y)
	elseif x ~= stroke.last[1] or y ~= stroke.last[2] then
		paintLine(stroke.last[1], stroke.last[2], x, y, stroke.ch)
	end
	stroke.last = { x, y }
end

local function endStroke()
	if not stroke then
		return
	end
	if stroke.box then
		boxPreview.Visible = false
		local x0, y0, x1, y1 = stroke.start[1], stroke.start[2], stroke.last[1], stroke.last[2]
		local ch = stroke.ch
		if ch == "P" then
			setCell(x1, y1, ch)
		else
			for x = math.min(x0, x1), math.max(x0, x1) do
				for y = math.min(y0, y1), math.max(y0, y1) do
					setCell(x, y, ch)
				end
			end
		end
	end
	if #stroke.changes > 0 then
		table.insert(undoStack, stroke.changes)
		if #undoStack > 200 then
			table.remove(undoStack, 1)
		end
		redoStack = {}
	end
	stroke = nil
	refreshChecks()
end

------------------------------------------------------------------------
-- zoom / pan
------------------------------------------------------------------------
local function setZoom(n)
	n = math.clamp(n, 10, 48)
	if n == cs then
		return
	end
	local win = view.AbsoluteWindowSize
	local center = view.CanvasPosition + win / 2
	local fx, fy = (center.X - PAD) / cs, (center.Y - PAD) / cs
	cs = n
	redrawAll()
	view.CanvasPosition = Vector2.new(fx * cs + PAD, fy * cs + PAD) - win / 2
end

local function scrollToFloor()
	task.defer(function()
		view.CanvasPosition = Vector2.new(0, math.max(0, view.AbsoluteCanvasSize.Y - view.AbsoluteWindowSize.Y))
	end)
end

------------------------------------------------------------------------
-- level in / out
------------------------------------------------------------------------
local function toRows()
	local rows = {}
	for row = 0, L.height - 1 do
		local y = L.height - 1 - row
		local t = table.create(L.width)
		for x = 0, L.width - 1 do
			t[x + 1] = grid[x][y] or "."
		end
		rows[row + 1] = table.concat(t)
	end
	return rows
end

local function syncFields()
	nameBox.Text = L.name
	for k, t in fields do
		t.Text = tostring(L[k])
	end
	refreshPublish()
end

local function loadLevel(d)
	L = { id = d.id, name = d.name or "Untitled", width = d.width, height = d.height, gemsRequired = d.gemsRequired or 3, parTime = d.parTime or 60, published = d.published == true }
	grid = emptyGrid(L.width, L.height)
	for row, r in d.rows or {} do
		local y = L.height - row
		for x = 0, math.min(#r, L.width) - 1 do
			local ch = string.sub(r, x + 1, x + 1)
			if ch ~= "." and Palette.byChar[ch] then
				grid[x][y] = ch
			end
		end
	end
	undoStack, redoStack = {}, {}
	dirty = false
	syncFields()
	redrawAll()
	refreshChecks()
	scrollToFloor()
end

local function newLevel()
	local W, H = 60, 20
	local rows = {}
	for row = 1, H do
		local t = table.create(W, ".")
		if row == 1 or row == H then
			t = table.create(W, "#")
		else
			t[1], t[W] = "#", "#"
		end
		if row == H - 1 then
			t[3] = "P"
			t[W - 2] = "E"
		end
		rows[row] = table.concat(t)
	end
	loadLevel({ name = "New level", width = W, height = H, gemsRequired = 3, parTime = 60, rows = rows })
end

local function resize(W, H)
	W, H = math.clamp(math.floor(W), 10, 200), math.clamp(math.floor(H), 8, 60)
	if W == L.width and H == L.height then
		return
	end
	local g = emptyGrid(W, H)
	for x = 0, math.min(W, L.width) - 1 do
		for y = 0, math.min(H, L.height) - 1 do
			g[x][y] = grid[x][y]
		end
	end
	grid = g
	L.width, L.height = W, H
	undoStack, redoStack = {}, {}
	markDirty()
	syncFields()
	redrawAll()
	refreshChecks()
end

for k, t in fields do
	t.FocusLost:Connect(function()
		local v = tonumber(t.Text)
		if not v then
			t.Text = tostring(L[k])
			return
		end
		if k == "width" then
			resize(v, L.height)
		elseif k == "height" then
			resize(L.width, v)
		elseif k == "gemsRequired" then
			L.gemsRequired = math.clamp(math.floor(v), 0, 99)
			markDirty()
		elseif k == "parTime" then
			L.parTime = math.clamp(math.floor(v), 10, 900)
			markDirty()
		end
		t.Text = tostring(L[k])
		refreshChecks()
	end)
end
nameBox.FocusLost:Connect(function()
	local n = string.sub(nameBox.Text, 1, 40)
	if n ~= L.name then
		L.name = n
		markDirty()
	end
end)

local saving = false
local function save()
	if saving then
		return
	end
	saving = true
	L.name = string.sub(nameBox.Text, 1, 40)
	refreshChecks()
	if L.published and not lastOk then
		L.published = false
		refreshPublish()
		setStatus("Fix the checks before adding it to the game; saved as a draft.", C.YELLOW)
	end
	setStatus("Saving...", C.MUTED, true)
	local ok, res = pcall(function()
		return RF:InvokeServer("Save", { id = L.id, name = L.name, width = L.width, height = L.height, gemsRequired = L.gemsRequired, parTime = L.parTime, published = L.published, rows = toRows() })
	end)
	saving = false
	if ok and res and res.ok then
		L.id = res.id
		L.published = res.published
		dirty = false
		refreshPublish()
		if res.online then
			setStatus(L.published and "Saved. It's in the game." or "Saved as a draft.", C.GREEN)
		else
			setStatus("Saved for this session only (DataStore offline).", C.YELLOW)
		end
	else
		setStatus("Save failed: " .. tostring(ok and res and res.err or res), C.RED)
	end
end

------------------------------------------------------------------------
-- my levels list
------------------------------------------------------------------------
local modal = nil
local function closeModal()
	if modal then
		modal:Destroy()
		modal = nil
	end
	modalOpen = false
end

local function openLevels()
	closeModal()
	modalOpen = true
	local root = Ui.box(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 50 })
	modal = root
	local panel = Ui.panel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 520), ZIndex = 51 })
	local head = Ui.box(panel, { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.ORANGE, ZIndex = 52 })
	Ui.corner(head)
	Ui.box(head, { Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = C.ORANGE, ZIndex = 52 })
	Ui.label(head, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.5, 0), Size = UDim2.new(0.6, 0, 0, 26), Text = "MY LEVELS", TextColor3 = C.INK, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53 })
	Ui.hazard(panel, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 8), ZIndex = 52 })
	local listFrame = Ui.new("ScrollingFrame", { Position = UDim2.fromOffset(16, 76), Size = UDim2.new(1, -32, 1, -150), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.MUTED, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 52 }, panel)
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
	local info = Ui.label(listFrame, { Size = UDim2.new(1, -10, 0, 20), Text = "Loading...", Font = Ui.BODY, TextColor3 = C.MUTED, ZIndex = 53 })
	local close = Ui.button(panel, "Close", C.STEEL, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(140, 44), ZIndex = 53 })
	close.Activated:Connect(closeModal)

	local ok, list = pcall(function()
		return RF:InvokeServer("List")
	end)
	if modal ~= root then
		return
	end
	if not ok or type(list) ~= "table" then
		info.Text = "Couldn't load your levels."
		return
	end
	if #list == 0 then
		info.Text = "No saved levels yet. Build one and press Save."
		return
	end
	info:Destroy()
	for i, e in list do
		local row = Ui.box(listFrame, { Size = UDim2.new(1, -10, 0, 56), BackgroundColor3 = e.id == L.id and C.PANEL2:Lerp(C.ORANGE, 0.12) or C.PANEL2, LayoutOrder = i, ZIndex = 53 })
		Ui.corner(row)
		Ui.stroke(row, 2)
		Ui.label(row, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -330, 0, 20), Text = e.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 54 })
		Ui.label(row, { Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -330, 0, 14), Text = string.format("%d x %d   ·   saved %s", e.width, e.height, os.date("%b %d, %H:%M", e.updated or 0)), Font = Ui.BODY, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 54 })
		local toggle = Ui.button(row, e.published and "In game" or "Draft", e.published and C.GREEN or C.STEEL, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -196, 0.5, 0), Size = UDim2.fromOffset(110, 38), ZIndex = 54 })
		local open = Ui.button(row, "Open", C.ORANGE, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -100, 0.5, 0), Size = UDim2.fromOffset(88, 38), ZIndex = 54 })
		local del = Ui.button(row, "Delete", C.RED, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(82, 38), ZIndex = 54 })
		local busy = false
		toggle.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			local res = RF:InvokeServer("SetPublished", e.id, not e.published)
			busy = false
			if res and res.ok then
				if not e.published and not res.published then
					setStatus("That level needs a Start and an Exit before it can go in the game.", C.YELLOW)
				end
				e.published = res.published
				Ui.recolor(toggle, e.published and C.GREEN or C.STEEL, e.published and "In game" or "Draft")
				if e.id == L.id then
					L.published = e.published
					refreshPublish()
				end
			end
		end)
		local confirmOpen = false
		open.Activated:Connect(function()
			if dirty and not confirmOpen and e.id ~= L.id then
				confirmOpen = true
				Ui.recolor(open, C.YELLOW, "Discard?")
				return
			end
			local d = RF:InvokeServer("Load", e.id)
			if d then
				closeModal()
				loadLevel(d)
				setStatus("Opened " .. d.name, C.GREEN)
			end
		end)
		local confirmDel = false
		del.Activated:Connect(function()
			if not confirmDel then
				confirmDel = true
				Ui.recolor(del, C.YELLOW, "Sure?")
				return
			end
			local res = RF:InvokeServer("Delete", e.id)
			if res and res.ok then
				if e.id == L.id then
					L.id = nil
					L.published = false
					refreshPublish()
					markDirty()
				end
				row:Destroy()
			end
		end)
	end
end

------------------------------------------------------------------------
-- buttons
------------------------------------------------------------------------
saveBtn.Activated:Connect(save)
levelsBtn.Activated:Connect(openLevels)
publishBtn.Activated:Connect(function()
	refreshChecks()
	if not L.published and not lastOk then
		setStatus("Fix the red checks first, then switch it on.", C.YELLOW)
		return
	end
	L.published = not L.published
	refreshPublish()
	save()
end)
local confirmNew = false
newBtn.Activated:Connect(function()
	if dirty and not confirmNew then
		confirmNew = true
		Ui.recolor(newBtn, C.YELLOW, "Discard?")
		task.delay(3, function()
			confirmNew = false
			Ui.recolor(newBtn, C.STEEL, "New")
		end)
		return
	end
	confirmNew = false
	Ui.recolor(newBtn, C.STEEL, "New")
	newLevel()
	setStatus("New level", C.MUTED)
end)
undoBtn.Activated:Connect(undo)
redoBtn.Activated:Connect(redo)
zoomInBtn.Activated:Connect(function()
	setZoom(cs + 4)
end)
zoomOutBtn.Activated:Connect(function()
	setZoom(cs - 4)
end)

------------------------------------------------------------------------
-- input
------------------------------------------------------------------------
local panning = nil
local function ctrlDown()
	return UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl) or UIS:IsKeyDown(Enum.KeyCode.LeftSuper) or UIS:IsKeyDown(Enum.KeyCode.RightSuper) or UIS:IsKeyDown(Enum.KeyCode.LeftMeta) or UIS:IsKeyDown(Enum.KeyCode.RightMeta)
end

UIS.InputBegan:Connect(function(input)
	if modalOpen then
		return
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 then
		if UIS:GetFocusedTextBox() then
			UIS:GetFocusedTextBox():ReleaseFocus()
		end
		if not stroke and overView(mouse()) then
			beginStroke(t)
		end
		return
	elseif t == Enum.UserInputType.MouseButton3 then
		if overView(mouse()) then
			panning = { m = mouse(), p = view.CanvasPosition }
		end
		return
	end
	if t ~= Enum.UserInputType.Keyboard or UIS:GetFocusedTextBox() then
		return
	end
	local k = input.KeyCode
	if ctrlDown() then
		if k == Enum.KeyCode.Z then
			if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then
				redo()
			else
				undo()
			end
		elseif k == Enum.KeyCode.Y then
			redo()
		elseif k == Enum.KeyCode.S then
			save()
		end
		return
	end
	if k == Enum.KeyCode.B then
		tool = "brush"
		refreshTools()
	elseif k == Enum.KeyCode.R then
		tool = "box"
		refreshTools()
	elseif k == Enum.KeyCode.E then
		tool = "erase"
		refreshTools()
	elseif k == Enum.KeyCode.Equals or k == Enum.KeyCode.KeypadPlus then
		setZoom(cs + 4)
	elseif k == Enum.KeyCode.Minus or k == Enum.KeyCode.KeypadMinus then
		setZoom(cs - 4)
	end
end)

UIS.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local m = mouse()
	if panning then
		view.CanvasPosition = panning.p - (m - panning.m)
	end
	moveStroke()
	local x, y = cellAt(m)
	local inside = not modalOpen and overView(m) and x >= 0 and y >= 0 and x < L.width and y < L.height
	hover.Visible = inside
	if inside then
		hover.Position = UDim2.fromOffset(x * cs, (L.height - 1 - y) * cs)
		local ch = grid[x][y]
		coordLabel.Text = string.format("x %d   y %d%s", x, y, ch and ("   " .. Palette.byChar[ch].name) or "")
	else
		coordLabel.Text = ""
	end
end)

UIS.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if stroke and t == stroke.button then
		endStroke()
	elseif t == Enum.UserInputType.MouseButton1 and stroke and tool == "erase" then
		endStroke()
	elseif t == Enum.UserInputType.MouseButton3 then
		panning = nil
	end
end)

-- keyboard panning
local PAN = { [Enum.KeyCode.W] = Vector2.new(0, -1), [Enum.KeyCode.Up] = Vector2.new(0, -1), [Enum.KeyCode.S] = Vector2.new(0, 1), [Enum.KeyCode.Down] = Vector2.new(0, 1), [Enum.KeyCode.A] = Vector2.new(-1, 0), [Enum.KeyCode.Left] = Vector2.new(-1, 0), [Enum.KeyCode.D] = Vector2.new(1, 0), [Enum.KeyCode.Right] = Vector2.new(1, 0) }
RunService.RenderStepped:Connect(function(dt)
	if modalOpen or UIS:GetFocusedTextBox() or ctrlDown() then
		return
	end
	local d = Vector2.zero
	for k, v in PAN do
		if UIS:IsKeyDown(k) then
			d += v
		end
	end
	if d.Magnitude > 0 then
		view.CanvasPosition += d.Unit * 900 * dt
	end
end)

------------------------------------------------------------------------
-- start
------------------------------------------------------------------------
selectBlock(current)
refreshTools()
newLevel()
task.spawn(function()
	local ok, hello = pcall(function()
		return RF:InvokeServer("Hello")
	end)
	if ok and hello and hello.online then
		setStatus("Connected. Levels save to Goober Breakout.", C.GREEN)
	elseif ok and hello == nil then
		setStatus("You don't have permission to edit levels here.", C.RED, true)
	else
		setStatus("DataStore offline: saves only last until you stop. See the Output for why.", C.YELLOW, true)
	end
end)
