-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local prefix = "AdminPanel"
local folder = ReplicatedStorage:WaitForChild(prefix .. "Remotes")
local command = folder:WaitForChild("Command")
local movement = folder:WaitForChild("FlightMovement")

-- Everyone needs this controller so admins can grant flight to other players.
-- The server alone decides whether flight packets are accepted.
local flying, up, down = false, false, false
local elapsed = 0
local controls
if UserInputService.TouchEnabled or UserInputService.GamepadEnabled then
    task.spawn(function()
        local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
        if module then
            local ok, result = pcall(function() return require(module):GetControls() end)
            if ok then controls = result end
        end
    end)
end
local function altitudeAction(which, inputState)
    local pressed = inputState == Enum.UserInputState.Begin
    if pressed or inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
        if which == prefix .. "Up" then up = pressed else down = pressed end
    end
    return Enum.ContextActionResult.Sink
end
local function updateFlight()
    local new = player:GetAttribute(prefix .. "Flying") == true
    if new == flying then return end
    flying, up, down, elapsed = new, false, false, 0
    if flying then
        local priority = Enum.ContextActionPriority.High.Value + 10
        ContextActionService:BindActionAtPriority(prefix .. "Up", altitudeAction, true, priority,
            Enum.KeyCode.Space, Enum.KeyCode.ButtonR1)
        ContextActionService:BindActionAtPriority(prefix .. "Down", altitudeAction, true, priority,
            Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL1)
        ContextActionService:SetTitle(prefix .. "Up", "UP")
        ContextActionService:SetTitle(prefix .. "Down", "DOWN")
        ContextActionService:SetPosition(prefix .. "Up", UDim2.new(1, -85, 1, -175))
        ContextActionService:SetPosition(prefix .. "Down", UDim2.new(1, -165, 1, -175))
    else
        ContextActionService:UnbindAction(prefix .. "Up")
        ContextActionService:UnbindAction(prefix .. "Down")
    end
end
player:GetAttributeChangedSignal(prefix .. "Flying"):Connect(updateFlight)
updateFlight()
UserInputService.WindowFocusReleased:Connect(function() up, down = false, false end)
RunService.RenderStepped:Connect(function(dt)
    if not flying then return end
    elapsed += dt
    if elapsed < 1/15 then return end
    elapsed = 0
    local camera = workspace.CurrentCamera
    if not camera then return end
    local look = camera.CFrame.LookVector
    local forward = Vector3.new(look.X, 0, look.Z)
    if forward.Magnitude < 0.01 then
        local right = camera.CFrame.RightVector
        forward = Vector3.new(right.Z, 0, -right.X)
    end
    forward = forward.Magnitude > 0.01 and forward.Unit or Vector3.new(0, 0, -1)
    local right = forward:Cross(Vector3.yAxis)
    local direction, boost = Vector3.zero, false
    if not UserInputService:GetFocusedTextBox() then
        local function held(key) return UserInputService:IsKeyDown(key) and 1 or 0 end
        local x = held(Enum.KeyCode.D) - held(Enum.KeyCode.A)
        local z = held(Enum.KeyCode.W) - held(Enum.KeyCode.S)
        if controls and x == 0 and z == 0 then
            local v = controls:GetMoveVector()
            x, z = v.X, -v.Z
        end
        local y = (up and 1 or 0) - (down and 1 or 0)
        direction = right * x + forward * z + Vector3.yAxis * y
        if direction.Magnitude > 1 then direction = direction.Unit end
        boost = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
    end
    movement:FireServer(direction, forward, boost)
end)

-- Only authorized users receive the interface. This is UX, not security.
while player:GetAttribute(prefix .. "Authorized") == nil do
    player:GetAttributeChangedSignal(prefix .. "Authorized"):Wait()
end
if player:GetAttribute(prefix .. "Authorized") ~= true then return end

local C = {
    bg = Color3.fromRGB(17, 21, 30), surface = Color3.fromRGB(25, 31, 43),
    button = Color3.fromRGB(35, 43, 59), hover = Color3.fromRGB(49, 61, 82),
    line = Color3.fromRGB(56, 67, 85), text = Color3.fromRGB(236, 241, 250),
    muted = Color3.fromRGB(154, 169, 192), blue = Color3.fromRGB(76, 132, 255),
    active = Color3.fromRGB(33, 91, 74), green = Color3.fromRGB(122, 232, 181),
    danger = Color3.fromRGB(93, 39, 50), red = Color3.fromRGB(255, 155, 165),
}
local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function round(obj, n)
    make("UICorner", obj, {CornerRadius = UDim.new(0, n or 8)})
end
local function stroke(obj)
    make("UIStroke", obj, {Color = C.line, Thickness = 1, Transparency = 0.3})
end
local function label(parent, text, size, color)
    return make("TextLabel", parent, {BackgroundTransparency = 1, Text = text,
        Font = Enum.Font.Gotham, TextSize = size or 14, TextColor3 = color or C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})
end
local function button(parent, text, color)
    local b = make("TextButton", parent, {Text = text, Font = Enum.Font.GothamMedium,
        TextSize = 13, TextColor3 = C.text, BackgroundColor3 = color or C.button,
        AutoButtonColor = true, BorderSizePixel = 0})
    round(b, 7)
    return b
end
local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
    Name = prefix .. "Gui", ResetOnSpawn = false, DisplayOrder = 50,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local open = button(gui, "ADMIN  [F4]", C.blue)
open.AnchorPoint = Vector2.new(1, 0)
open.Position = UDim2.new(1, -14, 0, 12)
open.Size = UDim2.fromOffset(116, 38)
local panel = make("Frame", gui, {BackgroundColor3 = C.bg, BorderSizePixel = 0,
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.new(1, -20, 1, -88), Visible = false, ClipsDescendants = true})
round(panel, 12); stroke(panel)
make("UISizeConstraint", panel, {MaxSize = Vector2.new(760, 510)})
local header = make("Frame", panel, {BackgroundColor3 = C.surface, BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 62)})
local heading = label(header, "ADMIN PANEL", 19)
heading.Font = Enum.Font.GothamBold
heading.Position = UDim2.fromOffset(16, 9)
heading.Size = UDim2.new(1, -80, 0, 25)
local subtitle = label(header, "SERVER MODERATION  /  CONTROLS", 10, C.muted)
subtitle.Position = UDim2.fromOffset(17, 35)
subtitle.Size = UDim2.new(1, -80, 0, 17)
local close = button(header, "X")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -12, 0, 13)
close.Size = UDim2.fromOffset(36, 36)

local sidebar = make("Frame", panel, {BackgroundColor3 = C.surface, BorderSizePixel = 0,
    Position = UDim2.fromOffset(10, 72), Size = UDim2.new(0.38, -14, 1, -125)})
round(sidebar, 8)
local listTitle = label(sidebar, "PLAYERS", 12, C.muted)
listTitle.Font = Enum.Font.GothamBold
listTitle.Position = UDim2.fromOffset(9, 8)
listTitle.Size = UDim2.new(1, -18, 0, 20)
local search = make("TextBox", sidebar, {BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 0, 32),
    Text = "", PlaceholderText = "Search...", PlaceholderColor3 = C.muted,
    TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false})
round(search, 6)
local list = make("ScrollingFrame", sidebar, {BackgroundTransparency = 1, BorderSizePixel = 0,
    Position = UDim2.fromOffset(8, 74), Size = UDim2.new(1, -16, 1, -82),
    ScrollBarThickness = 3, ScrollBarImageColor3 = C.muted, CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y})
make("UIListLayout", list, {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder})
local main = make("Frame", panel, {BackgroundColor3 = C.surface, BorderSizePixel = 0,
    Position = UDim2.new(0.38, 2, 0, 72), Size = UDim2.new(0.62, -12, 1, -125)})
round(main, 8)
local selectedTitle = label(main, "TARGET", 10, C.muted)
selectedTitle.Position = UDim2.fromOffset(12, 9)
selectedTitle.Size = UDim2.new(1, -24, 0, 16)
local targetLabel = label(main, player.Name, 17)
targetLabel.Font = Enum.Font.GothamBold
targetLabel.Position = UDim2.fromOffset(12, 26)
targetLabel.Size = UDim2.new(1, -24, 0, 24)
local targetStatus = label(main, "", 11, C.muted)
targetStatus.Position = UDim2.fromOffset(12, 50)
targetStatus.Size = UDim2.new(1, -24, 0, 19)
local actionScroll = make("ScrollingFrame", main, {BackgroundTransparency = 1,
    BorderSizePixel = 0, Position = UDim2.fromOffset(10, 76),
    Size = UDim2.new(1, -20, 1, -86), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.muted, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y})
make("UIGridLayout", actionScroll, {CellSize = UDim2.new(0.5, -5, 0, 42),
    CellPadding = UDim2.fromOffset(6, 7), SortOrder = Enum.SortOrder.LayoutOrder})
local footer = label(panel, "Ready. Select a player and an action.", 12, C.muted)
footer.Position = UDim2.new(0, 12, 1, -45)
footer.Size = UDim2.new(1, -24, 0, 36)
local flightHint = label(gui, "FLIGHT  |  WASD / Space / Ctrl / Shift", 12)
flightHint.AnchorPoint = Vector2.new(0.5, 0)
flightHint.Position = UDim2.new(0.5, 0, 0, 57)
flightHint.Size = UDim2.new(1, -20, 0, 28)
flightHint.TextXAlignment = Enum.TextXAlignment.Center
flightHint.BackgroundTransparency = 0.15
flightHint.BackgroundColor3 = C.bg
flightHint.Visible = flying
make("UISizeConstraint", flightHint, {MaxSize = Vector2.new(355, 28)})
round(flightHint, 6)
player:GetAttributeChangedSignal(prefix .. "Flying"):Connect(function()
    flightHint.Visible = player:GetAttribute(prefix .. "Flying") == true
end)
if UserInputService.TouchEnabled then flightHint.Text = "FLIGHT  |  Joystick / UP / DOWN" end

local selected = player
local connections = {}
local actionButtons, playerButtons = {}, {}
local pending, pendingGeneration = nil, 0
local function status(ok, message)
    footer.Text = message
    footer.TextColor3 = ok and C.green or C.red
end
local definitions = {
    {"Fly", "Fly", "Flying", "Stop fly"},
    {"Vanish", "Vanish", "Vanished", "Unvanish"},
    {"Freeze", "Freeze", "Frozen", "Unfreeze"},
    {"Shield", "Shield", "Shielded", "Unshield"},
    {"Heal", "Heal"}, {"Respawn", "Respawn"},
    {"Bring", "Bring"}, {"Goto", "Go to"},
    {"Reset", "Clear effects"}, {"Kill", "Kill"}, {"Kick", "Kick"},
}
local function refreshTarget()
    local active = {}
    targetLabel.Text = selected.DisplayName
    for _, def in ipairs(definitions) do
        local b = actionButtons[def[1]]
        if b then
            local on = def[3] and selected:GetAttribute(prefix .. def[3]) == true
            local danger = def[1] == "Kick" or def[1] == "Kill"
            b.Text = on and def[4] or def[2]
            b.BackgroundColor3 = on and C.active or (danger and C.danger or C.button)
            b.TextColor3 = on and C.green or (danger and C.red or C.text)
            if on then table.insert(active, def[3]) end
            if pending and pending.action == def[1] and pending.userId == selected.UserId then
                b.Text = "Confirm " .. def[2]
            end
        end
    end
    targetStatus.Text = #active > 0 and table.concat(active, " / ") or "@" .. selected.Name
    for p, b in pairs(playerButtons) do
        b.BackgroundColor3 = p == selected and C.blue or C.button
    end
end
local function clearPending()
    pendingGeneration += 1
    pending = nil
end
for index, def in ipairs(definitions) do
    local action, title = def[1], def[2]
    local b = button(actionScroll, title)
    b.LayoutOrder = index
    actionButtons[action] = b
    b.Activated:Connect(function()
        if selected.Parent ~= Players then status(false, "Select an online player."); return end
        if action == "Kick" or action == "Kill" then
            if not pending or pending.action ~= action or pending.userId ~= selected.UserId
                or os.clock() > pending.expires then
                clearPending()
                pending = {action = action, userId = selected.UserId, expires = os.clock() + 5}
                local gen = pendingGeneration
                status(false, "Click again within 5s to confirm " .. title .. ".")
                refreshTarget()
                task.delay(5, function()
                    if gen == pendingGeneration then
                        clearPending(); refreshTarget()
                        status(true, "Confirmation expired.")
                    end
                end)
                return
            end
        end
        clearPending(); refreshTarget()
        command:FireServer(action, selected.UserId)
    end)
end
local function choose(p)
    selected = p
    clearPending()
    for _, c in ipairs(connections) do c:Disconnect() end
    table.clear(connections)
    for _, name in ipairs({"Flying", "Vanished", "Frozen", "Shielded"}) do
        table.insert(connections, p:GetAttributeChangedSignal(prefix .. name):Connect(refreshTarget))
    end
    refreshTarget()
end
local function refreshPlayers(exclude)
    for _, b in pairs(playerButtons) do b:Destroy() end
    table.clear(playerButtons)
    local all = Players:GetPlayers()
    table.sort(all, function(a, b)
        if a == b then return false end
        if a == player then return true end
        if b == player then return false end
        return string.lower(a.Name) < string.lower(b.Name)
    end)
    local q = string.lower(search.Text)
    local count = 0
    for _, p in ipairs(all) do
        if p ~= exclude and (q == "" or string.find(string.lower(p.Name), q, 1, true)
            or string.find(string.lower(p.DisplayName), q, 1, true)) then
            count += 1
            local text = p == player and p.Name .. " (you)" or p.Name
            local b = button(list, text)
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.Size = UDim2.new(1, -4, 0, 35)
            b.LayoutOrder = count
            playerButtons[p] = b
            b.Activated:Connect(function() choose(p) end)
        end
    end
    listTitle.Text = "PLAYERS (" .. count .. ")"
    refreshTarget()
end
search:GetPropertyChangedSignal("Text"):Connect(function() refreshPlayers() end)
Players.PlayerAdded:Connect(function() refreshPlayers() end)
Players.PlayerRemoving:Connect(function(p)
    if selected == p then choose(player) end
    refreshPlayers(p)
end)
command.OnClientEvent:Connect(function(ok, msg)
    if typeof(ok) == "boolean" and typeof(msg) == "string" then status(ok, msg) end
end)
local function toggle()
    panel.Visible = not panel.Visible
    if not panel.Visible then clearPending(); refreshTarget() end
end
open.Activated:Connect(toggle)
close.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input, processed)
    if not processed and not UserInputService:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode.F4 then toggle() end
end)
choose(player)
refreshPlayers()
