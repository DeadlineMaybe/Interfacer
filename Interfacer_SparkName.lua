local S = Interfacer_S

local NAME_FMT = '<body fontname="AllodsFantasy" fontsize="16" color="0xFFFFFFFF"'
    .. ' outline="1" outlinecolor="0xFF000000" shadow="1" shadowcolor="0xB0000000"'
    .. ' alignx="center" aligny="middle"><r name="value"/></body>'

local NAME_W = 260
local NAME_H = 22
local ICON_SIZE = 16
local ICON_GAP = 3

local LIFT = 40

local NAME_FALLBACK_W = 90

local POLL_MS = 0
local SPARK_MIN_STEP_MS = 50
local MAX_ROWS = 24

local CLASS_TINT_FALLBACK = { r = 1.0, g = 1.0, b = 1.0, a = 1.0 }

local targets = {}
local rows = {}
local lastPoll = -100000
local hiddenOnce = false

local function NowMs()
    if common and common.GetAbsTimeMs then
        local ok, ms = pcall(common.GetAbsTimeMs)
        if ok and type(ms) == "number" then return ms end
    end
    return 0
end

local function On()
    return S.genCfg and S.genCfg.showSparkName ~= false
end

local function Alive(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, valid = pcall(function() return w:IsValid() end)
    return ok and valid == true
end

local function AvatarIdValue()
    if not (avatar and avatar.GetId) then return nil end
    local ok, id = pcall(avatar.GetId)
    if ok and id ~= nil then return id end
    return nil
end

local function ScreenSize()
    if S.sparkScreen then return S.sparkScreen end
    if not (common and common.GetPosConverterParams) then return nil end
    local ok, p = pcall(common.GetPosConverterParams)
    if not ok or type(p) ~= "table" then return nil end
    local x, y = tonumber(p.fullVirtualSizeX), tonumber(p.fullVirtualSizeY)
    if not x or not y or x <= 0 or y <= 0 then return nil end
    S.sparkScreen = { x = x, y = y }
    return S.sparkScreen
end

local function PosUp()
    if S.sparkPosUp ~= nil then return S.sparkPosUp end
    local ok, v = pcall(function() return ATTACHED_OBJECT_POS_UP end)
    if not ok or type(v) ~= "number" then v = 2 end
    S.sparkPosUp = v
    return v
end

local function ProjectionControl()
    if S.sparkCtrl ~= nil then return S.sparkCtrl or nil end
    if not (common and common.GetAddonMainForm) then return nil end
    local okMain, mainAddonForm = pcall(function() return common.GetAddonMainForm("Main") end)
    if not okMain or not mainAddonForm then return nil end
    local okCtrl, ctrl = pcall(function()
        return mainAddonForm:GetChildUnchecked("MainScreenControl3D", false)
    end)
    if not okCtrl or not ctrl then return nil end
    S.sparkCtrl = ctrl
    return ctrl
end

local function EnsureProjection()
    if S.sparkProjectionReady then return true end
    if not (object and object.SetControl3DForProjected) then return false end
    local ctrl = ProjectionControl()
    if not ctrl then return false end
    local ok = pcall(function() object.SetControl3DForProjected(ctrl) end)
    if not ok then return false end
    S.sparkProjectionReady = true
    return true
end

local function SpotOf(id)
    if not id then return nil end
    if not (object and object.GetInstantProjectedInfo) then return nil end
    if not EnsureProjection() then return nil end
    local ok, info = pcall(object.GetInstantProjectedInfo, id, PosUp())
    if not ok or type(info) ~= "table" then return nil end
    if info.canProject == false then return nil end
    local px, py = info.posX, info.posY
    if type(px) ~= "number" or type(py) ~= "number" then return nil end
    if math.abs(px) >= 0.999 or math.abs(py) >= 0.999 then return nil end
    return px, py
end

local function ClassGroup()
    if S.sparkClassGroup ~= nil then return S.sparkClassGroup or nil end
    if not (common and common.GetAddonRelatedTextureGroup) then
        S.sparkClassGroup = false
        return nil
    end
    local ok, group = pcall(common.GetAddonRelatedTextureGroup, "PlayerClasses", true)
    if ok and group ~= nil then
        S.sparkClassGroup = group
        return group
    end
    S.sparkClassGroup = false
    return nil
end

local function ClassTexture(cn)
    if type(cn) ~= "string" or cn == "" then return nil end
    S.sparkClassTex = S.sparkClassTex or {}
    local cached = S.sparkClassTex[cn]
    if cached ~= nil then return cached or nil end
    local names = { cn }
    local lower = string.lower(cn)
    if lower ~= cn then names[#names + 1] = lower end
    local first = string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
    if first ~= cn and first ~= lower then names[#names + 1] = first end
    local tex
    local group = ClassGroup()
    if group ~= nil then
        for i = 1, #names do
            local name = names[i]
            local okH, has = pcall(function() return group:HasTexture(name) end)
            if okH and has then
                local okT, t = pcall(function() return group:GetTexture(name) end)
                if okT and t ~= nil then tex = t break end
            end
        end
    end
    S.sparkClassTex[cn] = tex or false
    return tex
end

local function ClassTint(cn)
    if S.MMI_ClassColor then
        local ok, tint = pcall(S.MMI_ClassColor, cn)
        if ok and type(tint) == "table" then return tint end
    end
    return CLASS_TINT_FALLBACK
end

local function BuildRow()
    if not mainForm then return nil end
    local rootDesc = S.GetAddonWidget("DamageTextWidgets", "DamageRoot")
    local textDesc = S.GetAddonWidget("DamageTextWidgets", "DamageText")
    local iconDesc = S.GetAddonWidget("MinimapWidgets", "InterfacerMarkerIcon")
    if not rootDesc or not textDesc then return nil end
    local okR, root = pcall(function() return mainForm:CreateWidgetByDesc(rootDesc) end)
    if not okR or not root then return nil end
    pcall(function() mainForm:AddChild(root) end)
    pcall(function() root:SetName("IF_SparkRow") end)
    pcall(function() root:SetPriority(55) end)
    pcall(function() root:SetTransparentInput(true) end)
    pcall(function() root:SetClipContent(false) end)
    pcall(function() root:Show(false) end)

    local okN, name = pcall(function() return mainForm:CreateWidgetByDesc(textDesc) end)
    if not okN or not name then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    pcall(function() root:AddChild(name) end)
    pcall(function() name:SetName("IF_SparkNameText") end)
    pcall(function() name:SetPriority(10) end)
    pcall(function() name:SetTransparentInput(true) end)
    pcall(function() name:SetClipContent(false) end)
    pcall(function() name:Show(false) end)
    if not pcall(function() name:SetFormat(NAME_FMT) end) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local icon = nil
    if iconDesc then
        local okI, made = pcall(function() return mainForm:CreateWidgetByDesc(iconDesc) end)
        if okI and made then
            pcall(function() root:AddChild(made) end)
            pcall(function() made:SetName("IF_SparkClassIcon") end)
            pcall(function() made:SetPriority(10) end)
            pcall(function() made:SetTransparentInput(true) end)
            pcall(function() made:SetClipContent(false) end)
            pcall(function() made:Show(false) end)
            icon = made
        end
    end
    return { root = root, name = name, icon = icon, active = false, text = nil, tex = nil, cls = nil }
end

local function RowFor(index)
    local row = rows[index]
    if row and not (Alive(row.root) and Alive(row.name)) then
        rows[index] = nil
        row = nil
    end
    return row
end

local function EnsureRows(n)
    for i = 1, n do
        if not RowFor(i) then
            local made = BuildRow()
            if not made then return end
            rows[i] = made
        end
    end
end

local function HideRow(row)
    if not row or not row.active then return end
    row.active = false
    if Alive(row.root) then pcall(function() row.root:Show(false) end) end
    if Alive(row.name) then pcall(function() row.name:Show(false) end) end
    if Alive(row.icon) then pcall(function() row.icon:Show(false) end) end
end

local function HideAll()
    for i = 1, #rows do HideRow(rows[i]) end
    hiddenOnce = true
end

local function TextWidth(row)
    if not Alive(row.name) then return nil end
    local ok, x, y, sx, sy = pcall(function() return row.name:GetTextRect() end)
    if not ok then return nil end
    local w = tonumber(sx)
    if not w or w <= 0 then return nil end
    return w
end

local function ShowRow(row, px, py, target)
    local scr = ScreenSize()
    if not scr then return end
    local cx = (px + 1) * 0.5 * scr.x
    local cy = (py + 1) * 0.5 * scr.y

    pcall(function()
        row.root:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = cx, posY = cy - LIFT, sizeX = 2, sizeY = 2
        })
    end)

    if row.text ~= target.name then
        row.text = target.name
        pcall(function() row.name:SetVal("value", target.name) end)
        row.measured = nil
    end
    local measured = TextWidth(row)
    if measured then
        row.measured = measured
    else
        measured = row.measured or NAME_FALLBACK_W
    end
    local textW = math.min(measured, NAME_W)

    local hasIcon = (target.tex ~= nil) and Alive(row.icon)
    local totalW = hasIcon and (ICON_SIZE + ICON_GAP + textW) or textW
    local left = -totalW * 0.5

    if hasIcon then
        pcall(function()
            row.icon:SetPlacementPlain({
                alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
                posX = left, posY = -(ICON_SIZE * 0.5) - 2,
                sizeX = ICON_SIZE, sizeY = ICON_SIZE
            })
        end)

        if row.tex ~= target.tex then
            row.tex = target.tex
            pcall(function() row.icon:SetBackgroundTexture(target.tex) end)
        end
        if row.cls ~= target.cls then
            row.cls = target.cls
            pcall(function() row.icon:SetBackgroundColor(ClassTint(target.cls)) end)
        end
        local okV, vis = pcall(function() return row.icon:IsVisible() end)
        if not okV or not vis then pcall(function() row.icon:Show(true) end) end
        left = left + ICON_SIZE + ICON_GAP
    elseif Alive(row.icon) then
        pcall(function() row.icon:Show(false) end)
        row.tex, row.cls = nil, nil
    end

    row.w = textW
    pcall(function()
        row.name:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = left, posY = -(NAME_H * 0.5),
            sizeX = textW, sizeY = NAME_H
        })
    end)
    if not row.active then
        row.active = true
        pcall(function() row.root:Show(true) end)
        pcall(function() row.name:Show(true) end)
    end
end

local function Qualifies(id)
    if not (object and object.IsDead) then return false end
    local okDead, dead = pcall(object.IsDead, id)
    if not (okDead and dead == true) then return false end

    if not (object and object.IsFriend) then return false end
    local okF, friend = pcall(object.IsFriend, id)
    if not (okF and friend == true) then return false end

    if not (unit and unit.IsPlayer) then return false end
    local okP, isPlayer = pcall(unit.IsPlayer, id)
    return okP and isPlayer == true
end

function S.SPARK_Tick()
    if not On() then
        targets = {}
        return
    end

    local selfId = AvatarIdValue()
    local ids = {}
    if avatar and avatar.GetUnitList then
        local ok, list = pcall(avatar.GetUnitList)
        if ok and type(list) == "table" then
            for _, id in ipairs(list) do
                if id ~= selfId then ids[#ids + 1] = id end
            end
        end
    end

    local out = {}
    local n = 0
    for _, id in ipairs(ids) do
        if n >= MAX_ROWS then break end
        if Qualifies(id) then
            local nameWs, cls
            if object and object.GetName then
                local okN, ws = pcall(object.GetName, id)
                if okN and ws ~= nil then nameWs = ws end
            end
            if unit and unit.GetClass then
                local okC, info = pcall(unit.GetClass, id)
                if okC and type(info) == "table" and type(info.className) == "string" then
                    cls = info.className
                end
            end
            if nameWs ~= nil then
                n = n + 1

                out[n] = { id = id, name = nameWs, cls = cls, tex = ClassTexture(cls) }
            end
        end
    end
    targets = out

    EnsureRows(#out)
end

function S.SPARK_FrameStep()
    if not On() then
        if not hiddenOnce then HideAll() end
        return
    end
    hiddenOnce = false

    local now = NowMs()
    if now - (lastPoll or 0) < SPARK_MIN_STEP_MS then return end
    lastPoll = now

    local n = 0
    for i = 1, #targets do
        local t = targets[i]
        local px, py = SpotOf(t.id)
        if px then
            n = n + 1
            local row = RowFor(n)
            if row then ShowRow(row, px, py, t) end
        end
    end
    for i = n + 1, #rows do HideRow(rows[i]) end
end

function S.SPARK_Apply()
    lastPoll = -100000
    if not On() then
        targets = {}
        HideAll()
    else
        S.SPARK_Tick()
    end
end
