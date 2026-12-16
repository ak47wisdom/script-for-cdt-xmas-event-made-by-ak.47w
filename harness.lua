--=====================================================================
-- SCRIPT MADE BY a.k_47w — v2 (dark theme + HYBRID + WATCHER LOCK)
--   • local auto-collect + object scanner
--   • 🔍 SCANNER: lists what's nearby (name · parent · qty · distance)
--     → click an item to turn it into a target, even without knowing the name
--   • 🎯 TARGET FILTER: ☃ snowmen only | 🍪 cookies only | 🎯 both
--   • 🌐 SERVER HOP: ON = auto-hop when serverhoper detects nothing
--                   OFF = stops auto-collect + warns, LOCKED until manual restart
--   • Dark theme: near-black windows, white text
--   • HYBRID: PC layout on wide screens, mobile layout on narrow ones
--   • Touch + mouse dragging (Draggable deprecated workaround)
--
-- Usage:
--   1. Save as "harness.lua" in your executor's workspace.
--   2. Fill TARGET_PLACE_ID with the PlaceId of YOUR testing place.
--   3. Enter a vehicle and turn on auto-collect.
--   4. "🔍 Scanner": find the cookie in the list and click it.
--   5. "🎯 Target" toggles snowmen only / cookies only / both.
--   6. "🌐 Server Hop" toggles auto-hop / warning-only mode.
--=====================================================================

local TARGET_PLACE_ID = 0 -- <<< PlaceId of YOUR testing place (0 = no guard)

if TARGET_PLACE_ID ~= 0 and game.PlaceId ~= TARGET_PLACE_ID then
    return warn("[harness] PlaceId outside test target — aborted")
end

local Workspace       = game:GetService("Workspace")
local Players         = game:GetService("Players")
local UIS             = game:GetService("UserInputService")
local HttpService     = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
player.CharacterAdded:Connect(function(c) character = c end)

--==================== COLOR PALETTE (dark theme) ====================
local C = {
    WINDOW      = Color3.fromRGB(12, 12, 14),    -- window background (very dark)
    TITLE       = Color3.fromRGB(20, 20, 24),    -- title bar (near-black)
    STATUS      = Color3.new(1, 1, 1),           -- status text (white)
    LOGBG       = Color3.fromRGB(8, 8, 10),      -- log box background
    LOGTEXT     = Color3.new(1, 1, 1),           -- log text (white)
    PANEL       = Color3.fromRGB(10, 10, 12),    -- speeds panel background
    LABEL       = Color3.new(1, 1, 1),           -- slider labels (white)
    VALUE       = Color3.new(1, 1, 1),           -- slider value text (white)
    TRACK       = Color3.fromRGB(28, 28, 32),    -- slider track
    FILL        = Color3.fromRGB(150, 150, 155), -- slider fill (neutral)
    BTN         = Color3.fromRGB(10, 10, 10),    -- standard buttons
    BTN_INFO    = Color3.fromRGB(10, 10, 10),    -- scanner / target / hop buttons
    SCANWIN     = Color3.fromRGB(12, 12, 14),    -- scanner window
    SCANTITLE   = Color3.fromRGB(20, 20, 24),    -- scanner title bar
    HINT        = Color3.fromRGB(200, 200, 200), -- scanner hint text
    PLACEHOLDER = Color3.fromRGB(120, 120, 126), -- textbox placeholder
    INPUTBG     = Color3.fromRGB(20, 20, 24),    -- textbox background
    INPUTTEXT   = Color3.new(1, 1, 1),           -- textbox text (white)
    INFO        = Color3.new(1, 1, 1),           -- scanInfo label (white)
    LISTBG      = Color3.fromRGB(8, 8, 10),      -- scan list background
    ROW_DEFAULT = Color3.fromRGB(16, 16, 18),    -- list row (no hitbox)
    ROW_HIT     = Color3.fromRGB(30, 26, 26),    -- list row (has hitbox, warm tint)
    ROW_CURRENT = Color3.fromRGB(40, 34, 34),    -- list row (current target)
    ROW_TEXT    = Color3.new(1, 1, 1),           -- row text (white)
    ROW_TEXT_HIT = Color3.new(1, 1, 1),          -- row text hitbox (white)
    ROW_TEXT_CUR = Color3.fromRGB(255, 235, 235),-- row text current (warm white)
}

--==================== SPEEDS (ORIGINAL DEFAULTS) ====================
local DEFAULT_CONFIG = {
    JUMP         = 200,
    MAX_JUMPS    = 30,
    JUMP_WAIT    = 0.03,
    CHECK_WAIT   = 0.05,
    LOOP_WAIT    = 0.10,
    OFFSET_Y     = 6,
    INACT_LIMIT  = 30,
    GRACE        = 25,
}

local SPECS = {
    { chave = "JUMP",        rotulo = "Jump per hop",            min = 50,   max = 600,  passo = 10,   fmt = function(v) return ("%d st"):format(math.floor(v + 0.5)) end },
    { chave = "MAX_JUMPS",   rotulo = "Hops per target",         min = 5,    max = 60,   passo = 1,    fmt = function(v) return ("%d"):format(math.floor(v + 0.5)) end },
    { chave = "JUMP_WAIT",   rotulo = "Wait between hops",       min = 0.01, max = 0.50, passo = 0.01, fmt = function(v) return ("%.2fs"):format(v) end },
    { chave = "CHECK_WAIT",  rotulo = "Check wait",              min = 0.01, max = 0.50, passo = 0.01, fmt = function(v) return ("%.2fs"):format(v) end },
    { chave = "LOOP_WAIT",   rotulo = "Loop interval",           min = 0.02, max = 1.00, passo = 0.01, fmt = function(v) return ("%.2fs"):format(v) end },
    { chave = "OFFSET_Y",    rotulo = "Vertical offset",         min = 0,    max = 20,   passo = 1,    fmt = function(v) return ("%d st"):format(math.floor(v + 0.5)) end },
    { chave = "INACT_LIMIT", rotulo = "Stop auto-collect after", min = 5,    max = 120,  passo = 5,    fmt = function(v) return ("%ds"):format(math.floor(v + 0.5)) end },
    { chave = "GRACE",       rotulo = "Grace before arming",     min = 0,    max = 120,  passo = 5,    fmt = function(v) return ("%ds"):format(math.floor(v + 0.5)) end },
}

local config = {}
for _, spec in ipairs(SPECS) do
    config[spec.chave] = DEFAULT_CONFIG[spec.chave]
end

--==================== TARGET FILTER ====================
local filtro = {
    modo   = "SNOW",       -- SNOW | COOKIE | BOTH
    snow   = "snowman",
    cookie = "",
}

local MODE_ORDER = { "SNOW", "COOKIE", "BOTH" }
local MODE_LABELS = {
    SNOW   = "☃ snowmen only",
    COOKIE = "🍪 cookies only",
    BOTH   = "🎯 snowmen + cookies",
}

--==================== SERVER HOP OPTION ====================
local serverHopEnabled = false   -- ON = hop automatically | OFF = stop + warn (locked)

--==================== PERSISTENCE ====================
local STATE_FILE = "harness_state.json"

local hasFS = type(writefile) == "function" and type(readfile) == "function"
local diskState = { resume = false, switches = 0 }

local function saveState(resume)
    if resume ~= nil then diskState.resume = resume end
    if not hasFS then return false end
    return (pcall(function()
        writefile(STATE_FILE, HttpService:JSONEncode({
            resume   = diskState.resume,
            switches = diskState.switches,
            config   = config,
            filtro   = filtro,
            hop      = serverHopEnabled,
        }))
    end))
end

local function loadState()
    if not hasFS then return end
    pcall(function()
        if not (isfile and isfile(STATE_FILE)) then return end
        local data = HttpService:JSONDecode(readfile(STATE_FILE))
        if typeof(data) ~= "table" then return end
        diskState.resume   = data.resume == true
        diskState.switches = tonumber(data.switches) or 0
        if typeof(data.config) == "table" then
            for _, spec in ipairs(SPECS) do
                local v = tonumber(data.config[spec.chave])
                if v then config[spec.chave] = math.clamp(v, spec.min, spec.max) end
            end
        end
        if typeof(data.filtro) == "table" then
            local modo = data.filtro.modo
            if modo == "SNOW" or modo == "COOKIE" or modo == "BOTH" then
                filtro.modo = modo
            end
            if type(data.filtro.snow) == "string" and data.filtro.snow ~= "" then
                filtro.snow = data.filtro.snow
            end
            if type(data.filtro.cookie) == "string" then
                filtro.cookie = data.filtro.cookie
            end
        end
        if type(data.hop) == "boolean" then
            serverHopEnabled = data.hop
        end
    end)
end

loadState()

--==================== SCREEN DETECTION (HYBRID) ====================
local vp = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize)
    or Vector2.new(1024, 768)
local isMobile = vp.X < 900   -- narrow screen = mobile layout

--==================== UI ====================
local gui = Instance.new("ScreenGui")
gui.Name = "HarnessUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")

--==================== DRAG POR TOQUE/MOUSE ====================
local function makeDraggable(frame, handle)
    handle = handle or frame
    local dragging, dragStart, startPos = false, nil, nil

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = false
                end
            end)
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

--==================== LAYOUT ====================
local Y_BUTTONS     = 88
local BUTTON_STEP   = 40   -- bigger touch step (was 32)
local BUTTON_HEIGHT = 34   -- bigger button height (was 28)
local BUTTON_COUNT  = 6
local CLOSED_HEIGHT = Y_BUTTONS + (BUTTON_COUNT - 1) * BUTTON_STEP + BUTTON_HEIGHT + 8
local PANEL_Y       = CLOSED_HEIGHT - 4

local window = Instance.new("Frame")
window.Size = UDim2.fromOffset(300, CLOSED_HEIGHT)
-- HYBRID: PC = fixed 20px from left edge | mobile = 2% scale
window.Position = isMobile
    and UDim2.new(0.02, 0, 0.5, -CLOSED_HEIGHT / 2)
    or  UDim2.new(0, 20, 0.5, -CLOSED_HEIGHT / 2)
window.BackgroundColor3 = C.WINDOW
window.BorderSizePixel = 0
window.Active = true
window.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 26)
title.BackgroundColor3 = C.TITLE
title.Text = "   A.K_47w GUI FOR XMAS EVENT CDT v1"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.Parent = window

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 0, 18)
status.Position = UDim2.fromOffset(8, 28)
status.BackgroundTransparency = 1
status.TextColor3 = C.STATUS
status.TextXAlignment = Enum.TextXAlignment.Left
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.Text = "idle"
status.Parent = window

local logBox = Instance.new("TextLabel")
logBox.Size = UDim2.new(1, -16, 0, 36)
logBox.Position = UDim2.fromOffset(8, 48)
logBox.BackgroundColor3 = C.LOGBG
logBox.TextColor3 = C.LOGTEXT
logBox.TextSize = 10
logBox.Font = Enum.Font.Code
logBox.TextXAlignment = Enum.TextXAlignment.Left
logBox.TextYAlignment = Enum.TextYAlignment.Top
logBox.TextWrapped = true
logBox.Text = ""
logBox.Parent = window

--==================== LOG ====================
local logLines = {}

local function log(msg)
    table.insert(logLines, ("%s %s"):format(os.date("%H:%M:%S"), msg))
    while #logLines > 2 do table.remove(logLines, 1) end
    logBox.Text = table.concat(logLines, "\n")
    print("[harness] " .. msg)
end

if not hasFS then
    log("WARNING: no writefile/readfile — config won't persist")
end

--==================== SERVER HOP ACTION ====================
local hopping = false

local function hopServer()
    if hopping then return end
    hopping = true
    diskState.switches += 1
    saveState()
    log("HOPPING SERVER — please wait...")
    pcall(function()
        TeleportService:Teleport(game.PlaceId, player)
    end)
    -- if teleport fails, allow retry after a short delay
    task.delay(3, function() hopping = false end)
end

--==================== BUTTONS ====================
local function makeButton(text, row, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, BUTTON_HEIGHT)
    b.Position = UDim2.fromOffset(8, Y_BUTTONS + (row - 1) * BUTTON_STEP)
    b.BackgroundColor3 = color or C.BTN
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.Parent = window
    return b
end

local btnAuto      = makeButton("☠ Auto-Collect: OFF", 1, C.BTN)
local btnAlvo      = makeButton("🎯 Target: ☃ snowmen only", 2, C.BTN_INFO)
local btnScan      = makeButton("🔍 Scanner (show)", 3, C.BTN_INFO)
local btnHop       = makeButton("🌐 Server Hop: OFF", 4, C.BTN)
local btnManualHop = makeButton("🔄 change server", 5, Color3.fromRGB(10, 10, 10))
local btnVeloc     = makeButton("⚙ Speeds (show)", 6, C.BTN)

--==================== SPEEDS PANEL ====================
local panelHeight = (#SPECS * 34) + (#SPECS * 2) + 28 + 8

local panel = Instance.new("Frame")
panel.Size = UDim2.new(1, -16, 0, panelHeight)
panel.Position = UDim2.fromOffset(8, PANEL_Y)
panel.BackgroundColor3 = C.PANEL
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = window

local panelPad = Instance.new("UIPadding")
panelPad.PaddingTop = UDim.new(0, 4)
panelPad.PaddingBottom = UDim.new(0, 4)
panelPad.PaddingLeft = UDim.new(0, 4)
panelPad.PaddingRight = UDim.new(0, 4)
panelPad.Parent = panel

local panelLayout = Instance.new("UIListLayout")
panelLayout.Padding = UDim.new(0, 2)
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.Parent = panel

local sliders = {}

local function createSlider(spec, order)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 34)
    row.BackgroundTransparency = 1
    row.LayoutOrder = order
    row.Parent = panel

    local name = Instance.new("TextLabel")
    name.Size = UDim2.new(1, -70, 0, 14)
    name.BackgroundTransparency = 1
    name.Text = spec.rotulo
    name.TextColor3 = C.LABEL
    name.TextXAlignment = Enum.TextXAlignment.Left
    name.Font = Enum.Font.Gotham
    name.TextSize = 11
    name.Parent = row

    local valueLabel = Instance.new("TextLabel")
    valueLabel.Size = UDim2.fromOffset(66, 14)
    valueLabel.Position = UDim2.new(1, -66, 0, 0)
    valueLabel.BackgroundTransparency = 1
    valueLabel.TextColor3 = C.VALUE
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Font = Enum.Font.Code
    valueLabel.TextSize = 11
    valueLabel.Parent = row

    local track = Instance.new("TextButton")
    track.Size = UDim2.new(1, 0, 0, 12)
    track.Position = UDim2.fromOffset(0, 19)
    track.BackgroundColor3 = C.TRACK
    track.BorderSizePixel = 0
    track.AutoButtonColor = false
    track.Text = ""
    track.Parent = row

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = C.FILL
    fill.BorderSizePixel = 0
    fill.Parent = track

    local function apply(v)
        v = math.clamp(v, spec.min, spec.max)
        config[spec.chave] = v
        local frac = (v - spec.min) / (spec.max - spec.min)
        fill.Size = UDim2.fromScale(frac, 1)
        valueLabel.Text = spec.fmt(v)
    end

    local function applyX(x)
        local ap, as = track.AbsolutePosition, track.AbsoluteSize
        if as.X <= 0 then return end
        local frac = math.clamp((x - ap.X) / as.X, 0, 1)
        local raw = spec.min + frac * (spec.max - spec.min)
        local v = math.floor(raw / spec.passo + 0.5) * spec.passo
        apply(tonumber(("%.4f"):format(v)) or raw)
    end

    local dragging = false

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            applyX(input.Position.X)
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            applyX(input.Position.X)
        end
    end)

    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    apply(config[spec.chave])
    sliders[spec.chave] = { apply = apply }
end

for i, spec in ipairs(SPECS) do
    createSlider(spec, i)
end

local function refreshSliders()
    for _, spec in ipairs(SPECS) do
        local s = sliders[spec.chave]
        if s then s.apply(config[spec.chave]) end
    end
end

-- Defaults / Save row
local buttonRow = Instance.new("Frame")
buttonRow.Size = UDim2.new(1, 0, 0, 28)
buttonRow.BackgroundTransparency = 1
buttonRow.LayoutOrder = 500
buttonRow.Parent = panel

local btnDefault = Instance.new("TextButton")
btnDefault.Size = UDim2.new(0.5, -2, 1, 0)
btnDefault.BackgroundColor3 = C.BTN
btnDefault.BorderSizePixel = 0
btnDefault.Text = "↺ Default"
btnDefault.TextColor3 = Color3.new(1, 1, 1)
btnDefault.Font = Enum.Font.GothamBold
btnDefault.TextSize = 12
btnDefault.Parent = buttonRow

local btnSave = Instance.new("TextButton")
btnSave.Size = UDim2.new(0.5, -2, 1, 0)
btnSave.Position = UDim2.new(0.5, 2, 0, 0)
btnSave.BackgroundColor3 = C.BTN
btnSave.BorderSizePixel = 0
btnSave.Text = "💾 Save config"
btnSave.TextColor3 = Color3.new(1, 1, 1)
btnSave.Font = Enum.Font.GothamBold
btnSave.TextSize = 12
btnSave.Parent = buttonRow

refreshSliders()

local OPEN_HEIGHT = PANEL_Y + panelHeight + 8
local expanded = false

btnVeloc.MouseButton1Click:Connect(function()
    expanded = not expanded
    panel.Visible = expanded
    window.Size = UDim2.fromOffset(300, expanded and OPEN_HEIGHT or CLOSED_HEIGHT)
    btnVeloc.Text = expanded and "⚙ Speeds (hide)" or "⚙ Speeds (show)"
end)

btnDefault.MouseButton1Click:Connect(function()
    for _, spec in ipairs(SPECS) do
        config[spec.chave] = DEFAULT_CONFIG[spec.chave]
    end
    refreshSliders()
    local ok = saveState()
    log(ok and "speeds restored and saved" or "default restored (not saved)")
    status.Text = ok and "default restored + saved" or "default restored"
end)

btnSave.MouseButton1Click:Connect(function()
    local ok = saveState()
    log(ok and "config saved to " .. STATE_FILE or "failed to save (no writefile)")
    status.Text = ok and "config saved" or "no file access"
end)

--==================== VEHICLE ====================
local function getCar()
    local char = character
    if not char then return nil end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid then return nil end
    local seat = humanoid.SeatPart
    if not seat then return nil end

    local car = seat
    local parent = seat.Parent
    while parent and parent ~= Workspace and not parent:IsA("Folder") do
        car = parent
        parent = parent.Parent
    end
    if car:IsA("Model") then return car, seat, humanoid end
    return nil
end

local function isInVehicle()
    local car = getCar()
    if car then return true end

    local char = character
    if not char then return false end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Sit then return true end

    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("VehicleSeat") or child:IsA("Seat") then
            return true
        end
    end

    return false
end

local function zeroVelocities(model)
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then
            p.AssemblyLinearVelocity = Vector3.zero
            p.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function jumpCar(destPos)
    local car, seat, humanoid = getCar()
    if not car or not character then return false end
    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local root = seat.AssemblyRootPart or seat
    local offset = root.CFrame:ToObjectSpace(hrp.CFrame)
    local dest = CFrame.new(destPos) * (root.CFrame - root.Position)

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = seat
    weld.Part1 = hrp
    weld.Parent = seat

    humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
    zeroVelocities(car)

    local anchored = {}
    for _, p in ipairs(car:GetDescendants()) do
        if p:IsA("BasePart") and not p.Anchored then
            p.Anchored = true
            table.insert(anchored, p)
        end
    end

    car:PivotTo(dest)
    hrp.CFrame = dest * offset
    task.wait(config.JUMP_WAIT)

    zeroVelocities(car)
    hrp.AssemblyLinearVelocity = Vector3.zero

    weld:Destroy()
    for _, p in ipairs(anchored) do p.Anchored = false end
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
    return true
end

--==================== TARGETS ====================
local targets = {}
local failures = {}
local emptyFilterWarned = false

local function filterEmpty()
    if filtro.modo == "COOKIE" then return filtro.cookie == "" end
    if filtro.modo == "SNOW" then return filtro.snow == "" end
    return (filtro.snow == "" and filtro.cookie == "")
end

local function normalize(t)
    return (tostring(t or "")):lower()
end

local function matches(obj, term)
    term = normalize(term)
    if term == "" then return false end
    if normalize(obj.Name):find(term, 1, true) then return true end
    local parent = obj.Parent
    if parent and normalize(parent.Name):find(term, 1, true) then return true end
    return false
end

local function isTarget(obj)
    if typeof(obj) ~= "Instance" or not obj:IsA("Model") then return false end
    if not obj:IsDescendantOf(Workspace) then return false end
    local useSnow = (filtro.modo == "SNOW" or filtro.modo == "BOTH")
    local useCookie = (filtro.modo == "COOKIE" or filtro.modo == "BOTH")
    if useSnow and matches(obj, filtro.snow) then return true end
    if useCookie and matches(obj, filtro.cookie) then return true end
    return false
end

local function register(obj)
    if not isTarget(obj) or targets[obj] then return end
    if not obj:FindFirstChildWhichIsA("BasePart", true) then return end
    targets[obj] = true
end

local function countTargets()
    local n = 0
    for model in pairs(targets) do
        if model:IsDescendantOf(Workspace) then
            n += 1
        else
            targets[model] = nil
        end
    end
    return n
end

local function scanModels(limit)
    local stack = { Workspace }
    local n = 0
    while #stack > 0 and n < (limit or 30000) do
        local obj = stack[#stack]
        stack[#stack] = nil
        n += 1
        if obj:IsA("Model") then
            register(obj)
        end
        if obj == Workspace or obj:IsA("Model") or obj:IsA("Folder") then
            for _, child in ipairs(obj:GetChildren()) do
                stack[#stack + 1] = child
            end
        end
    end
    return n
end

local function rebuildTargets()
    for k in pairs(targets) do targets[k] = nil end
    for k in pairs(failures) do failures[k] = nil end
    emptyFilterWarned = false
    scanModels()
    return countTargets()
end

rebuildTargets()

Workspace.DescendantAdded:Connect(function(d)
    local model = d:IsA("Model") and d or d:FindFirstAncestorOfClass("Model")
    if model then task.defer(register, model) end
end)

Workspace.DescendantRemoving:Connect(function(d)
    local model = d:IsA("Model") and d or d:FindFirstAncestorOfClass("Model")
    if model then
        if targets[model] then targets[model] = nil end
        if failures[model] then failures[model] = nil end
    end
end)

--==================== OBJECT SCANNER (HYBRID) ====================
local scan = {
    radius     = 600,
    maxItems   = 40,
    hitboxOnly = true,
}

local scanWindow = Instance.new("Frame")
scanWindow.Size = UDim2.fromOffset(330, 400)
-- HYBRID: PC = fixed 336px (right of main window) | mobile = centered
scanWindow.Position = isMobile
    and UDim2.new(0.5, 0, 0.5, -200)
    or  UDim2.new(0, 336, 0.5, -200)
scanWindow.BackgroundColor3 = C.SCANWIN
scanWindow.BorderSizePixel = 0
scanWindow.Active = true
scanWindow.Visible = false
scanWindow.Parent = gui

local scanTitle = Instance.new("TextLabel")
scanTitle.Size = UDim2.new(1, 0, 0, 26)
scanTitle.BackgroundColor3 = C.SCANTITLE
scanTitle.Text = "   🔍 OBJECT SCANNER"
scanTitle.TextColor3 = Color3.new(1, 1, 1)
scanTitle.TextXAlignment = Enum.TextXAlignment.Left
scanTitle.Font = Enum.Font.GothamBold
scanTitle.TextSize = 13
scanTitle.Parent = scanWindow

-- drag via title bar (touch + mouse)
makeDraggable(window, title)
makeDraggable(scanWindow, scanTitle)

local scanHint = Instance.new("TextLabel")
scanHint.Size = UDim2.new(1, -8, 0, 16)
scanHint.Position = UDim2.fromOffset(4, 28)
scanHint.BackgroundTransparency = 1
scanHint.Text = "click an item = it becomes the filter target"
scanHint.TextColor3 = C.HINT
scanHint.TextXAlignment = Enum.TextXAlignment.Left
scanHint.Font = Enum.Font.Gotham
scanHint.TextSize = 10
scanHint.Parent = scanWindow

local termInput = Instance.new("TextBox")
termInput.Size = UDim2.new(1, -90, 0, 24)
termInput.Position = UDim2.fromOffset(4, 46)
termInput.BackgroundColor3 = C.INPUTBG
termInput.BorderSizePixel = 0
termInput.Text = ""
termInput.PlaceholderText = "name or part of the name (e.g. cookie)"
termInput.PlaceholderColor3 = C.PLACEHOLDER
termInput.ClearTextOnFocus = false
termInput.TextColor3 = C.INPUTTEXT
termInput.TextXAlignment = Enum.TextXAlignment.Left
termInput.Font = Enum.Font.Code
termInput.TextSize = 11
termInput.Parent = scanWindow

local btnTerm = Instance.new("TextButton")
btnTerm.Size = UDim2.fromOffset(78, 24)
btnTerm.Position = UDim2.new(1, -82, 0, 46)
btnTerm.BackgroundColor3 = C.BTN
btnTerm.BorderSizePixel = 0
btnTerm.Text = "apply"
btnTerm.TextColor3 = Color3.new(1, 1, 1)
btnTerm.Font = Enum.Font.GothamBold
btnTerm.TextSize = 11
btnTerm.Parent = scanWindow

local btnRefresh = Instance.new("TextButton")
btnRefresh.Size = UDim2.new(0.34, -4, 0, 24)
btnRefresh.Position = UDim2.fromOffset(4, 72)
btnRefresh.BackgroundColor3 = C.BTN
btnRefresh.BorderSizePixel = 0
btnRefresh.Text = "🔄 Refresh"
btnRefresh.TextColor3 = Color3.new(1, 1, 1)
btnRefresh.Font = Enum.Font.GothamBold
btnRefresh.TextSize = 10
btnRefresh.Parent = scanWindow

local btnDest = Instance.new("TextButton")
btnDest.Size = UDim2.new(0.32, -2, 0, 24)
btnDest.Position = UDim2.new(0.34, 0, 0, 72)
btnDest.BackgroundColor3 = C.BTN_INFO
btnDest.BorderSizePixel = 0
btnDest.Text = "click: 🍪"
btnDest.TextColor3 = Color3.new(1, 1, 1)
btnDest.Font = Enum.Font.GothamBold
btnDest.TextSize = 10
btnDest.Parent = scanWindow

local btnHit = Instance.new("TextButton")
btnHit.Size = UDim2.new(0.34, -2, 0, 24)
btnHit.Position = UDim2.new(0.66, 2, 0, 72)
btnHit.BackgroundColor3 = C.BTN
btnHit.BorderSizePixel = 0
btnHit.Text = "◆ HitBox: ON"
btnHit.TextColor3 = Color3.new(1, 1, 1)
btnHit.Font = Enum.Font.GothamBold
btnHit.TextSize = 10
btnHit.Parent = scanWindow

local scanInfo = Instance.new("TextLabel")
scanInfo.Size = UDim2.new(1, -8, 0, 18)
scanInfo.Position = UDim2.fromOffset(4, 98)
scanInfo.BackgroundTransparency = 1
scanInfo.Text = "—"
scanInfo.TextColor3 = C.INFO
scanInfo.TextXAlignment = Enum.TextXAlignment.Left
scanInfo.Font = Enum.Font.Code
scanInfo.TextSize = 10
scanInfo.Parent = scanWindow

local scanList = Instance.new("ScrollingFrame")
scanList.Size = UDim2.new(1, -8, 1, -124)
scanList.Position = UDim2.fromOffset(4, 118)
scanList.BackgroundColor3 = C.LISTBG
scanList.BorderSizePixel = 0
scanList.ScrollBarThickness = 6
scanList.CanvasSize = UDim2.new()
scanList.AutomaticCanvasSize = Enum.AutomaticSize.Y
scanList.Parent = scanWindow

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 1)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = scanList

local clickDest = "COOKIE"

local function updateDestButton()
    btnDest.Text = (clickDest == "COOKIE") and "click: 🍪" or "click: ☃"
end

local function updateTargetButton()
    local lbl = MODE_LABELS[filtro.modo] or filtro.modo
    if filtro.modo == "COOKIE" and filtro.cookie == "" then
        lbl = "🍪 (set name)"
    elseif filtro.modo == "BOTH" and filtro.cookie == "" then
        lbl = "🎯 (missing 🍪)"
    end
    btnAlvo.Text = "🎯 Target: " .. lbl
end

local function applyName(name)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        log("empty term — ignored")
        return
    end

    if clickDest == "COOKIE" then
        filtro.cookie = name:lower()
        filtro.modo = "COOKIE"
    else
        filtro.snow = name:lower()
        if filtro.modo == "COOKIE" then filtro.modo = "SNOW" end
    end

    updateTargetButton()
    local n = rebuildTargets()
    saveState()

    log(("target %s = %q · %d in map"):format((clickDest == "COOKIE") and "cookie" or "snow", name, n))
    status.Text = ("filter: %s (%d)"):format(MODE_LABELS[filtro.modo] or "?", n)
end

local function scanOrigin()
    local car = getCar()
    if car then return car:GetPivot().Position end
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if hrp then return hrp.Position end
    local cam = Workspace.CurrentCamera
    if cam then return cam.CFrame.Position end
    return nil
end

local function doScan()
    local origin = scanOrigin()
    if not origin then return {}, 0 end

    local car = getCar()
    local cam = Workspace.CurrentCamera
    local seen, list = {}, {}
    local stack, n = { Workspace }, 0

    local function evaluate(obj, loosePart)
        local pos = loosePart and obj.Position or obj:GetPivot().Position
        if not pos then return end
        local dist = (pos - origin).Magnitude
        if dist > scan.radius then return end

        local hit = obj:FindFirstChild("HitBox", true) ~= nil
        if scan.hitboxOnly and not hit then return end

        local parent = obj.Parent and obj.Parent.Name or "-"
        local key = obj.Name .. "|" .. parent
        local reg = seen[key]
        if reg then
            reg.count += 1
            if dist < reg.dist then reg.dist = dist end
        else
            reg = { name = obj.Name, parent = parent, dist = dist, count = 1, hit = hit, sample = obj }
            seen[key] = reg
            list[#list + 1] = reg
        end
    end

    while #stack > 0 and n < 25000 do
        local obj = stack[#stack]
        stack[#stack] = nil
        n += 1

        local blocked = (character and obj == character)
            or (car and obj == car)
            or (cam and obj == cam)

        if not blocked then
            if obj:IsA("Model") then
                evaluate(obj, false)
            elseif obj:IsA("BasePart") then
                local parent = obj.Parent
                if parent == Workspace or (parent and parent:IsA("Folder")) then
                    evaluate(obj, true)
                end
            end

            if obj == Workspace or obj:IsA("Model") or obj:IsA("Folder") then
                for _, child in ipairs(obj:GetChildren()) do
                    stack[#stack + 1] = child
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.dist < b.dist end)
    while #list > scan.maxItems do
        table.remove(list)
    end
    return list, n
end

local function renderScan(list)
    for _, c in ipairs(scanList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end

    for i, reg in ipairs(list) do
        local isCurrent = (reg.sample ~= nil) and isTarget(reg.sample) or false

        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -10, 0, 22)
        b.LayoutOrder = i
        if isCurrent then
            b.BackgroundColor3 = C.ROW_CURRENT
        elseif reg.hit then
            b.BackgroundColor3 = C.ROW_HIT
        else
            b.BackgroundColor3 = C.ROW_DEFAULT
        end
        b.BorderSizePixel = 0
        b.Text = ("%s%s  ·  %s  ·  %dx  ·  %.0f st"):format(
            isCurrent and "🎯 " or (reg.hit and "◆ " or "· "), reg.name, reg.parent, reg.count, reg.dist)
        b.TextColor3 = isCurrent and C.ROW_TEXT_CUR
            or (reg.hit and C.ROW_TEXT_HIT or C.ROW_TEXT)
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.TextTruncate = Enum.TextTruncate.AtEnd
        b.Font = Enum.Font.Code
        b.TextSize = 10
        b.Parent = scanList

        b.MouseButton1Click:Connect(function()
            applyName(reg.name)
        end)
    end
end

local function updateScanner()
    local list, n = doScan()
    local suffix = ""

    if #list == 0 and scan.hitboxOnly then
        scan.hitboxOnly = false
        btnHit.Text = "◆ HitBox: OFF"
        list, n = doScan()
        suffix = " · HitBox OFF"
    end

    renderScan(list)
    scanInfo.Text = ("%d types · %d obj · radius %d%s"):format(#list, n, scan.radius, suffix)
end

updateDestButton()
updateTargetButton()

btnRefresh.MouseButton1Click:Connect(function()
    updateScanner()
end)

btnTerm.MouseButton1Click:Connect(function()
    applyName(termInput.Text)
end)

btnDest.MouseButton1Click:Connect(function()
    clickDest = (clickDest == "COOKIE") and "SNOW" or "COOKIE"
    updateDestButton()
end)

btnHit.MouseButton1Click:Connect(function()
    scan.hitboxOnly = not scan.hitboxOnly
    btnHit.Text = "◆ HitBox: " .. (scan.hitboxOnly and "ON" or "OFF")
    updateScanner()
end)

task.spawn(function()
    while true do
        task.wait(3)
        if scanWindow.Visible then
            pcall(updateScanner)
        end
    end
end)

--==================== CHASE ====================
local function targetPosition(model)
    if not model or not model:IsDescendantOf(Workspace) then return nil end
    local hit = model:FindFirstChild("HitBox", true)
    if hit and hit:IsA("BasePart") then return hit.Position end
    if model:IsA("BasePart") then return model.Position end
    local part = model:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end

local function chase(model)
    local car = getCar()
    if not car then return false, "no car" end

    local last = car:GetPivot().Position
    local noMove = 0

    for _ = 1, config.MAX_JUMPS do
        if not model:IsDescendantOf(Workspace) then return true end
        if not getCar() then return false, "no car" end

        local targetPos = targetPosition(model)
        if not targetPos then return true end

        local current = car:GetPivot().Position
        local dest = targetPos + Vector3.new(0, config.OFFSET_Y, 0)
        local dist = (dest - current).Magnitude
        if dist < 25 then return true end

        local n = math.max(1, math.ceil(dist / config.JUMP))
        jumpCar(current:Lerp(dest, 1 / n))

        task.wait(config.CHECK_WAIT)
        local new = car:GetPivot().Position
        if (new - last).Magnitude < 1 then
            noMove += 1
            if noMove >= 5 then
                car:PivotTo(CFrame.new(dest))
                noMove = 0
            end
        else
            noMove = 0
        end
        last = new
        task.wait(config.JUMP_WAIT)
    end
    return false, "not reached"
end

--==================== SERVERHOPER / INACTIVITY LIMIT ====================
local autoCollect = false
local stoppedByWatcher = false   -- NEW: watcher lock — only a manual click clears it

local serverhoper = {
    active         = false,
    armAt          = nil,
    lastCollect    = tick(),
    noTargetsSince = nil,
}

local function markCollect()
    serverhoper.lastCollect    = tick()
    serverhoper.noTargetsSince = nil
end

local function armServerhoper(delay)
    serverhoper.active         = false
    serverhoper.armAt          = tick() + (delay or config.GRACE)
    serverhoper.lastCollect    = tick()
    serverhoper.noTargetsSince = nil
    log(("serverhoper armed in %ds"):format(math.floor((delay or config.GRACE) + 0.5)))
end

local function updateHopButton()
    btnHop.Text = "🌐 Server Hop: " .. (serverHopEnabled and "ON" or "OFF")
end

updateHopButton()

--==================== MAIN LOOP ====================
task.spawn(function()
    while true do
        task.wait(config.LOOP_WAIT)

        -- 1) chase
        if autoCollect then
            local car = getCar()
            if car then
                local chosen, smallest = nil, math.huge
                local carPos = car:GetPivot().Position

                for model in pairs(targets) do
                    if model:IsDescendantOf(Workspace) then
                        local p = targetPosition(model)
                        if p then
                            local d = (p - carPos).Magnitude
                            if d < smallest then smallest, chosen = d, model end
                        end
                    else
                        targets[model] = nil
                        failures[model] = nil
                    end
                end

                if chosen then
                    local ok, reason = chase(chosen)
                    if ok then
                        targets[chosen]  = nil
                        failures[chosen] = nil
                        markCollect()
                        log(("chased: %s"):format(chosen.Name))
                    elseif reason == "not reached" then
                        failures[chosen] = (failures[chosen] or 0) + 1
                        if failures[chosen] >= 2 then
                            targets[chosen] = nil
                            failures[chosen] = nil
                            log(("discarded (unreachable): %s"):format(chosen.Name))
                        else
                            log(("didn't reach: %s"):format(chosen.Name))
                        end
                    else
                        log("no vehicle — chase aborted")
                    end
                end
            end
        end

        -- 2) arm serverhoper
        if not serverhoper.active then
            if autoCollect and getCar() and serverhoper.armAt and tick() >= serverhoper.armAt then
                serverhoper.active         = true
                serverhoper.lastCollect    = tick()
                serverhoper.noTargetsSince = nil
                status.Text = "serverhoper ACTIVE"
                log("serverhoper ACTIVE")
            end
        else
            -- 3) evaluate
            local now = tick()
            local n   = countTargets()

            if n == 0 then
                serverhoper.noTargetsSince = serverhoper.noTargetsSince or now
            else
                serverhoper.noTargetsSince = nil
            end

            local noTargets = serverhoper.noTargetsSince and (now - serverhoper.noTargetsSince) or 0
            local noCollect = now - serverhoper.lastCollect

            if filterEmpty() then
                if not emptyFilterWarned then
                    emptyFilterWarned = true
                    log("empty filter — monitoring suspended")
                end
            elseif noTargets >= config.INACT_LIMIT or noCollect >= config.INACT_LIMIT then
                -- WATCHER LOCK: stop everything, stays stopped until manual click
                autoCollect = false
                stoppedByWatcher = true          -- lock: no auto-rearm
                serverhoper.active = false
                serverhoper.armAt = nil
                btnAuto.Text = "☠ Auto-Collect: OFF (stopped)"
                btnAuto.BackgroundColor3 = Color3.fromRGB(67, 0, 0)

                if serverHopEnabled then
                    status.Text = "serverhoper: HOPPING SERVER..."
                    status.TextColor3 = Color3.fromRGB(160, 255, 124)
                    log(("no activity for %ds — server hopping now"):format(config.INACT_LIMIT))
                    task.spawn(hopServer)
                else
                    status.Text = "⚠ SWITCH SERVER NOW! — auto-collect STOPPED"
                    status.TextColor3 = Color3.fromRGB(139, 0, 0)
                    log(("⚠ no activity for %ds — auto-collect STOPPED (hop OFF). Click Auto-Collect to resume."):format(config.INACT_LIMIT))
                end
            end
        end
    end
end)

--==================== BUTTON HANDLERS ====================
btnAlvo.MouseButton1Click:Connect(function()
    local pos = table.find(MODE_ORDER, filtro.modo) or 1
    filtro.modo = MODE_ORDER[(pos % #MODE_ORDER) + 1]
    updateTargetButton()
    local n = rebuildTargets()
    saveState()
    status.Text = ("filter: %s (%d)"):format(MODE_LABELS[filtro.modo], n)
    log(("target mode: %s · %d in map"):format(MODE_LABELS[filtro.modo], n))
end)

btnScan.MouseButton1Click:Connect(function()
    scanWindow.Visible = not scanWindow.Visible
    btnScan.Text = scanWindow.Visible and "🔍 Scanner (hide)" or "🔍 Scanner (show)"
    if scanWindow.Visible then
        updateScanner()
    end
end)

btnHop.MouseButton1Click:Connect(function()
    serverHopEnabled = not serverHopEnabled
    updateHopButton()
    saveState()
    status.Text = serverHopEnabled and "server hop ON" or "server hop OFF (stop + warn)"
    log(serverHopEnabled
        and "server hop ON — will auto-hop when serverhoper detects nothing"
        or "server hop OFF — will STOP auto-collect and warn (locked until manual restart)")
end)

btnManualHop.MouseButton1Click:Connect(function()
    status.Text = "Trocando servidor..."
    status.TextColor3 = Color3.fromRGB(160, 255, 124)
    log("Trocando servidor manualmente...")
    hopServer()
end)

btnAuto.MouseButton1Click:Connect(function()
    if not autoCollect then
        -- manual click clears the watcher lock
        if stoppedByWatcher then
            stoppedByWatcher = false
            log("manual reactivation — watcher lock cleared")
        end

        if not isInVehicle() then
            game.StarterGui:SetCore("SendNotification", {
                Title = "⚠️ SPAWN A VEHICLE FIRST",
                Text = "Entre em um veículo primeiro para ativar o Auto-Collect!",
                Duration = 5
            })

            status.Text = "❌ No vehicle!!"
            status.TextColor3 = Color3.fromRGB(255, 100, 100)
            log("⚠️ WARNING: Get into a vehicle to use Auto-Collect!")
            return
        end

        autoCollect = true
        btnAuto.BackgroundColor3 = Color3.fromRGB(174, 255, 126)
        btnAuto.Text = "☠ Auto-Collect: ON"
        status.Text = "auto-collect active"
        status.TextColor3 = Color3.new(1, 1, 1)
        log("auto-collect ON")

        local n = countTargets()
        log(("targets in map: %d (%s)"):format(n, MODE_LABELS[filtro.modo] or "?"))
        armServerhoper()
    else
        autoCollect = false
        btnAuto.BackgroundColor3 = Color3.fromRGB(67, 0, 0)
        btnAuto.Text = "☠ Auto-Collect: OFF"
        status.Text = "idle"
        status.TextColor3 = Color3.new(1, 1, 1)
        log("auto-collect OFF")

        serverhoper.active = false
        saveState(false)
    end
end)

--==================== INITIALIZATION ====================
log(("script ready — %s layout (viewport %dx%d) — watcher lock active")
    :format(isMobile and "MOBILE" or "PC", vp.X, vp.Y))
