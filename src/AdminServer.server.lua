-- Install as a Script in ServerScriptService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ADMIN_USER_IDS = {
    -- [123456789] = true, -- Replace with your numeric Roblox user ID.
}
local ALLOW_PERSONAL_GAME_OWNER = true
local PROTECT_OTHER_ADMINS = true
local FLY_SPEED, BOOST_SPEED = 55, 100
local PREFIX = "AdminPanel"

local function isAdmin(player)
    return ADMIN_USER_IDS[player.UserId] == true
        or (ALLOW_PERSONAL_GAME_OWNER and game.CreatorType == Enum.CreatorType.User
            and player.UserId == game.CreatorId)
end

local folder = Instance.new("Folder")
folder.Name = PREFIX .. "Remotes"
local command = Instance.new("RemoteEvent")
command.Name = "Command"
command.Parent = folder
local movement = Instance.new("RemoteEvent")
movement.Name = "FlightMovement"
movement.Parent = folder

local states, lastCommand = {}, {}
local function state(p)
    if not states[p] then states[p] = {} end
    return states[p]
end
local function flag(p, name, value)
    p:SetAttribute(PREFIX .. name, value)
end
local function characterParts(p)
    local c = p.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    if not c or not h or not r or h.Health <= 0 then
        error("Target must have a living character.", 0)
    end
    return c, h, r
end
local function reply(p, ok, message)
    if p.Parent == Players then command:FireClient(p, ok, message) end
end
local function restoreProperty(obj, prop, value)
    if obj and obj.Parent then
        pcall(function() obj[prop] = value end)
    end
end

local function stopFlight(p)
    local s = state(p)
    local f = s.flight
    s.flight = nil
    flag(p, "Flying", false)
    if not f then return end
    for _, obj in ipairs(f.instances) do obj:Destroy() end
    restoreProperty(f.humanoid, "PlatformStand", f.platformStand)
    restoreProperty(f.humanoid, "AutoRotate", f.autoRotate)
    if f.root.Parent then
        f.root.AssemblyLinearVelocity = Vector3.zero
        f.root.AssemblyAngularVelocity = Vector3.zero
        if f.ownershipChanged then
            pcall(function()
                if f.wasAutomatic then f.root:SetNetworkOwnershipAuto()
                elseif not f.previousOwner or f.previousOwner.Parent == Players then
                    f.root:SetNetworkOwner(f.previousOwner)
                else f.root:SetNetworkOwnershipAuto() end
            end)
        end
    end
end
local function startFlight(p)
    local s = state(p)
    local c, h, r = characterParts(p)
    if s.freeze or r.Anchored then error("Unfreeze the target before flying.", 0) end
    if h.SeatPart then error("Leave the seat before flying.", 0) end
    local attachment = Instance.new("Attachment")
    attachment.Name = PREFIX .. "FlightAttachment"
    attachment.Parent = r
    local velocity = Instance.new("LinearVelocity")
    velocity.Name = PREFIX .. "FlightVelocity"
    velocity.Attachment0 = attachment
    velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
    velocity.MaxForce = math.huge
    velocity.VectorVelocity = Vector3.zero
    velocity.Parent = r
    local orientation = Instance.new("AlignOrientation")
    orientation.Name = PREFIX .. "FlightOrientation"
    orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
    orientation.Attachment0 = attachment
    orientation.MaxTorque = math.huge
    orientation.Responsiveness = 25
    orientation.CFrame = r.CFrame.Rotation
    orientation.Parent = r
    local f = {
        character = c, humanoid = h, root = r, velocity = velocity,
        orientation = orientation, instances = {velocity, orientation, attachment},
        platformStand = h.PlatformStand, autoRotate = h.AutoRotate,
        lastInput = os.clock(), lastPacket = -math.huge,
    }
    s.flight = f
    pcall(function()
        if r:CanSetNetworkOwnership() then
            f.wasAutomatic = r:GetNetworkOwnershipAuto()
            f.previousOwner = r:GetNetworkOwner()
            r:SetNetworkOwner(nil)
            f.ownershipChanged = true
        end
    end)
    h.PlatformStand = true
    h.AutoRotate = false
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
    flag(p, "Flying", true)
end

local function unvanish(p)
    local s = state(p)
    local v = s.vanish
    s.vanish = nil
    flag(p, "Vanished", false)
    if not v then return end
    if v.connection then v.connection:Disconnect() end
    for obj, props in pairs(v.saved) do
        for prop, value in pairs(props) do restoreProperty(obj, prop, value) end
    end
end
local function vanish(p)
    local c = characterParts(p)
    local v = {saved = {}}
    state(p).vanish = v
    local function change(obj, prop, value)
        v.saved[obj] = v.saved[obj] or {}
        if v.saved[obj][prop] == nil then v.saved[obj][prop] = obj[prop] end
        obj[prop] = value
    end
    local function hide(obj)
        if obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture") then
            change(obj, "Transparency", 1)
        elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
            or obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") or obj:IsA("Highlight")
            or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles")
            or obj:IsA("Light") then
            change(obj, "Enabled", false)
        elseif obj:IsA("ForceField") then
            change(obj, "Visible", false)
        elseif obj:IsA("Humanoid") then
            change(obj, "DisplayDistanceType", Enum.HumanoidDisplayDistanceType.None)
        end
    end
    v.connection = c.DescendantAdded:Connect(hide)
    for _, obj in ipairs(c:GetDescendants()) do hide(obj) end
    flag(p, "Vanished", true)
end
local function unfreeze(p)
    local s = state(p)
    local f = s.freeze
    s.freeze = nil
    flag(p, "Frozen", false)
    if f then restoreProperty(f.root, "Anchored", f.anchored) end
end
local function freeze(p)
    local _, _, r = characterParts(p)
    stopFlight(p)
    state(p).freeze = {root = r, anchored = r.Anchored}
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
    r.Anchored = true
    flag(p, "Frozen", true)
end
local function unshield(p)
    local s = state(p)
    if s.shield then s.shield:Destroy(); s.shield = nil end
    flag(p, "Shielded", false)
end
local function shield(p)
    local c = characterParts(p)
    local ff = Instance.new("ForceField")
    ff.Name = PREFIX .. "Shield"
    ff.Visible = false
    ff.Parent = c
    state(p).shield = ff
    flag(p, "Shielded", true)
end
local function reset(p)
    stopFlight(p); unvanish(p); unfreeze(p); unshield(p)
end

local function teleport(p, destination)
    local c, _, r = characterParts(p)
    local _, _, targetRoot = characterParts(destination)
    c:PivotTo(targetRoot.CFrame * CFrame.new(3, 0, 0))
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
end

local actions = {}
actions.Fly = function(_, target)
    if state(target).flight then stopFlight(target); return "Flight disabled" end
    startFlight(target); return "Flight enabled"
end
actions.Vanish = function(_, target)
    if state(target).vanish then unvanish(target); return "Visible again" end
    vanish(target); return "Vanished"
end
actions.Freeze = function(_, target)
    if state(target).freeze then unfreeze(target); return "Unfrozen" end
    freeze(target); return "Frozen"
end
actions.Shield = function(_, target)
    if state(target).shield then unshield(target); return "Shield disabled" end
    shield(target); return "Shield enabled"
end
actions.Heal = function(_, target)
    local _, h = characterParts(target)
    h.Health = h.MaxHealth
    return "Healed"
end
actions.Kill = function(_, target)
    local _, h = characterParts(target)
    h.Health = 0
    return "Killed"
end
actions.Respawn = function(_, target)
    if state(target).respawning then error("Already respawning.", 0) end
    state(target).respawning = true
    reset(target)
    local ok, err = pcall(function() target:LoadCharacterAsync() end)
    if states[target] then states[target].respawning = nil end
    if not ok then error(err, 0) end
    return "Respawned"
end
actions.Bring = function(admin, target)
    if admin == target then error("Select another player.", 0) end
    teleport(target, admin); return "Brought to you"
end
actions.Goto = function(admin, target)
    if admin == target then error("Select another player.", 0) end
    teleport(admin, target); return "Teleported to player"
end
actions.Reset = function(_, target)
    reset(target); return "Admin effects cleared"
end
actions.Kick = function(admin, target)
    if target == admin then error("You cannot kick yourself from this panel.", 0) end
    if PROTECT_OTHER_ADMINS and isAdmin(target) then
        error("Other administrators are protected from kicks.", 0)
    end
    target:Kick("Removed from this server by an administrator.")
    return "Kicked"
end

command.OnServerEvent:Connect(function(admin, action, targetId)
    -- Never trust client visibility, attributes, or user-provided permissions.
    if not isAdmin(admin) then return end
    local now = os.clock()
    if now - (lastCommand[admin] or -math.huge) < 0.2 then return end
    lastCommand[admin] = now
    if typeof(action) ~= "string" or not actions[action]
        or typeof(targetId) ~= "number" or targetId % 1 ~= 0 then
        reply(admin, false, "Invalid request."); return
    end
    local target = Players:GetPlayerByUserId(targetId)
    if not target then reply(admin, false, "Player is no longer in this server."); return end
    local targetName = target.Name
    local ok, message = pcall(actions[action], admin, target)
    if ok then
        print(string.format("[AdminPanel] %s (%d) -> %s -> %s (%d)",
            admin.Name, admin.UserId, action, targetName, targetId))
        reply(admin, true, message .. ": " .. targetName)
    else
        -- Avoid exposing internal exceptions or server paths to clients.
        local msg = tostring(message)
        local publicErrors = {
            ["Target must have a living character."] = true,
            ["Unfreeze the target before flying."] = true,
            ["Leave the seat before flying."] = true,
            ["Already respawning."] = true,
            ["Select another player."] = true,
            ["You cannot kick yourself from this panel."] = true,
            ["Other administrators are protected from kicks."] = true,
        }
        if not publicErrors[msg] then warn("[AdminPanel] " .. msg) end
        reply(admin, false, publicErrors[msg] and msg or "Command failed. See server output.")
    end
end)

local function finiteVector(v)
    return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z
        and math.abs(v.X) <= 2 and math.abs(v.Y) <= 2 and math.abs(v.Z) <= 2
end
movement.OnServerEvent:Connect(function(p, direction, facing, boost)
    -- A player can only move their own server-authorized flight controller.
    local s = states[p]
    local f = s and s.flight
    if not f or p.Character ~= f.character or f.humanoid.Health <= 0 then return end
    local now = os.clock()
    if now - f.lastPacket < 0.035 then return end
    f.lastPacket = now
    if not finiteVector(direction) or not finiteVector(facing) or typeof(boost) ~= "boolean" then return end
    if direction.Magnitude > 1 then direction = direction.Unit end
    f.velocity.VectorVelocity = direction * (boost and BOOST_SPEED or FLY_SPEED)
    local flat = Vector3.new(facing.X, 0, facing.Z)
    if flat.Magnitude > 0.01 then f.orientation.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit) end
    f.lastInput = now
end)
RunService.Heartbeat:Connect(function()
    local now = os.clock()
    for p, s in pairs(states) do
        local f = s.flight
        if f then
            if p.Character ~= f.character or not f.root.Parent or f.humanoid.Health <= 0
                or f.root.Anchored or f.humanoid.SeatPart then
                stopFlight(p)
            elseif now - f.lastInput > 0.45 then
                f.velocity.VectorVelocity = Vector3.zero
            end
        end
    end
end)
local function setup(p)
    if states[p] then return end
    state(p)
    reset(p)
    flag(p, "Authorized", isAdmin(p))
    local function onCharacter(c)
        reset(p)
        task.spawn(function()
            local h = c:WaitForChild("Humanoid", 10)
            if h and p.Character == c then
                h.Died:Once(function()
                    if p.Character == c then reset(p) end
                end)
            end
        end)
    end
    p.CharacterAdded:Connect(onCharacter)
    p.CharacterRemoving:Connect(function(c)
        if p.Character == c then reset(p) end
    end)
    if p.Character then onCharacter(p.Character) end
end
Players.PlayerAdded:Connect(setup)
Players.PlayerRemoving:Connect(function(p)
    reset(p)
    states[p], lastCommand[p] = nil, nil
end)
for _, p in ipairs(Players:GetPlayers()) do setup(p) end
-- Publish remotes only after handlers are installed.
folder.Parent = ReplicatedStorage
