local S = Interfacer_S

local POOL_SIZE = 28
local LIFE_MS = 1050
local HOLD_MS = 250
local FADE_MS = 500
local RISE_MS = 900
local RISE_DY = -70
local STACK_MS = 460
local STACK_DY = 30

local TEXT_W = 320
local TEXT_H = 96
local ANCHOR_LIFT = 12
local POP_SCALE = 1.16
local CRIT_SCALE = 2.0
local CRIT_WOBBLE = 14
local EXP_LIFT = 26

local FAN_SPREAD = 1.42
local FAN_DIST = 118
local FAN_DIST_CRIT = 152
local FAN_RADIUS_STEP = 34

local POS_CACHE_MS = 4000
local POS_CACHE_MAX = 64

local function Format(color, size, outline, sign)
    return '<body fontsize="' .. tostring(size) .. '" color="' .. color .. '"'
        .. ' outline="' .. tostring(outline or 1) .. '" outlinecolor="0xFF000000"'
        .. ' shadow="1" shadowcolor="0xB0000000" alignx="center" aligny="middle">'
        .. (sign or '') .. '<r name="value"/><sup> <r name="extra"/></sup></body>'
end

local FMT = {
    outDamage = Format("0xFFFFDC4D", 26, 2),
    outDamageCrit = Format("0xFFFF2B2B", 46, 3),
    outDamageGlance = Format("0xFFBFBFBF", 20, 1),
    inDamage = Format("0xFFFF3A3A", 26, 2, '-'),
    inDamageCrit = Format("0xFFFF3A3A", 46, 3, '-'),
    outHeal = Format("0xFF4DFF7A", 26, 2),
    outHealCrit = Format("0xFF4DFF7A", 40, 3),
    inHeal = Format("0xFF6DFF92", 26, 2, '+'),
    inHealCrit = Format("0xFF6DFF92", 40, 3, '+'),
    experience = Format("0xFFC86BFF", 26, 2)
}

local function NowMs()
    if common and common.GetAbsTimeMs then
        local ok, ms = pcall(common.GetAbsTimeMs)
        if ok and type(ms) == "number" then return ms end
    end
    return 0
end

local function SameId(a, b)
    if a == nil or b == nil then return false end
    if a == b then return true end
    local t = type(a)
    if (t == "table" or t == "userdata") and a.IsEqual then
        local ok, res = pcall(function() return a:IsEqual(b) end)
        return ok and res == true
    end
    return false
end

local function AvatarId()
    if not (avatar and avatar.GetId) then return nil end
    local ok, id = pcall(avatar.GetId)
    if ok then return id end
    return nil
end

local function ScreenSize()
    local cached = S.dmgScreen
    if cached then return cached end
    if not (common and common.GetPosConverterParams) then return nil end
    local ok, p = pcall(common.GetPosConverterParams)
    if not ok or type(p) ~= "table" then return nil end
    local x, y = tonumber(p.fullVirtualSizeX), tonumber(p.fullVirtualSizeY)
    if not x or not y or x <= 0 or y <= 0 then return nil end
    cached = { x = x, y = y }
    S.dmgScreen = cached
    return cached
end

local function PosUp()
    if S.dmgPosUp ~= nil then return S.dmgPosUp end
    local ok, v = pcall(function() return ATTACHED_OBJECT_POS_UP end)
    if not ok or type(v) ~= "number" then v = 2 end
    S.dmgPosUp = v
    return v
end

local function AlgoSlow()
    if S.dmgAlgo ~= nil then return S.dmgAlgo end
    local ok, v = pcall(function() return EA_MONOTONOUS_INCREASE end)
    if not ok then v = 1 end
    S.dmgAlgo = v
    return v
end

local function AlgoFast()
    if S.dmgAlgoFast ~= nil then return S.dmgAlgoFast end
    local ok, v = pcall(function() return EA_ACCELERATED end)
    if not ok then v = AlgoSlow() end
    S.dmgAlgoFast = v
    return v
end

local function BindProjectionControl(ctrl)
    if not ctrl then return false end
    local okSet = pcall(function() object.SetControl3DForProjected(ctrl) end)
    if not okSet then return false end
    S.dmgProjectionReady = true
    return true
end

local function ProjectionControl()
    if S.dmgCtrl ~= nil then return S.dmgCtrl or nil end
    if not (common and common.GetAddonMainForm) then return nil end
    local okMain, mainAddonForm = pcall(function() return common.GetAddonMainForm("Main") end)
    if not okMain or not mainAddonForm then return nil end

    local okCtrl, ctrl = pcall(function() return mainAddonForm:GetChildUnchecked("MainScreenControl3D", false) end)
    if not okCtrl or not ctrl then return nil end
    S.dmgCtrl = ctrl
    return ctrl
end

local function EnsureProjection()
    if S.dmgProjectionReady then return end
    if not (object and object.SetControl3DForProjected) then return end
    local ctrl = ProjectionControl()
    if ctrl then BindProjectionControl(ctrl) end
end

local function ReadProjection(info)
    if type(info) ~= "table" then return nil, nil, "none" end
    if info.canProject == false then return nil, nil, "none" end
    local px, py = info.posX, info.posY
    if type(px) ~= "number" or type(py) ~= "number" then return nil, nil, "none" end
    if math.abs(px) >= 0.999 or math.abs(py) >= 0.999 then return nil, nil, "offscreen" end
    return px, py, "ok"
end

local function CachePos(objId, px, py)
    local st = S.dmg
    if not st or objId == nil then return end
    if type(px) ~= "number" or type(py) ~= "number" then return end
    local list = st.pos
    if not list then
        list = {}
        st.pos = list
    end
    local now = NowMs()
    for _, e in ipairs(list) do
        if SameId(e.id, objId) then
            e.x, e.y, e.at = px, py, now
            return
        end
    end
    if #list >= POS_CACHE_MAX then table.remove(list, 1) end
    list[#list + 1] = { id = objId, x = px, y = py, at = now }
end

local function CachedPos(objId)
    local st = S.dmg
    local list = st and st.pos
    if not list or objId == nil then return nil end
    local now = NowMs()
    for _, e in ipairs(list) do
        if SameId(e.id, objId) and now - e.at <= POS_CACHE_MS then return e.x, e.y end
    end
    return nil
end

local NO_POS_MS = 8000
local NO_POS_MAX = 64

local function NoPosKnown(objId)
    local st = S.dmg
    local list = st and st.noPos
    if not list or objId == nil then return false end
    local now = NowMs()
    for i = #list, 1, -1 do
        local e = list[i]
        if now - e.at > NO_POS_MS then
            table.remove(list, i)
        elseif SameId(e.id, objId) then
            return true
        end
    end
    return false
end

local function RememberNoPos(objId)
    local st = S.dmg
    if not st or objId == nil then return end
    local list = st.noPos
    if not list then
        list = {}
        st.noPos = list
    end
    local now = NowMs()
    for _, e in ipairs(list) do
        if SameId(e.id, objId) then
            e.at = now
            return
        end
    end
    if #list >= NO_POS_MAX then table.remove(list, 1) end
    list[#list + 1] = { id = objId, at = now }
end

local function Exists(objId)
    if not (object and object.IsExist) then return true end
    local ok, res = pcall(object.IsExist, objId)
    if not ok then return true end
    return res == true
end

local function Project(objId)
    if not objId then return nil, nil, "none" end
    if not (object and object.GetInstantProjectedInfo) then return nil, nil, "none" end
    EnsureProjection()
    local ok, info = pcall(object.GetInstantProjectedInfo, objId, PosUp())
    local px, py, why = nil, nil, "none"
    if ok then px, py, why = ReadProjection(info) end
    if not px and why ~= "offscreen" then
        if not (object.AddToProjected and object.GetProjectedInfo and object.RemoveFromProjected) then return nil, nil, why end

        if NoPosKnown(objId) then return nil, nil, why end
        if not Exists(objId) then
            RememberNoPos(objId)
            return nil, nil, why
        end
        if not pcall(function() object.AddToProjected(objId, PosUp()) end) then
            RememberNoPos(objId)
            return nil, nil, why
        end
        local okGet, listed = pcall(object.GetProjectedInfo, objId)
        pcall(function() object.RemoveFromProjected(objId) end)
        if okGet then px, py, why = ReadProjection(listed) end
    end
    if not px then return nil, nil, why end
    CachePos(objId, px, py)
    return px, py, "ok"
end

local function RefreshOwnUnits()
    local st = S.dmg
    if not st then return end
    local avId = AvatarId()
    local list = {}
    if avId then
        list[#list + 1] = avId
        if unit and unit.GetActivePet then
            local ok, pet = pcall(unit.GetActivePet, avId)
            if ok and pet then list[#list + 1] = pet end
        end
    end
    st.avatarId = avId
    st.ownList = list
end

local function IsOwnId(objId)
    local st = S.dmg
    if objId == nil or not st or not st.ownList then return false end
    for _, id in ipairs(st.ownList) do
        if objId == id then return true end
        if type(objId) ~= "number" and SameId(objId, id) then return true end
    end
    return false
end

local OWN_SPOT_X = 0
local OWN_SPOT_Y = 0.12

local SAME_SPOT = 0.002

local function AvatarSpot()
    local st = S.dmg
    local avId = st and st.avatarId
    if avId then
        local px, py = Project(avId)
        if px then return px, py end
        px, py = CachedPos(avId)
        if px then return px, py end
    end
    return OWN_SPOT_X, OWN_SPOT_Y
end

local function SpotFor(objId)
    local px, py, why = Project(objId)
    if IsOwnId(objId) then
        if px then return px, py end
        px, py = CachedPos(objId)
        if px then return px, py end
        return OWN_SPOT_X, OWN_SPOT_Y
    end

    local ax, ay = AvatarSpot()
    if px and (math.abs(px - ax) > SAME_SPOT or math.abs(py - ay) > SAME_SPOT) then
        return px, py
    end

    if why ~= "offscreen" then
        local cx, cy = CachedPos(objId)
        if cx and (math.abs(cx - ax) > SAME_SPOT or math.abs(cy - ay) > SAME_SPOT) then
            return cx, cy
        end
    end
    return ax, ay
end

local FAN_SLOTS = 14

local FAN_CENTRE = -math.pi * 0.5

local function Rand01()
    if common and common.GetRandFloat then
        local ok, v = pcall(common.GetRandFloat, 0.0, 1.0)
        if ok and type(v) == "number" then return v end
    end
    return math.random()
end

local function PickFanSlot()
    local st = S.dmg
    if not st then return 1 end
    local now = NowMs()
    local busy = {}
    for _, s in ipairs(st.all) do
        if s.busy and s.fanSlot and now - s.born < LIFE_MS then busy[s.fanSlot] = true end
    end

    local best, bestDist = nil, -1
    local start = math.floor(Rand01() * FAN_SLOTS) + 1
    for i = 0, FAN_SLOTS - 1 do
        local slot = ((start + i - 1) % FAN_SLOTS) + 1
        if not busy[slot] then
            local d = FAN_SLOTS
            for j = 0, FAN_SLOTS - 1 do
                local a = ((slot - 1 + j) % FAN_SLOTS) + 1
                if busy[a] then
                    local step = math.min(j, FAN_SLOTS - j)
                    if step < d then d = step end
                end
            end
            if d > bestDist then best, bestDist = slot, d end
        end
    end
    return best or 1
end

local function FanVector(slot, isCrit)
    local t = (slot - 1) / FAN_SLOTS
    local angle = FAN_CENTRE + (t - 0.5) * 2 * FAN_SPREAD
    local ring = (slot % 3)
    local dist = (isCrit and FAN_DIST_CRIT or FAN_DIST) + ring * FAN_RADIUS_STEP
    dist = dist * (0.92 + Rand01() * 0.16)
    return math.cos(angle) * dist, math.sin(angle) * dist
end

local function RootDesc()
    if S.dmgRootDesc then return S.dmgRootDesc end
    local desc = S.GetAddonWidget("DamageTextWidgets", "DamageRoot")
    if desc then S.dmgRootDesc = desc end
    return desc
end

local function TextDesc()
    if S.dmgDesc then return S.dmgDesc end
    local desc = S.GetAddonWidget("DamageTextWidgets", "DamageText")
    if desc then S.dmgDesc = desc end
    return desc
end

local function BuildRoot()
    local rootDesc, textDesc = RootDesc(), TextDesc()
    if not rootDesc or not textDesc or not mainForm then return nil end
    local okR, root = pcall(function() return mainForm:CreateWidgetByDesc(rootDesc) end)
    if not okR or not root then return nil end
    pcall(function() mainForm:AddChild(root) end)
    pcall(function() root:SetPriority(60) end)
    pcall(function() root:SetTransparentInput(true) end)
    pcall(function() root:SetClipContent(false) end)
    pcall(function() root:Show(true) end)

    local okT, text
    if root.CreateChildByDesc then
        okT, text = pcall(function() return root:CreateChildByDesc(textDesc) end)
    end
    if not okT or not text then
        local okM, made = pcall(function() return mainForm:CreateWidgetByDesc(textDesc) end)
        if not okM or not made then
            pcall(function() root:DestroyWidget() end)
            return nil
        end
        text = made
        pcall(function() root:AddChild(text) end)
    end
    pcall(function() text:SetPriority(10) end)
    pcall(function() text:SetTransparentInput(true) end)

    pcall(function()
        text:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = -TEXT_W * 0.5, posY = -TEXT_H - ANCHOR_LIFT,
            sizeX = TEXT_W, sizeY = TEXT_H
        })
    end)
    pcall(function() text:Show(false) end)
    return root, text
end

local function Alive(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, valid = pcall(function() return w:IsValid() end)
    if not ok then return false end
    return valid == true
end

local function ParkSlot(slot)
    if not slot then return end
    if not Alive(slot.root) then
        slot.dead = true
    else
        pcall(function() slot.root:FinishAllEffects() end)
        pcall(function() slot.root:Show(true) end)
    end
    if not Alive(slot.text) then
        slot.dead = true
    else
        pcall(function() slot.text:FinishAllEffects() end)
        pcall(function() slot.text:SetTextScale(1.0) end)
        pcall(function() slot.text:SetFade(1.0) end)
        pcall(function() slot.text:Show(false) end)
    end
end

local function RebuildSlot(slot)
    if slot.root then pcall(function() slot.root:DestroyWidget() end) end
    slot.root, slot.text = nil, nil
    slot.root, slot.text = BuildRoot()
    slot.dead = not (slot.root and slot.text)
    slot.fmt = nil
    return not slot.dead
end

local function TakeSlot()
    local st = S.dmg
    if not st then return nil end
    local slot = table.remove(st.free)
    if slot then
        if slot.dead and not RebuildSlot(slot) then return nil end
        return slot
    end
    if #st.all >= POOL_SIZE then
        local oldest, oldestAt = nil, nil
        for _, s in ipairs(st.all) do
            if s.busy and (not oldestAt or s.born < oldestAt) then
                oldest, oldestAt = s, s.born
            end
        end
        if not oldest then return nil end
        oldest.busy = false
        ParkSlot(oldest)
        if oldest.dead and not RebuildSlot(oldest) then return nil end
        return oldest
    end
    local root, text = BuildRoot()
    if not root or not text then return nil end
    slot = { root = root, text = text, busy = false, born = 0 }
    table.insert(st.all, slot)
    return slot
end

local function ReleaseSlot(slot)
    local st = S.dmg
    if not st or not slot or not slot.busy then return end
    slot.busy = false
    ParkSlot(slot)
    table.insert(st.free, slot)
end

local function StackOffset(objId)
    local st = S.dmg
    local now = NowMs()
    local n = 0
    for _, s in ipairs(st.all) do
        if s.busy and SameId(s.objId, objId) and now - s.born < STACK_MS then
            n = n + 1
        end
    end
    if n > 2 then n = 2 end
    return n
end

local function FormatAmount(value, format)
    if type(value) ~= "number" or value <= 0 then return nil end
    if not (common and common.FormatInt) then return nil end
    local ok, ws = pcall(function() return common.FormatInt(value, format or "%dK5") end)
    if ok then return ws end
    return nil
end

local function EmptyText()
    if common and common.GetEmptyWString then
        local ok, ws = pcall(common.GetEmptyWString)
        if ok then return ws end
    end
    return nil
end

local function PlaceByProjection(slot, objId)
    local scr = ScreenSize()
    if not scr or not Alive(slot.root) then return false end
    local px, py = SpotFor(objId)
    if type(px) ~= "number" or type(py) ~= "number" then return false end
    local posX = (px + 1) * 0.5 * scr.x
    local posY = (py + 1) * 0.5 * scr.y
    if posX < 1 then posX = 1 elseif posX > scr.x - 1 then posX = scr.x - 1 end
    if posY < 1 then posY = 1 elseif posY > scr.y - 1 then posY = scr.y - 1 end
    pcall(function()
        slot.root:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = posX, posY = posY, sizeX = 2, sizeY = 2
        })
    end)
    return true
end

local function RiseSequence(baseX, baseY, dx, dy)
    local fast = math.floor(RISE_MS * 0.3)
    local midX = baseX + dx * 0.74
    local midY = baseY + dy * 0.74 + RISE_DY * 0.22
    return {
        { { posX = baseX, posY = baseY }, { posX = midX, posY = midY }, fast, AlgoFast() },
        { nil, { posX = baseX + dx * 0.9, posY = baseY + dy * 0.9 + RISE_DY }, RISE_MS - fast, AlgoSlow() }
    }
end

local function CritMoveSequence(baseX, baseY, dx, dy)
    local step = math.floor(RISE_MS * 0.16)
    local side = (dx < 0) and -1 or 1
    return {
        { { posX = baseX, posY = baseY },
          { posX = baseX + dx * 0.5 + side * CRIT_WOBBLE, posY = baseY + dy * 0.5 + RISE_DY * 0.18 }, step, AlgoFast() },
        { nil, { posX = baseX + dx * 0.75 - side * CRIT_WOBBLE * 0.8, posY = baseY + dy * 0.75 + RISE_DY * 0.48 }, step, AlgoSlow() },
        { nil, { posX = baseX + dx * 0.92 + side * CRIT_WOBBLE * 0.3, posY = baseY + dy * 0.92 + RISE_DY * 0.76 }, step, AlgoSlow() },
        { nil, { posX = baseX + dx, posY = baseY + dy + RISE_DY }, RISE_MS - step * 3, AlgoSlow() }
    }
end

local function Spawn(kind, objId, isCrit, valueText, extraText, liftY)
    local st = S.dmg
    if not st then return end
    local fmt = FMT[kind]
    if not fmt or not valueText then return end
    if isCrit and FMT[kind .. "Crit"] then fmt = FMT[kind .. "Crit"] end

    local stack = StackOffset(objId)
    local slot = TakeSlot()
    if not slot or not Alive(slot.root) or not Alive(slot.text) then
        if slot then
            slot.dead = true
            table.insert(st.free, slot)
        end
        return
    end

    if not PlaceByProjection(slot, objId) then
        table.insert(st.free, slot)
        return
    end
    local root, text = slot.root, slot.text
    pcall(function() root:Show(true) end)

    pcall(function()
        if slot.fmt ~= fmt then
            text:SetFormat(fmt)
            slot.fmt = fmt
        end
    end)
    pcall(function() text:SetVal("value", valueText) end)
    pcall(function() text:SetVal("extra", extraText or EmptyText()) end)
    pcall(function() text:SetTextScale(1.0) end)

    local baseX = -TEXT_W * 0.5

    local baseY = -TEXT_H * 0.5 - ANCHOR_LIFT - stack * STACK_DY - (liftY or 0)
    pcall(function()
        text:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = baseX, posY = baseY, sizeX = TEXT_W, sizeY = TEXT_H
        })
    end)

    local fanSlot = PickFanSlot()
    slot.fanSlot = fanSlot
    local dx, dy = FanVector(fanSlot, isCrit)

    pcall(function() text:SetFade(1.0) end)
    pcall(function() text:Show(true) end)

    pcall(function()
        text:PlayMoveEffectSequence(isCrit
            and CritMoveSequence(baseX, baseY, dx, dy)
            or RiseSequence(baseX, baseY, dx, dy))
    end)
    if isCrit then
        pcall(function()
            text:PlayFadeEffectSequence({
                { 0.0, 1.0, 60, AlgoFast() },
                { nil, 1.0, HOLD_MS + 120 },
                { nil, 0.0, FADE_MS, AlgoSlow() },
                hideOnFinish = true
            })
        end)
        pcall(function()
            text:PlayTextScaleEffectSequence({
                { CRIT_SCALE, CRIT_SCALE * 0.86, 70, AlgoFast() },
                { nil, 1.0, 190, AlgoFast() }
            })
        end)
    else
        pcall(function()
            text:PlayFadeEffectSequence({
                { 0.55, 1.0, 90, AlgoFast() },
                { nil, 1.0, HOLD_MS },
                { nil, 0.0, FADE_MS, AlgoSlow() },
                hideOnFinish = true
            })
        end)
        pcall(function()
            text:PlayTextScaleEffectSequence({
                { POP_SCALE, 1.0, 120, AlgoFast() }
            })
        end)
    end

    slot.busy = true
    slot.born = NowMs()
    slot.objId = objId
end

local function DisplayOn()
    return S.genCfg ~= nil and S.genCfg.dmgDisplayOn == true
end

local function WantsMode(key, isCrit)
    local mode = S.genCfg and S.genCfg[key]
    if mode == "off" then return false end
    if mode == "crit" then return isCrit == true end
    return true
end

local function ManagedState(name)
    if not (common and common.GetStateManagedAddons) then return nil end
    local ok, list = pcall(common.GetStateManagedAddons)
    if not ok or type(list) ~= "table" then return nil end
    for _, ad in ipairs(list) do
        if ad and ad.name == name then return ad.state end
    end
    return nil
end

local function StandardLoaded()
    local st = ManagedState("ContextDamageVisualization")
    if st == nil then return nil end
    local ok, loaded = pcall(function() return ADDON_STATE_LOADED end)
    if ok and type(loaded) == "number" then return st == loaded end
    return nil
end

local function ApplyStandard(wantOff)
    if not (common and common.StateUnloadManagedAddon) then return end
    local loaded = StandardLoaded()
    if wantOff then
        if loaded ~= false then
            pcall(function() common.StateUnloadManagedAddon("ContextDamageVisualization") end)
        end
    elseif loaded ~= true and common.StateLoadManagedAddon then
        pcall(function() common.StateLoadManagedAddon("ContextDamageVisualization") end)
    end
end

local function OnDamage(data)
    if type(data) ~= "table" then return end
    local target = data.targetId
    if target == nil then return end
    if not DisplayOn() then return end

    local incoming = IsOwnId(target)
    if not incoming and not IsOwnId(data.sourceId) then return end

    local crit = data.isCritical == true
    local amount = tonumber(data.amount) or 0
    if amount <= 0 then
        amount = (tonumber(data.shieldBlock) or 0) + (tonumber(data.parry) or 0)
            + (tonumber(data.barrier) or 0) + (tonumber(data.resist) or 0)
            + (tonumber(data.absorb) or 0)
    end
    local value = FormatAmount(amount)
    if not value then return end

    if incoming then
        if not WantsMode("dmgInDamage", crit) then return end
        Spawn(crit and "inDamageCrit" or "inDamage", target, crit, value)
        return
    end
    if not WantsMode("dmgOutDamage", crit) then return end
    local kind = "outDamage"
    if not crit and data.isGlancing == true then kind = "outDamageGlance" end
    Spawn(kind, target, crit, value)
end

local function OnHeal(data)
    if type(data) ~= "table" then return end
    if not DisplayOn() then return end
    local crit = data.isCritical == true
    local heal = tonumber(data.heal) or 0
    if heal <= 0 then return end
    local value = FormatAmount(heal)
    if not value then return end

    local st = S.dmg
    if st then
        local unitId, healerId = data.targetId, data.sourceId
        local now = NowMs()
        local last = st.lastHeal
        if last and SameId(last.unitId, unitId) and SameId(last.healerId, healerId)
            and last.heal == heal and now - last.at < 50 then
            return
        end
        st.lastHeal = { unitId = unitId, healerId = healerId, heal = heal, at = now }
    end

    if IsOwnId(data.targetId) then
        if not WantsMode("dmgInHealing", crit) then return end
        Spawn(crit and "inHealCrit" or "inHeal", data.targetId, crit, value)
        return
    end
    if IsOwnId(data.sourceId) then
        if not WantsMode("dmgOutHealing", crit) then return end
        local target = data.targetId
        if target == nil and st then target = st.avatarId end
        Spawn(crit and "outHealCrit" or "outHeal", target, crit, value)
    end
end

local function IsExperience(data)
    if data.sysType == "ENUM_DevelopmentTrack_Experience" then return true end
    local ok, t = pcall(function() return ENUM_DevelopmentTrack_Experience end)
    return ok and type(t) == "number" and data.type == t
end

local function OnProgress(data)
    if type(data) ~= "table" then return end
    if not DisplayOn() or S.genCfg.dmgExperience ~= "on" then return end
    if not IsExperience(data) then return end
    local total = tonumber(data.total) or 0
    if total <= 0 then return end
    local value = FormatAmount(total, "%+d")
    if not value then return end
    local st = S.dmg
    if not st or not st.avatarId then return end
    Spawn("experience", st.avatarId, false, value, S.RusWString("опыта"), EXP_LIFT)
end

local HEAL_FILTER_FIELDS = { "targetId", "sourceId" }

local function UnregisterHealFilters()
    local st = S.dmg
    if not st or not common or not common.UnRegisterEventHandler then return end
    for key, filter in pairs(st.healFilters or {}) do
        pcall(function() common.UnRegisterEventHandler(st.healHandler, "EVENT_UNIT_HEAL_RECEIVED", filter) end)
        st.healFilters[key] = nil
    end
end

local function RegisterHealFilters()
    local st = S.dmg
    if not st or not common or not common.RegisterEventHandler then return end
    st.healFilters = st.healFilters or {}
    for _, id in ipairs(st.ownList or {}) do
        for _, field in ipairs(HEAL_FILTER_FIELDS) do
            local key = field .. ":" .. tostring(id)
            if not st.healFilters[key] then
                local filter = { [field] = id }
                local ok = pcall(function()
                    common.RegisterEventHandler(st.healHandler, "EVENT_UNIT_HEAL_RECEIVED", filter)
                end)
                if ok then st.healFilters[key] = filter end
            end
        end
    end
end

local function UnregisterDamageFilters()
    local st = S.dmg
    if not st or not common or not common.UnRegisterEventHandler then return end
    for key, filter in pairs(st.dmgFilters or {}) do
        pcall(function() common.UnRegisterEventHandler(st.dmgHandler, "EVENT_UNIT_DAMAGE_RECEIVED", filter) end)
        st.dmgFilters[key] = nil
    end
end

local function RegisterDamageFilters()
    local st = S.dmg
    if not st or not common or not common.RegisterEventHandler then return end
    st.dmgFilters = st.dmgFilters or {}
    for _, id in ipairs(st.ownList or {}) do
        for _, field in ipairs(HEAL_FILTER_FIELDS) do
            local key = field .. ":" .. tostring(id)
            if not st.dmgFilters[key] then
                local filter = { [field] = id }
                local ok = pcall(function()
                    common.RegisterEventHandler(st.dmgHandler, "EVENT_UNIT_DAMAGE_RECEIVED", filter)
                end)
                if ok then st.dmgFilters[key] = filter end
            end
        end
    end
end

function S.DMG_RefreshUnits()
    if not S.dmg then return end
    RefreshOwnUnits()
    UnregisterHealFilters()
    UnregisterDamageFilters()
    if DisplayOn() then
        RegisterHealFilters()
        RegisterDamageFilters()
    end
end

function S.DMG_Init()
    if S.dmgHooksReady then return end
    if not (common and common.RegisterEventHandler) then return end
    S.dmgHooksReady = true

    S.dmg = {
        all = {}, free = {}, pos = {}, skew = {}, noPos = {},
        healFilters = {},
        dmgFilters = {},
        healHandler = function(data) OnHeal(data) end,
        dmgHandler = function(data) OnDamage(data) end
    }
    RefreshOwnUnits()

    local function On(eventName, fn)
        pcall(function() common.RegisterEventHandler(fn, eventName) end)
    end

    On("EVENT_AVATAR_PROGRESS_GAINED", OnProgress)
    On("EVENT_POS_CONVERTER_CHANGED", function() S.dmgScreen = nil end)
    On("EVENT_ACTIVE_PET_CHANGED", function() S.DMG_RefreshUnits() end)
    On("EVENT_ACTIVE_PET_EXIST_CHANGED", function() S.DMG_RefreshUnits() end)
    On("EVENT_AVATAR_CLIENT_ZONE_CHANGED", function() S.DMG_RefreshUnits() end)
    On("EVENT_AVATAR_CREATED", function() S.DMG_RefreshUnits() end)

    S.DMG_Apply()
end

function S.DMG_Apply()
    if not S.dmg then S.DMG_Init() end
    if not S.dmg then return end
    local on = DisplayOn()
    ApplyStandard(on)
    if on then
        RefreshOwnUnits()
        RegisterHealFilters()
        RegisterDamageFilters()
    else
        UnregisterHealFilters()
        UnregisterDamageFilters()
        for _, s in ipairs(S.dmg.all) do ReleaseSlot(s) end
    end
end

function S.DMG_Tick()
    local st = S.dmg
    if not st or #st.all == 0 then return end
    local now = NowMs()
    for _, s in ipairs(st.all) do
        if s.busy and now - s.born >= LIFE_MS then ReleaseSlot(s) end
    end
end
