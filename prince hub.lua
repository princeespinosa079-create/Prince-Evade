task.spawn(function()
    if not game:IsLoaded() then game.Loaded:Wait() end
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local WS = game:GetService("Workspace")
    local Run = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local CoreGui = game:GetService("CoreGui")
    local Lighting = game:GetService("Lighting")
    local LP = Players.LocalPlayer
    if not LP.Character then LP.CharacterAdded:Wait() end

    local LOGO_ID = "rbxassetid://73290556702979"
    local FALLBACK_LOGO = "rbxassetid://136252055558309"

    local function getGuiParent()
        local ok, res = pcall(gethui)
        if ok and res then return res end
        return CoreGui
    end

    local function new(class, props, parent)
        local inst = Instance.new(class)
        if props then
            for k, v in pairs(props) do inst[k] = v end
        end
        if parent then inst.Parent = parent end
        return inst
    end

    local state = {
        Collect = false,
        Avoid = false,
        HangMode = "Stand",
        OrbitRadius = 68,
        EspStars = false,
        FixLag = false,
        SafeStreak = false,
        AutoPlay = false,
        InstantRespawn = false,
        AntiBan = false,
        AntiAfk = true,
        Collected = 0,
        LastRespawn = 0,
    }

    local function getGameFolder() return WS:FindFirstChild("Game") end
    local function getEffectsFolder()
        local g = getGameFolder()
        return (g and g:FindFirstChild("Effects")) or WS:FindFirstChild("Effects")
    end
    local function getPlayersFolder()
        local g = getGameFolder()
        return (g and g:FindFirstChild("Players")) or WS:FindFirstChild("Players")
    end
    local function getMapFolder()
        local g = getGameFolder()
        return (g and g:FindFirstChild("Map")) or WS:FindFirstChild("Map")
    end
    local function localRoot()
        local c = LP.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end
    local function isAI(child)
        if child:GetAttribute("AI") == true then return true end
        if Players:FindFirstChild(child.Name) then return false end
        return true
    end
    local function ticketPos(child)
        local hrp = child:FindFirstChild("HumanoidRootPart")
        if hrp then return hrp.Position end
        local ok, piv = pcall(function() return child:GetPivot() end)
        if ok then return piv.Position end
        return nil
    end
    local function ticketTouchPart(child)
        local hrp = child:FindFirstChild("HumanoidRootPart")
        if hrp and hrp:IsA("BasePart") then return hrp end
        return child:FindFirstChildWhichIsA("BasePart", true)
    end
    local function isTicket(child)
        local hrp = child:FindFirstChild("HumanoidRootPart")
        local name = string.lower(child.Name)
        return hrp ~= nil or name:find("visual") or name:find("ticket") or name:find("ginger") or name:find("star")
    end
    local function getTicketsList()
        local list = {}
        local effects = getEffectsFolder()
        local tickets = effects and effects:FindFirstChild("Tickets")
        if not tickets then return list end
        for _, child in ipairs(tickets:GetChildren()) do
            if isTicket(child) then table.insert(list, child) end
        end
        return list
    end

    local skyCF, skyCFMap, mapCenter, currentTicket
    local orbitAngle = 0

    local function refreshSky()
        local map = getMapFolder()
        if not map then
            skyCF = CFrame.new(0, 600, 0)
            mapCenter = Vector3.new(0, 100, 0)
            return
        end
        if skyCFMap == map and skyCF then return end
        local ok, cf = pcall(function() return map:GetBoundingBox() end)
        if ok and cf then
            mapCenter = cf.Position
            skyCF = CFrame.new(cf.Position + Vector3.new(0, 500, 0))
            skyCFMap = map
        else
            skyCF = CFrame.new(0, 600, 0)
            mapCenter = Vector3.new(0, 100, 0)
        end
    end

    local function goSky(root)
        refreshSky()
        if not skyCF then return end
        if (root.Position - skyCF.Position).Magnitude > 5 then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = skyCF
        end
    end

    local function goHang(root)
        refreshSky()
        if state.HangMode == "Orbit" and mapCenter then
            orbitAngle = orbitAngle + 0.07
            local r = state.OrbitRadius or 68
            local pos = mapCenter + Vector3.new(math.cos(orbitAngle) * r, 450, math.sin(orbitAngle) * r)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            if (root.Position - pos).Magnitude > 2 then
                root.CFrame = CFrame.new(pos)
            end
        else
            goSky(root)
        end
    end

    local function goTicket(root, ticket)
        local pos = ticketPos(ticket)
        if not pos then return false end
        local target = pos + Vector3.new(0, 1, 0)
        if (root.Position - target).Magnitude > 2.5 then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = CFrame.new(target)
        end
        local touchPart = ticketTouchPart(ticket)
        if touchPart and firetouchinterest then
            pcall(function()
                firetouchinterest(root, touchPart, 0)
                firetouchinterest(root, touchPart, 1)
            end)
        end
        return true
    end

    local function movementTick()
        local root = localRoot()
        if not root then return end
        if currentTicket and not currentTicket.Parent then
            state.Collected = state.Collected + 1
            currentTicket = nil
        end
        if state.Avoid then
            if state.Collect then
                if not currentTicket or not currentTicket.Parent then
                    local list = getTicketsList()
                    currentTicket = list[1]
                end
                if currentTicket then
                    goTicket(root, currentTicket)
                    return
                end
                goHang(root)
                return
            else
                currentTicket = nil
                goHang(root)
                return
            end
        end
        if state.Collect then
            if not currentTicket or not currentTicket.Parent then
                local list = getTicketsList()
                currentTicket = list[1]
            end
            if currentTicket then
                goTicket(root, currentTicket)
            end
        end
    end

    local movementRunning = false
    local function startMovement()
        if movementRunning then return end
        movementRunning = true
        task.spawn(function()
            while state.Collect or state.Avoid do
                pcall(movementTick)
                task.wait(0.08)
            end
            currentTicket = nil
            movementRunning = false
        end)
    end

    local function teleportSky()
        local root = localRoot()
        if not root then return end
        goSky(root)
    end

    local charSvc
    pcall(function()
        charSvc = require(RS.Services.Asset.CharacterService)
    end)

    local function findRemote(path)
        local current = RS
        for part in string.gmatch(path, "[^%.]+") do
            if not current then return nil end
            current = current:FindFirstChild(part)
        end
        return current
    end

    local function fireAnyRespawnRemote()
        local fired = false
        local seen = {}
        for _, d in ipairs(RS:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                local n = string.lower(d.Name)
                if (n:find("changeplayermode") or n == "respawn" or n:find("forcerespawn") or n == "revive")
                    and not seen[d] then
                    seen[d] = true
                    pcall(function()
                        if d:IsA("RemoteEvent") then
                            d:FireServer(true)
                        else
                            d:InvokeServer(true)
                        end
                        fired = true
                    end)
                end
            end
        end
        return fired
    end

    local function getLocalTag()
        local c = LP.Character
        if c then
            local tag = c:GetAttribute("Tag")
            if typeof(tag) == "number" then return tag end
        end
        if charSvc and charSvc.GetLocalCharacter then
            local lc = charSvc:GetLocalCharacter()
            if lc and lc.DataRegistry then
                local t = lc.DataRegistry:Get("Tag")
                if typeof(t) == "number" then return t end
            end
        end
        return nil
    end

    local function isLocalDowned()
        local c = LP.Character
        if c then
            if c:GetAttribute("Downed") == true then return true end
            local hum = c:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then return true end
            local hrp = c:FindFirstChild("HumanoidRootPart")
            if hrp and hrp.Size == Vector3.new(2, 2.55, 2) then return true end
        end
        if charSvc and charSvc.GetLocalCharacter then
            local lc = charSvc:GetLocalCharacter()
            if lc and lc.DataRegistry then
                local st = lc.DataRegistry:Get("State")
                if st == "Downed" or lc.DataRegistry:Get("Downed") == true then return true end
            end
        end
        local plrsFolder = getPlayersFolder()
        if plrsFolder then
            local myModel = plrsFolder:FindFirstChild(LP.Name)
            if myModel then
                if myModel:GetAttribute("Downed") == true then return true end
                local hrp = myModel:FindFirstChild("HumanoidRootPart")
                if hrp and hrp.Size == Vector3.new(2, 2.55, 2) then return true end
            end
        end
        return false
    end

    local function doInstantRespawn(force)
        local now = tick()
        if not force and (now - state.LastRespawn) < 0.35 then return false end
        state.LastRespawn = now

        local fired = false
        local modeRemote = findRemote("Events.Player.ChangePlayerMode")
        if modeRemote and (modeRemote:IsA("RemoteEvent") or modeRemote:IsA("RemoteFunction")) then
            pcall(function()
                if modeRemote:IsA("RemoteEvent") then modeRemote:FireServer(true)
                else modeRemote:InvokeServer(true) end
                fired = true
            end)
        end
        local legacyMode = findRemote("Events.Character.ChangePlayerMode")
        if legacyMode and legacyMode:IsA("RemoteEvent") then
            pcall(function()
                legacyMode:FireServer(true)
                fired = true
            end)
        end
        if not fired then
            fired = fireAnyRespawnRemote()
        end

        local tag = getLocalTag()
        if tag then
            local interact = findRemote("Events.Interact")
            if interact and interact:IsA("RemoteEvent") then
                pcall(function() interact:FireServer("Revive", tag, true) end)
                task.delay(0.06, function()
                    pcall(function() interact:FireServer("Revive", tag, false) end)
                end)
                fired = true
            end
        end

        local charRevive = findRemote("Events.Character.Revive")
        if charRevive and charRevive:IsA("RemoteEvent") then
            pcall(function() charRevive:FireServer(tag or 0); fired = true end)
        end

        return fired
    end

    local function hookCharacter(char)
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.Died:Connect(function()
                if state.InstantRespawn then
                    pcall(doInstantRespawn, true)
                end
            end)
            hum:GetPropertyChangedSignal("Health"):Connect(function()
                if state.InstantRespawn and hum.Health <= 0 then
                    pcall(doInstantRespawn, false)
                end
            end)
        end
        char.ChildAdded:Connect(function(c)
            if c.Name == "HumanoidRootPart" then
                c:GetPropertyChangedSignal("Size"):Connect(function()
                    if state.InstantRespawn and c.Size == Vector3.new(2, 2.55, 2) then
                        pcall(doInstantRespawn, false)
                    end
                end)
            end
        end)
    end

    if LP.Character then hookCharacter(LP.Character) end
    LP.CharacterAdded:Connect(function(c)
        hookCharacter(c)
        if state.InstantRespawn then
            task.wait(0.2)
            if isLocalDowned() then pcall(doInstantRespawn, true) end
        end
    end)

    local hookmetamethodFn = rawget(_G, "hookmetamethod")
    local hookfunctionFn = rawget(_G, "hookfunction") or rawget(_G, "replaceclosure")
    local newcclosureFn = rawget(_G, "newcclosure")
    local getnamecallFn = rawget(_G, "getnamecallmethod")
    local getgcFn = rawget(_G, "getgc")
    local getscriptsFn = rawget(_G, "getscripts") or rawget(_G, "getloadedmodules")
    local getinfoFn = rawget(_G, "getinfo") or (debug and debug.getinfo)
    local restoreFn = rawget(_G, "restorefunction")

    local function wrapAnti(f)
        if type(newcclosureFn) == "function" then
            local ok, w = pcall(newcclosureFn, f)
            if ok then return w end
        end
        return f
    end

    local antiNothing = wrapAnti(function() end)
    local antiOldNamecall, antiOrigKick, antiOrigShutdown, antiOrigTeleport
    local antiConnections = {}
    local antiSweepRunning = false

    local acScriptNames = {
        "anti","anticheat","anti_cheat","anti-cheat","detector","detect","check",
        "verify","watchdog","sentinel","sourceguard","client_check","clientcheck",
        "handler","validator","guard","sanity","integrity",
    }

    local function looksAC(name)
        local n = string.lower(tostring(name or ""))
        for _, p in ipairs(acScriptNames) do
            if string.find(n, p, 1, true) then return true end
        end
        return false
    end

    local function nukeScript(s)
        if not s or not s.Parent then return end
        pcall(function() s.Disabled = true end)
        pcall(function() s:Destroy() end)
    end

    local function sweepAC()
        local roots = {
            LP and LP:FindFirstChild("PlayerScripts"),
            game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"),
            game:GetService("ReplicatedFirst"),
            ReplicatedStorage,
        }
        for _, r in ipairs(roots) do
            if r then
                for _, d in ipairs(r:GetDescendants()) do
                    if (d:IsA("LocalScript") or d:IsA("ModuleScript")) and looksAC(d.Name) then
                        nukeScript(d)
                    end
                end
            end
        end
    end

    local function wipeKickGui(container)
        if not container then return end
        for _, g in ipairs(container:GetChildren()) do
            local n = string.lower(g.Name)
            if n:find("kick") or n:find("ban") or n:find("error") or n:find("prompt") then
                if g:IsA("ScreenGui") or g:IsA("GuiBase2d") or g:IsA("Folder") then
                    task.spawn(function()
                        local text = ""
                        for _, c in ipairs(g:GetDescendants()) do
                            if c:IsA("TextLabel") or c:IsA("TextButton") then
                                text = text .. " " .. string.lower(c.Text or "")
                            end
                        end
                        if text:find("kick") or text:find("ban") or text:find("exploit")
                        or text:find("cheat") or text:find("detect") then
                            pcall(function() g:Destroy() end)
                        end
                    end)
                end
            end
        end
    end

    local function startAntiBan()
        if state.AntiBan then return end
        state.AntiBan = true

        if type(hookmetamethodFn) == "function" then
            pcall(function()
                antiOldNamecall = hookmetamethodFn(game, "__namecall", wrapAnti(function(self, ...)
                    local m = getnamecallFn and getnamecallFn() or ""
                    if m == "Kick" and typeof(self) == "Instance" then return end
                    if m == "Shutdown" and self == game then return end
                    return antiOldNamecall(self, ...)
                end))
            end)
        end

        if type(hookfunctionFn) == "function" then
            pcall(function()
                antiOrigShutdown = game.Shutdown
                hookfunctionFn(game.Shutdown, antiNothing)
            end)
            if LP then
                pcall(function()
                    antiOrigKick = LP.Kick
                    hookfunctionFn(LP.Kick, antiNothing)
                end)
            end
            pcall(function()
                local svc = game:GetService("TeleportService")
                antiOrigTeleport = svc.Teleport
                hookfunctionFn(svc.Teleport, antiNothing)
            end)
        end

        sweepAC()
        pcall(function()
            wipeKickGui(CoreGui)
            wipeKickGui(LP and LP:FindFirstChild("PlayerGui"))
            local c1 = CoreGui.DescendantAdded:Connect(function()
                task.wait(0.05)
                wipeKickGui(CoreGui)
            end)
            table.insert(antiConnections, c1)
        end)
        if not antiSweepRunning then
            antiSweepRunning = true
            task.spawn(function()
                while state.AntiBan do
                    task.wait(math.random(40, 80) / 10)
                    pcall(sweepAC)
                end
                antiSweepRunning = false
            end)
        end
    end

    local function stopAntiBan()
        if not state.AntiBan then return end
        state.AntiBan = false
        for _, c in ipairs(antiConnections) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(antiConnections)
        if type(restoreFn) == "function" then
            pcall(function()
                if antiOrigKick and LP and LP.Kick then restoreFn(LP.Kick) end
                if antiOrigShutdown and game.Shutdown then restoreFn(game.Shutdown) end
            end)
        end
    end

    local function fixLagOnce()
        pcall(function()
            for _, d in ipairs(WS:GetDescendants()) do
                if d:IsA("ParticleEmitter") or d:IsA("Smoke") or d:IsA("Fire")
                    or d:IsA("Sparkles") or d:IsA("Trail") or d:IsA("Beam") then
                    d.Enabled = false
                end
            end
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
        end)
    end

    local function tryAutoPlay()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible then
                local t = (d.Text or ""):lower()
                if t:find("play") or t:find("join") or t:find("ready") or t:find("queue") or t:find("start") then
                    pcall(function() d:Activate() end)
                    if firesignal then pcall(firesignal, d.MouseButton1Click) end
                    return
                end
            end
        end
    end

    local downedSince, lastHop = nil, 0
    local function runSafeStreak()
        if not state.SafeStreak then downedSince = nil; return end
        if not isLocalDowned() then downedSince = nil; return end
        if not downedSince then downedSince = tick() end
        doInstantRespawn(false)
        if tick() - downedSince > 2.5 and tick() - lastHop > 8 then
            lastHop = tick()
            downedSince = nil
            pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId, LP) end)
        end
    end

    local espCache = {}
    local function clearESP()
        for k, g in pairs(espCache) do
            pcall(function() g:Destroy() end)
            espCache[k] = nil
        end
    end

    local function updateESP()
        if not state.EspStars then
            if next(espCache) then clearESP() end
            return
        end
        local list = getTicketsList()
        local seen = {}
        local root = localRoot()
        for _, t in ipairs(list) do
            seen[t] = true
            local part = ticketTouchPart(t)
            if part then
                local bb = espCache[t]
                if not bb or not bb.Parent then
                    bb = new("BillboardGui", {
                        Size = UDim2.new(0, 100, 0, 22),
                        AlwaysOnTop = true,
                        StudsOffset = Vector3.new(0, 3, 0),
                    }, part)
                    new("TextLabel", {
                        Name = "Label",
                        Size = UDim2.new(1, 0, 1, 0),
                        BackgroundTransparency = 1,
                        Font = Enum.Font.GothamBold,
                        TextScaled = true,
                        TextColor3 = Color3.fromRGB(255, 230, 80),
                        TextStrokeTransparency = 0,
                        Text = "[STAR]",
                    }, bb)
                    espCache[t] = bb
                end
                local d = root and math.floor((root.Position - part.Position).Magnitude) or 0
                local l = bb:FindFirstChild("Label")
                if l then l.Text = "[STAR] " .. t.Name .. " [" .. d .. "m]" end
            end
        end
        for k, bb in pairs(espCache) do
            if not seen[k] or not k.Parent then
                pcall(function() bb:Destroy() end)
                espCache[k] = nil
            end
        end
    end

    task.spawn(function()
        while task.wait(0.1) do
            if state.InstantRespawn and isLocalDowned() then
                pcall(doInstantRespawn, false)
            end
            pcall(runSafeStreak)
        end
    end)
    task.spawn(function()
        while task.wait(1.2) do
            if state.FixLag then pcall(fixLagOnce) end
        end
    end)
    task.spawn(function()
        while task.wait(1.5) do
            if state.AutoPlay then pcall(tryAutoPlay) end
        end
    end)
    Run.RenderStepped:Connect(function() pcall(updateESP) end)

    local VirtualUser = game:GetService("VirtualUser")
    LP.Idled:Connect(function()
        if not state.AntiAfk then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)

    local parent = getGuiParent()
    for _, name in ipairs({ "Forest_GlassGui", "PrinceHubUI" }) do
        local old = parent:FindFirstChild(name)
        if old then old:Destroy() end
    end

    local gui = new("ScreenGui", {
        Name = "Forest_GlassGui",
        ResetOnSpawn = false,
        DisplayOrder = 999999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    }, parent)

    local openBtn = new("ImageButton", {
        Name = "OpenBtn",
        Size = UDim2.fromOffset(48, 48),
        Position = UDim2.new(0, 18, 0, 90),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.15,
        Image = LOGO_ID,
        ScaleType = Enum.ScaleType.Crop,
        AutoButtonColor = false,
        ZIndex = 34,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, openBtn)
    new("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, openBtn)

    local spinRing = new("Frame", {
        Name = "SpinRing",
        Size = UDim2.fromOffset(104, 104),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundTransparency = 1,
        ZIndex = 33,
    }, openBtn)

    local function makeWing(parentFrame, angleDeg)
        local rad = math.rad(angleDeg)
        local radius = 38
        local wing = new("Frame", {
            Size = UDim2.fromOffset(16, 18),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, math.cos(rad) * radius, 0.5, math.sin(rad) * radius),
            Rotation = angleDeg + 90,
            BackgroundTransparency = 1,
            ZIndex = 36,
        }, parentFrame)
        local isWhite = (math.floor(angleDeg / 45) % 2 == 0)
        local barColor = isWhite and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(24, 25, 30)
        local strokeColor = isWhite and Color3.fromRGB(16, 16, 18) or Color3.fromRGB(255, 255, 255)

        local mainBar = new("Frame", {
            Size = UDim2.new(0, 2.2, 0, 9.5),
            Position = UDim2.new(0.62, 0, 0.54, 0),
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = barColor,
            BorderSizePixel = 0,
            ZIndex = 37,
        }, wing)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, mainBar)
        new("UIStroke", { Transparency = 0.22, Color = strokeColor, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, mainBar)

        local topBar = new("Frame", {
            Size = UDim2.new(0, 2.2, 0, 7),
            Position = UDim2.new(0.76, 0, 0.24, 0),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Rotation = 26,
            BackgroundColor3 = barColor,
            BorderSizePixel = 0,
            ZIndex = 37,
        }, wing)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, topBar)
        new("UIStroke", { Transparency = 0.22, Color = strokeColor, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, topBar)

        local botBar = new("Frame", {
            Size = UDim2.new(0, 2.2, 0, 7),
            Position = UDim2.new(0.46, 0, 0.74, 0),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Rotation = -22,
            BackgroundColor3 = barColor,
            BorderSizePixel = 0,
            ZIndex = 38,
        }, wing)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, botBar)
        new("UIStroke", { Transparency = 0.18, Color = strokeColor, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, botBar)
    end

    for i = 0, 7 do
        makeWing(spinRing, i * 45)
    end

    local innerRing = new("Frame", {
        Size = UDim2.fromOffset(64, 64),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundTransparency = 1,
        ZIndex = 33,
    }, openBtn)
    new("UIStroke", { Thickness = 1.4, Transparency = 0.25, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, innerRing)

    local diamondOffsets = {
        { 27.112698372208094, 27.112698372208087, true },
        { -27.112698372208087, 27.112698372208094, false },
        { -27.112698372208097, -27.112698372208087, true },
        { 27.112698372208083, -27.112698372208097, false },
    }
    for _, off in ipairs(diamondOffsets) do
        local d = new("Frame", {
            Size = UDim2.fromOffset(4.5, 4.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, off[1], 0.5, off[2]),
            Rotation = 45,
            BackgroundColor3 = off[3] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(24, 25, 30),
            BorderSizePixel = 0,
            ZIndex = 33,
        }, innerRing)
        new("UICorner", { CornerRadius = UDim.new(0, 1) }, d)
        new("UIStroke", {
            Transparency = 0.3,
            Color = off[3] and Color3.fromRGB(16, 16, 18) or Color3.fromRGB(255, 255, 255),
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, d)
    end

    task.spawn(function()
        while gui.Parent do
            task.wait(0.016)
            spinRing.Rotation = (spinRing.Rotation + 1.4) % 360
            innerRing.Rotation = (innerRing.Rotation - 0.8) % 360
        end
    end)

    local viewport = WS.CurrentCamera and WS.CurrentCamera.ViewportSize or Vector2.new(800, 400)
    local uiScaleVal = math.min(1, viewport.X / 500, viewport.Y / 350)

    local main = new("Frame", {
        Name = "Main",
        Size = UDim2.fromOffset(460, 310),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Active = true,
        Visible = true,
        ZIndex = 10,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 14) }, main)
    new("UIStroke", { Thickness = 1.8, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, main)
    new("UIScale", { Scale = uiScaleVal }, main)

    local header = new("Frame", {
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -16, 0, 38),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        ZIndex = 12,
    }, main)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, header)
    new("UIStroke", { Thickness = 1.4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, header)

    local hLogo = new("ImageLabel", {
        Size = UDim2.fromOffset(26, 26),
        Position = UDim2.new(0, 7, 0.5, -13),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.15,
        Image = LOGO_ID,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 14,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, hLogo)
    new("UIStroke", { Thickness = 1.4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hLogo)

    task.delay(1.5, function()
        pcall(function()
            if openBtn and not openBtn.IsLoaded then openBtn.Image = FALLBACK_LOGO end
            if hLogo and not hLogo.IsLoaded then hLogo.Image = FALLBACK_LOGO end
        end)
    end)

    new("TextLabel", {
        Position = UDim2.new(0, 40, 0, 2),
        Size = UDim2.new(1, -84, 0, 18),
        BackgroundTransparency = 1,
        Text = "PRINCE HUB",
        TextColor3 = Color3.new(1, 1, 1),
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamBlack,
        TextSize = 14,
        ZIndex = 14,
    }, header)

    new("TextLabel", {
        Position = UDim2.new(0, 40, 0, 20),
        Size = UDim2.new(1, -84, 0, 12),
        BackgroundTransparency = 1,
        Text = "Evade | Black Glass",
        TextColor3 = Color3.fromRGB(200, 200, 200),
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        ZIndex = 14,
    }, header)

    local xBtn = new("TextButton", {
        Size = UDim2.fromOffset(24, 24),
        Position = UDim2.new(1, -32, 0.5, -12),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
        Text = "X",
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBlack,
        TextSize = 12,
        ZIndex = 14,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, xBtn)
    new("UIStroke", { Thickness = 1.4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, xBtn)
    xBtn.MouseButton1Click:Connect(function() main.Visible = false end)

    local tabBar = new("Frame", {
        Position = UDim2.new(0, 8, 0, 52),
        Size = UDim2.new(1, -16, 0, 34),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 12,
    }, main)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 10),
    }, tabBar)

    local content = new("Frame", {
        Position = UDim2.new(0, 8, 0, 92),
        Size = UDim2.new(1, -16, 1, -100),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 12,
    }, main)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, content)
    new("UIStroke", { Thickness = 1.4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, content)

    local function makePage()
        local frame = new("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 13,
        }, content)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 6),
            PaddingBottom = UDim.new(0, 6),
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
        }, frame)
        new("UIListLayout", {
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, frame)
        return frame
    end

    local homePage = makePage()
    local settingsPage = makePage()

    local pages = { Home = homePage, Settings = settingsPage }
    local tabButtons = {}

    local function makeTab(label)
        local b = new("TextButton", {
            Size = UDim2.fromOffset(140, 28),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 13,
        }, tabBar)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
        new("UIStroke", {
            Thickness = 1.4,
            Color = Color3.new(1, 1, 1),
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, b)
        new("TextLabel", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBlack,
            TextSize = 11.5,
            ZIndex = 14,
        }, b)
        tabButtons[label] = b
        b.MouseButton1Click:Connect(function()
            for name, p in pairs(pages) do
                p.Visible = (name == label)
            end
            for name, tb in pairs(tabButtons) do
                tb.BackgroundTransparency = (name == label) and 0.2 or 0.45
            end
        end)
    end
    makeTab("Home")
    makeTab("Settings")
    homePage.Visible = true
    tabButtons.Home.BackgroundTransparency = 0.2

    local function makeRow(parentFrame, title)
        local row = new("Frame", {
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            ZIndex = 15,
        }, parentFrame)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
        new("UIStroke", { Thickness = 1.1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
        new("TextLabel", {
            Position = UDim2.new(0, 10, 0, 0),
            Size = UDim2.new(1, -96, 1, 0),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = Color3.new(1, 1, 1),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Font = Enum.Font.GothamBold,
            TextSize = 11.5,
            ZIndex = 16,
        }, row)
        return row
    end

    local function addToggle(row, stateKey, cb)
        local btn = new("TextButton", {
            Size = UDim2.fromOffset(64, 24),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 17,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
        new("UIStroke", { Thickness = 1.1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
        local lbl = new("TextLabel", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = "OFF",
            TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBlack,
            TextSize = 10,
            ZIndex = 18,
        }, btn)
        local function refresh()
            local on = state[stateKey]
            lbl.Text = on and "ON" or "OFF"
            btn.BackgroundColor3 = on and Color3.fromRGB(0, 140, 70) or Color3.fromRGB(0, 0, 0)
            btn.BackgroundTransparency = on and 0.2 or 0.4
        end
        refresh()
        btn.MouseButton1Click:Connect(function()
            state[stateKey] = not state[stateKey]
            refresh()
            if cb then cb(state[stateKey]) end
        end)
    end

    local function addGoButton(row, text, cb)
        local btn = new("TextButton", {
            Size = UDim2.fromOffset(58, 24),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            Text = text,
            TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBlack,
            TextSize = 10,
            AutoButtonColor = false,
            ZIndex = 17,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
        new("UIStroke", { Thickness = 1.1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
        btn.MouseButton1Click:Connect(cb)
    end

    local function addSegmented(row, options, stateKey)
        local wrap = new("Frame", {
            Size = UDim2.fromOffset(116, 24),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            ZIndex = 17,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, wrap)
        new("UIStroke", { Thickness = 1.1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, wrap)
        local btns = {}
        for i, opt in ipairs(options) do
            local b = new("TextButton", {
                Size = UDim2.fromOffset(54, 18),
                Position = UDim2.new(0, 3 + (i - 1) * 55, 0, 3),
                BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                BackgroundTransparency = 0.4,
                BorderSizePixel = 0,
                Text = opt,
                TextColor3 = Color3.new(1, 1, 1),
                Font = Enum.Font.GothamBold,
                TextSize = 10,
                AutoButtonColor = false,
                ZIndex = 18,
            }, wrap)
            new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
            btns[opt] = b
            b.MouseButton1Click:Connect(function()
                state[stateKey] = opt
                for name, bb in pairs(btns) do
                    local sel = (name == opt)
                    bb.BackgroundColor3 = sel and Color3.fromRGB(0, 140, 70) or Color3.fromRGB(0, 0, 0)
                    bb.BackgroundTransparency = sel and 0.2 or 0.4
                end
            end)
        end
        for name, bb in pairs(btns) do
            local sel = (name == state[stateKey])
            bb.BackgroundColor3 = sel and Color3.fromRGB(0, 140, 70) or Color3.fromRGB(0, 0, 0)
            bb.BackgroundTransparency = sel and 0.2 or 0.4
        end
    end

    local function addSlider(parentFrame, title, min, max, stateKey)
        local row = new("Frame", {
            Size = UDim2.new(1, 0, 0, 50),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            ZIndex = 15,
        }, parentFrame)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
        new("UIStroke", { Thickness = 1.1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
        local lbl = new("TextLabel", {
            Position = UDim2.new(0, 10, 0, 5),
            Size = UDim2.new(1, -20, 0, 15),
            BackgroundTransparency = 1,
            Text = title .. ": " .. tostring(state[stateKey]) .. " stud",
            TextColor3 = Color3.new(1, 1, 1),
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamBold,
            TextSize = 10.5,
            ZIndex = 16,
        }, row)
        local track = new("TextButton", {
            Position = UDim2.new(0, 10, 0, 26),
            Size = UDim2.new(1, -20, 0, 14),
            BackgroundColor3 = Color3.fromRGB(30, 30, 30),
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 16,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 7) }, track)
        new("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, track)
        local fill = new("Frame", {
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = Color3.fromRGB(0, 140, 70),
            BackgroundTransparency = 0.2,
            BorderSizePixel = 0,
            ZIndex = 17,
        }, track)
        new("UICorner", { CornerRadius = UDim.new(0, 7) }, fill)
        local function set(v)
            v = math.clamp(v, min, max)
            state[stateKey] = math.floor(v + 0.5)
            local p = (v - min) / (max - min)
            fill.Size = UDim2.new(p, 0, 1, 0)
            lbl.Text = title .. ": " .. tostring(state[stateKey]) .. " stud"
        end
        local sliding = false
        local function applyInput(input)
            local x = (input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
            set(min + math.clamp(x, 0, 1) * (max - min))
        end
        track.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = true
                applyInput(input)
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                applyInput(input)
            end
        end)
        UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = false
            end
        end)
        set(state[stateKey])
    end

    do
        local r1 = makeRow(homePage, "AFK Farm Stars")
        addToggle(r1, "Collect", function(on) if on then startMovement() end end)

        local r2 = makeRow(homePage, "Avoid Nextbot Hang Mode")
        addToggle(r2, "Avoid", function(on) if on then startMovement() end end)

        local r3 = makeRow(homePage, "Hang Mode")
        addSegmented(r3, { "Stand", "Orbit" }, "HangMode")

        addSlider(homePage, "Orbit Radius", 40, 120, "OrbitRadius")

        local r4 = makeRow(homePage, "ESP Stars")
        addToggle(r4, "EspStars")

        local r5 = makeRow(homePage, "Teleport to Sky")
        addGoButton(r5, "GO", function() teleportSky() end)
    end

    do
        local s1 = makeRow(settingsPage, "Fix Lag")
        addToggle(s1, "FixLag")

        local s2 = makeRow(settingsPage, "Safe Streak (Hop on Down)")
        addToggle(s2, "SafeStreak")

        local s3 = makeRow(settingsPage, "Auto Play (JOIN GAME)")
        addToggle(s3, "AutoPlay")

        local s4 = makeRow(settingsPage, "Instant Respawn (Self)")
        addToggle(s4, "InstantRespawn", function(on)
            if on and isLocalDowned() then doInstantRespawn(true) end
        end)

        local s5 = makeRow(settingsPage, "Anti Public Ban")
        addToggle(s5, "AntiBan", function(on)
            if on then startAntiBan() else stopAntiBan() end
        end)

        local s6 = makeRow(settingsPage, "Anti-AFK")
        addToggle(s6, "AntiAfk")

        local s7 = makeRow(settingsPage, "Respawn Myself Now")
        addGoButton(s7, "GO", function() doInstantRespawn(true) end)
    end

    do
        local dragging, dragStart, startPos
        header.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = main.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
    end

    do
        local dragging, dragStart, startPos
        openBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = openBtn.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                openBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
        openBtn.MouseButton1Click:Connect(function()
            main.Visible = not main.Visible
        end)
    end

    UIS.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == Enum.KeyCode.F2 then
            main.Visible = not main.Visible
        end
    end)
end)
