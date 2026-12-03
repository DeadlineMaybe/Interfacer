local S = Interfacer_S

S.MM_HEADER_H = 28
S.MM_HEADER_TOP = 0
S.MM_HOME_RIGHT = 0
S.MM_HEADER_W = 417
S.MM_HOME_GAP = 0.66
S.MM_HOME_H = 235
S.MM_ZONE_TOL = 90
S.MM_IDLE_MS = 150
S.MM_STEP_MS = 60

S.mm = {
    root = nil, circle = nil, square = nil,
    title = nil, nativeLocation = nil, nativeMazeIcon = nil, timer = nil, channelPlate = nil,
    header = nil, titleText = nil, timerMs = 0, timerFindMs = 0,
    attached = false,
    lastKey = nil, lastChangeMs = 0, frameMs = 0,
    lastZone = nil, lastSub = nil,
    nativePlateDone = nil,
    settingsClone = nil, settingsBgClone = nil,
    leaveClone = nil, leaveSize = nil,
    pinHooked = nil, btnPin = nil, squareDndReady = nil, userUnlocked = false,
    pinLeftPx = nil, pinTopPx = nil, settingsHooked = nil, settingsColored = nil,
    pinPending = nil,
    leaveNative = nil, leaveWant = nil, leaveWantMs = nil, leaveShown = nil,
    leaveFireAt = nil,
    leavePossible = nil, leaveApi = nil, leaveHost = nil, leaveNativePlacement = nil,
    dragOverlay = nil, controlsSensor = nil,
    hoverPin = nil, hoverSettings = nil, hoverMap = nil,
    hoverControls = nil, hoverControlsUntilMs = 0, hoverHooked = nil,
    wasHot = nil, lastSquareKey = nil,
    modItems = {}, modOrigPlacement = {}, modPlaced = {}, modContainerParent = nil, modHosted = nil,
    modRowMs = 0, modFindMs = 0,
    retryTick = 0,

    roundCircleHome = nil
}

local MM = S.mm

local RestoreNativeLeave

local LayoutModRow

local RestoreModRow

local RestoreTimer

local function Valid(w)
    if not w then return false end
    local ok, res = pcall(function() return w:IsValid() end)
    return ok and res == true
end
S.MM_Valid = Valid

local function Kill(w)
    if not Valid(w) then return end
    pcall(function() w:Show(false) end)
    pcall(function() w:DestroyWidget() end)
end
S.MM_Kill = Kill

local function FadeOf(w)
    if not Valid(w) then return 0 end
    local ok, f = pcall(function() return w:GetFade() end)
    if ok and type(f) == "number" then return f end
    return 0
end

local function ReadPlacement(w)
    if not Valid(w) then return nil end
    local ok, pl = pcall(function() return w:GetPlacementPlain() end)
    if not ok or type(pl) ~= "table" then return nil end
    return pl
end

local function ScreenRect()
    if mainForm then
        local ok, r = pcall(function() return mainForm:GetRealRect() end)
        if ok and type(r) == "table" and r.x2 then return r end
    end
    if Valid(MM.root) then
        local ok, r = pcall(function() return MM.root:GetRealRect() end)
        if ok and type(r) == "table" and r.x2 then return r end
    end
    return nil
end

local function UiScale()
    for _, w in ipairs({ MM.square, MM.circle, MM.root, mainForm }) do
        if Valid(w) then
            local okR, r = pcall(function() return w:GetRealRect() end)
            local pl = ReadPlacement(w)
            if okR and type(r) == "table" and type(r.x) == "number" and r.x > 1
                and pl and type(pl.sizeX) == "number" and pl.sizeX > 1 then
                local s = r.x / pl.sizeX
                if s > 0.2 and s < 8 then return s end
            end
        end
    end
    return 1
end
S.MM_UiScale = UiScale

local function CornerPlacement(sizeX, sizeY, topUnits)
    local r = ScreenRect()
    if not r or not Valid(MM.root) then return nil end
    local ok, rr = pcall(function() return MM.root:GetRealRect() end)
    if not ok or type(rr) ~= "table" or not rr.x1 then return nil end
    local s = UiScale()
    if s <= 0 then return nil end
    local leftPx = r.x2 - S.MM_HOME_RIGHT * s - sizeX * s
    local topPx = r.y1 + topUnits * s
    return {
        alignX = WIDGET_ALIGN_LOW_ABS, alignY = WIDGET_ALIGN_LOW_ABS,
        posX = leftPx - rr.x1, highPosX = 0,
        posY = topPx - rr.y1, highPosY = 0,
        sizeX = sizeX, sizeY = sizeY
    }
end

local function DockRect()
    local pl = CornerPlacement(S.MM_HEADER_W, S.MM_HOME_H,
        S.MM_HEADER_TOP + S.MM_HEADER_H + S.MM_HOME_GAP)
    if not pl then return nil end
    local ok, rr = pcall(function() return MM.root:GetRealRect() end)
    if not ok or type(rr) ~= "table" or not rr.x1 then return nil end
    local s = UiScale()
    local x1 = rr.x1 + pl.posX
    local y1 = rr.y1 + pl.posY
    return {
        x1 = x1,
        x2 = x1 + S.MM_HEADER_W * s,
        y1 = y1,
        y2 = y1 + S.MM_HOME_H * s
    }
end

function S.MM_Find()
    if not stateMainForm then return false end
    local root = stateMainForm:GetChildUnchecked("Minimap", false)
    if not root then
        local okCh, chs = pcall(function() return stateMainForm:GetNamedChildren() end)
        if okCh and type(chs) == "table" then
            for _, ch in pairs(chs) do
                local okN, nm = pcall(function() return ch:GetName() end)
                if okN and type(nm) == "string" and string.find(string.lower(nm), "minimap", 1, true) then
                    root = ch
                    break
                end
            end
        end
    end
    if not root then return false end
    MM.root = root
    pcall(function()
        root:SetPlacementPlain({
            alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH,
            posX = 0, highPosX = 0, posY = 0, highPosY = 0
        })
    end)
    pcall(function() root:SetClipContent(false) end)
    MM.circle = root:GetChildUnchecked("Circle", false)
    MM.square = root:GetChildUnchecked("Square", false)
    local title = root:GetChildUnchecked("Title", false)
    MM.title = title
    MM.nativeLocation, MM.nativeMazeIcon, MM.timer = nil, nil, nil
    if Valid(title) then
        MM.nativeLocation = title:GetChildUnchecked("Location", false)
        MM.nativeMazeIcon = title:GetChildUnchecked("MainMazeIcon", false)
        MM.timer = title:GetChildUnchecked("Timer", false)
    end
    return Valid(MM.circle) or Valid(MM.square)
end

local function DropNative()
    if RestoreNativeLeave then pcall(RestoreNativeLeave) end
    if RestoreModRow then pcall(RestoreModRow) end
    if RestoreTimer then pcall(RestoreTimer) end
    Kill(MM.dragOverlay)
    Kill(MM.controlsSensor)
    Kill(MM.settingsBgClone)
    MM.dragOverlay = nil
    MM.controlsSensor = nil
    MM.settingsBgClone = nil
    MM.root, MM.circle, MM.square = nil, nil, nil
    MM.title, MM.nativeLocation, MM.nativeMazeIcon = nil, nil, nil
    MM.channelPlate = nil
    MM.timer = nil
    MM.nativePlateDone = nil
    MM.btnPin = nil
    MM.squareDndReady = nil
    MM.hoverControls = nil
    MM.hoverControlsUntilMs = 0
    MM.lastKey = nil
    MM.lastZone, MM.lastSub = nil, nil

    MM.roundCircleHome = nil
end

local function BuildHeader()
    if not Valid(MM.root) or not mainForm then return false end
    local desc = S.GetAddonWidget("MinimapWidgets", "MinimapHeader")
    if not desc then return false end
    local ok, w = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not w then return false end
    if not pcall(function() MM.root:AddChild(w) end) then
        pcall(function() w:DestroyWidget() end)
        return false
    end
    w:SetName("InterfacerMinimapHeader")
    w:SetPriority(-10)
    w:SetTransparentInput(true)
    w:Show(true)
    MM.header = w
    MM.titleText = w:GetChildUnchecked("MinimapHeaderTitle", true)
    local line = w:GetChildUnchecked("MinimapHeaderLine", true)
    local diamond = w:GetChildUnchecked("MinimapHeaderDiamond", true)
    if MM.titleText then MM.titleText:SetTransparentInput(true) end
    if line then line:SetTransparentInput(true) end
    if diamond then diamond:SetTransparentInput(true) end
    return true
end

local function PlaceHeader()
    local h = MM.header
    if not Valid(h) then return end
    local pl = CornerPlacement(S.MM_HEADER_W, S.MM_HEADER_H, S.MM_HEADER_TOP)
    if not pl then return end
    h:SetPlacementPlain(pl)
end

function S.MM_UpdateTitle(force)
    if not Valid(MM.titleText) then return end
    if not (cartographer and cartographer.GetCurrentZoneInfo) then return end
    local ok, info = pcall(function() return cartographer.GetCurrentZoneInfo() end)
    if not ok or type(info) ~= "table" then return end
    local zoneName, subZone = info.zoneName, info.subZoneName
    if not force and zoneName == MM.lastZone and subZone == MM.lastSub then return end
    MM.lastZone, MM.lastSub = zoneName, subZone
    local text = zoneName
    if subZone and userMods and userMods.FromWString then
        local okS, plain = pcall(function() return userMods.FromWString(subZone) end)
        if okS and type(plain) == "string" and string.len(plain) > 0 then text = subZone end
    end
    if text then
        pcall(function() MM.titleText:SetVal("value", text) end)
    end
end

local function HideNativePlate()
    local t = MM.title
    if not Valid(t) then return end
    if not MM.nativePlateDone then
        local okH, hasBg = pcall(function() return t:HasBackground() end)
        if okH and hasBg then
            pcall(function() t:SetBackgroundColor({ r = 0, g = 0, b = 0, a = 0 }) end)
        end
        MM.nativePlateDone = true
    end
    for _, w in ipairs({ MM.nativeLocation, MM.nativeMazeIcon }) do
        if Valid(w) then
            local ok, vis = pcall(function() return w:IsVisible() end)
            if not ok or vis then pcall(function() w:Show(false) end) end
        end
    end
end

local function PlaceNativeTitle()
    local t = MM.title
    if not Valid(t) then return end
    local pl = CornerPlacement(S.MM_HEADER_W, S.MM_HEADER_H, S.MM_HEADER_TOP)
    if not pl then return end
    local ok, cur = pcall(function() return t:GetPlacementPlain() end)
    if ok and type(cur) == "table"
        and math.abs(cur.posX - pl.posX) < 1
        and math.abs(cur.posY - pl.posY) < 1
        and math.abs(cur.sizeX - pl.sizeX) < 1
        and math.abs(cur.sizeY - pl.sizeY) < 1 then
        return
    end
    pcall(function() t:SetPlacementPlain(pl) end)
end

local function SetResizeHandles(show)
    if not Valid(MM.square) then return end
    local controls = MM.square:GetChildUnchecked("Controls", false)
    if not Valid(controls) then return end
    for _, name in ipairs({ "Resize", "ResizeLeft" }) do
        local grip = controls:GetChildUnchecked(name, false)
        if Valid(grip) then pcall(function() grip:Show(show) end) end
    end
end

local CTRL_COLUMN = {
    "BtnShowMap", "BtnPin", "BtnDetectors", "BtnZoomOut", "BtnZoomIn",
}

local CTRL_INSET = 12
local CTRL_MARGIN = 5
local CTRL_TOP = 6.33
local CTRL_SIZE = 25
local CTRL_STEP = 28

local CLONE_PRIO = 300

local function FindNativeChild(formName, childName)
    if not stateMainForm then return nil end
    local w = stateMainForm:GetChildUnchecked(formName, false)
    if not Valid(w) then return nil end
    local ch = w:GetChildUnchecked(childName, false) or w:GetChildUnchecked(childName, true)
    if Valid(ch) then return ch end
    return nil
end

local function NativeDesc(formName, path)
    if not stateMainForm then return nil end
    local w = stateMainForm:GetChildUnchecked(formName, false)
    if not Valid(w) then return nil end
    for _, name in ipairs(path) do
        w = w:GetChildUnchecked(name, false) or w:GetChildUnchecked(name, true)
        if not Valid(w) then return nil end
    end
    local ok, desc = pcall(function() return w:GetWidgetDesc() end)
    if ok and desc then return desc end
    return nil
end

local function CloneInto(parent, desc, name)
    if not Valid(parent) or not desc then return nil end
    local ok, w = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Valid(w) then return nil end
    if not pcall(function() parent:AddChild(w) end) then
        pcall(function() w:DestroyWidget() end)
        return nil
    end
    pcall(function() w:SetName(name) end)
    pcall(function() w:SetPriority(CLONE_PRIO) end)
    pcall(function() w:Show(true) end)
    return w
end

local function IsWidget(params, name, handle)
    if not params then return false end
    local okS, sender = pcall(function() return params.sender end)
    if okS and sender == name then return true end
    if not Valid(params.widget) then return false end
    local okN, got = pcall(function() return params.widget:GetName() end)
    if okN and got == name then return true end
    return handle ~= nil and params.widget == handle
end

local function ApplyVariantToWidget(w, want)
    if not Valid(w) or not w.GetVariantCount then return false end
    local okC, cnt = pcall(function() return w:GetVariantCount() end)
    if okC and type(cnt) == "number" and cnt >= 2 then
        local okV, cur = pcall(function() return w:GetVariant() end)
        if not okV or cur ~= want then
            pcall(function() w:SetVariant(want) end)
        end
        return true
    end
    return false
end

local function SyncPinVariant()
    if not Valid(MM.btnPin) then return end
    local want = MM.attached and 1 or 0
    if not ApplyVariantToWidget(MM.btnPin, want) and MM.btnPin.GetNamedChildren then
        local okCh, chs = pcall(function() return MM.btnPin:GetNamedChildren() end)
        if okCh and type(chs) == "table" then
            for _, ch in pairs(chs) do
                if ApplyVariantToWidget(ch, want) then break end
            end
        end
    end
end

local function EnsureDragOverlay()
    local sq = MM.square
    if not Valid(sq) or not mainForm then return nil end
    if Valid(MM.dragOverlay) then return MM.dragOverlay end
    local desc = S.GetAddonWidget("LibGUI_Main", "ContainerBase")
              or S.GetAddonWidget("LibGUI_Main", "ControlCheckBox")
    if not desc then return nil end
    local ok, ov = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Valid(ov) then return nil end
    if not pcall(function() sq:AddChild(ov) end) then
        pcall(function() ov:DestroyWidget() end)
        return nil
    end
    pcall(function() ov:SetName("IF_MinimapDragOverlay") end)
    local lbl = ov:GetChildUnchecked("Label", false)
    local btn = ov:GetChildUnchecked("Button", false)
    if Valid(lbl) then pcall(function() lbl:Show(false) end) end
    if Valid(btn) then pcall(function() btn:Show(false) end) end
    pcall(function()
        ov:SetPlacementPlain({
            alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH,
            posX = 14, highPosX = 46, posY = 14, highPosY = 14
        })
    end)
    if ov.SetPickChildrenOnly then
        pcall(function() ov:SetPickChildrenOnly(false) end)
    end
    pcall(function() ov:SetPriority(200) end)
    pcall(function() ov:SetFade(0.01) end)
    pcall(function() ov:SetTransparentInput(false) end)
    pcall(function() ov:Show(false) end)
    MM.dragOverlay = ov
    return ov
end

local function SetSquareDragEnabled(canDrag)
    local sq = MM.square
    if not Valid(sq) then return end
    local okS, st = pcall(function() return sq:GetDNDState() end)
    if okS and st ~= DND_STATE_NOT_REGISTERED then
        pcall(function() sq:DNDEnable(false) end)
    end
    local mapW = sq:GetChildUnchecked("Map", false)
    if Valid(mapW) then
        local okM, mst = pcall(function() return mapW:GetDNDState() end)
        if okM and mst ~= DND_STATE_NOT_REGISTERED then
            pcall(function() mapW:DNDEnable(false) end)
        end

        pcall(function() mapW:SetTransparentInput(false) end)
    end
    local ov = EnsureDragOverlay()
    if Valid(ov) then
        if not MM.squareDndReady then
            MM.squareDndReady = true
            if DnD and DnD.Init then
                pcall(function() DnD.Init(sq, ov, false) end)
            end
        end
        if DnD and DnD.Enable then
            pcall(function() DnD.Enable(sq, canDrag) end)
        end
        pcall(function() ov:DNDEnable(canDrag) end)
        pcall(function() ov:SetTransparentInput(not canDrag) end)
        pcall(function() ov:Show(canDrag) end)
    else
        if DnD and DnD.Enable then
            pcall(function() DnD.Enable(sq, canDrag) end)
        end
        pcall(function() sq:DNDEnable(canDrag) end)
    end
end

local function HookPin()
    if MM.pinHooked then return end
    MM.pinHooked = true
    pcall(function()
        common.RegisterReactionHandler(function(params)
            if params and params.active == false then return end
            if not IsWidget(params, "BtnPin", MM.btnPin) then return end
            MM.pinPending = not MM.attached
        end, "pin_pressed")
    end)
end

local function BuildSettings(host)
    if not Valid(MM.settingsClone) then
        MM.settingsClone = CloneInto(host,
            NativeDesc("ActionbarControls", { "Settings" }), "IF_Settings")
        if not Valid(MM.settingsClone) then return end
        pcall(function() MM.settingsClone:SetVariant(0) end)
        pcall(function() MM.settingsClone:SetFade(1) end)
    end

    if not MM.settingsHooked then
        MM.settingsHooked = true
        pcall(function()
            common.RegisterReactionHandler(function(params)
                if params and params.active == false then return end
                if not IsWidget(params, "IF_Settings", MM.settingsClone) then return end
                if S.ToggleMainSettingsWindow then S.ToggleMainSettingsWindow() end
            end, "setting_pressed")
        end)
    end
end

local function MeasureLeave(w, s)
    if not Valid(w) or s <= 0 then return nil end
    local okR, r = pcall(function() return w:GetRealRect() end)
    if okR and type(r) == "table" and type(r.x) == "number"
        and r.x > 1 and r.y > 1 then
        return { w = r.x / s / 2, h = r.y / s / 2 }
    end
    return nil
end

local function FindNativeLeave()
    if not stateMainForm then return nil end
    for _, formName in ipairs({ "InstanceModifiers", "InstanceModifier" }) do
        local form = stateMainForm:GetChildUnchecked(formName, false)
        local main = Valid(form) and form:GetChildUnchecked("Main", false)
        local w = Valid(main) and main:GetChildUnchecked("Leave", false) or nil
        if Valid(w) then return w, formName end
    end
    return nil
end

local function BuildLeave(host)
    if Valid(MM.leaveClone) then return end
    if not Valid(host) then return end
    local native, formName = FindNativeLeave()
    if not Valid(native) then return end
    local s = UiScale()
    local base = MeasureLeave(native, s)

    MM.leaveNativePlacement = ReadPlacement(native)
    if not pcall(function() host:AddChild(native) end) then
        return
    end
    MM.leaveNative = native
    MM.leaveNativeForm = formName
    MM.leaveClone = native
    if base then
        MM.leaveSize = { w = base.w * 1.5, h = base.h * 1.5 }
    end
    pcall(function() native:SetPriority(CLONE_PRIO) end)
    pcall(function() native:SetTransparentInput(false) end)
    pcall(function() native:Show(true) end)
    pcall(function() native:SetFade(1) end)
    MM.leaveShown, MM.leaveWant, MM.leaveWantMs = nil, nil, nil
end

local function PlaceAt(w, leftPx, topPx, originPx, s, sizeX, sizeY)
    local target = {
        alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
        posX = (leftPx - originPx.x) / s,
        posY = (topPx - originPx.y) / s,
        sizeX = sizeX, sizeY = sizeY
    }
    local cur = ReadPlacement(w)
    if cur and type(cur.posX) == "number" and type(cur.posY) == "number"
        and math.abs(cur.posX - target.posX) <= 0.5
        and math.abs(cur.posY - target.posY) <= 0.5
        and type(cur.sizeX) == "number"
        and math.abs(cur.sizeX - target.sizeX) <= 0.5
        and math.abs((cur.sizeY or 0) - target.sizeY) <= 0.5 then
        return
    end
    pcall(function() w:SetPlacementPlain(target) end)
end

RestoreNativeLeave = function()
    local w = MM.leaveClone
    local placement = MM.leaveNativePlacement
    MM.leaveClone, MM.leaveHost = nil, nil
    MM.leaveShown, MM.leaveWant, MM.leaveWantMs = nil, nil, nil
    MM.leavePossible = nil
    MM.leaveNativePlacement = nil
    if not Valid(w) then return end
    pcall(function() w:Show(true) end)
    pcall(function() w:SetFade(1) end)
    local formName = MM.leaveNativeForm
    if not formName or not stateMainForm then return end
    local form = stateMainForm:GetChildUnchecked(formName, false)
    local main = Valid(form) and form:GetChildUnchecked("Main", false) or nil
    if not Valid(main) then return end
    pcall(function() main:AddChild(w) end)
    if placement then
        pcall(function() w:SetPlacementPlain(placement) end)
    else
        pcall(function() w:UpdatePlacement() end)
    end
end
MM.RestoreLeave = RestoreNativeLeave

local function PlaceRow(w, leftPx, topPx, originPx, s, wUnits)
    PlaceAt(w, leftPx, topPx, originPx, s, wUnits, CTRL_SIZE)
end

local SETTINGS_GOLD_FG = { r = 1.0, g = 0.80, b = 0.28, a = 1.0 }
local SETTINGS_AMBER_TINT = { r = 1.0, g = 0.38, b = 0.08, a = 1.0 }
local TRANSPARENT_COLOR = { r = 0.0, g = 0.0, b = 0.0, a = 0.0 }
local FILL_FULL = { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 0, highPosX = 0, posY = 0, highPosY = 0 }

local function BuildSettingsBg(host)
    if Valid(MM.settingsBgClone) then return MM.settingsBgClone end
    local refBtn = host:GetChildUnchecked("BtnDetectors", false)
                or host:GetChildUnchecked("BtnShowMap", false)
    if not Valid(refBtn) then return nil end
    local ok, desc = pcall(function() return refBtn:GetWidgetDesc() end)
    if not ok or not desc then return nil end
    local bg = CloneInto(host, desc, "IF_SettingsBg")
    if not Valid(bg) then return nil end
    pcall(function() bg:SetPriority(CLONE_PRIO - 1) end)
    pcall(function() bg:SetTransparentInput(true) end)
    pcall(function() bg:SetForegroundColor(TRANSPARENT_COLOR) end)
    if bg.SetForegroundTexture then
        pcall(function() bg:SetForegroundTexture(nil) end)
    end
    MM.settingsBgClone = bg
    return bg
end

local function StyleSettingsButton(w, depth)
    if not Valid(w) or (depth and depth > 4) then return end
    local d = (depth or 0) + 1
    local okB, hasBg = pcall(function() return w:HasBackground() end)
    if okB and hasBg then
        pcall(function() w:SetBackgroundColor(TRANSPARENT_COLOR) end)
        pcall(function() w:SetForegroundColor(SETTINGS_GOLD_FG) end)
    else
        pcall(function() w:SetForegroundColor(SETTINGS_AMBER_TINT) end)
        pcall(function() w:SetBackgroundColor(SETTINGS_AMBER_TINT) end)
    end
    if d > 1 and w.SetPlacementPlain then
        pcall(function() w:SetPlacementPlain(FILL_FULL) end)
    end
    if w.GetNamedChildren then
        local okC, chs = pcall(function() return w:GetNamedChildren() end)
        if okC and type(chs) == "table" then
            for _, ch in pairs(chs) do
                StyleSettingsButton(ch, d)
            end
        end
    end
end

local function PlaceAtSmart(w, leftPx, topPx, originPx, s, sizeX, sizeY)
    local okR, r = pcall(function() return w:GetRealRect() end)
    if okR and type(r) == "table" and type(r.x1) == "number"
        and math.abs(r.x1 - leftPx) <= 1 and math.abs(r.y1 - topPx) <= 1
        and math.abs(r.x - sizeX * s) <= 1 and math.abs(r.y - sizeY * s) <= 1 then
        return
    end
    pcall(function()
        w:SetSmartPlacementPlain({
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = (leftPx - originPx.x) / s,
            posY = (topPx - originPx.y) / s,
            sizeX = sizeX, sizeY = sizeY
        })
    end)
end

local COLUMN_SHOW_MS = 120
local COLUMN_HIDE_MS = 250
local CONTROLS_HOVER_GRACE_MS = 260

local function HoverActive(now)
    local t = now or (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if MM.hoverControls == true or (MM.hoverControlsUntilMs and t < MM.hoverControlsUntilMs) then
        return true
    end
    return MM.hoverMap == true or MM.hoverPin == true or MM.hoverSettings == true
end

local function ColumnShow(controls)
    local okV, vis = pcall(function() return controls:IsVisible() end)
    if okV and vis == true and FadeOf(controls) >= 0.98 then return end
    pcall(function() controls:FinishAllEffects() end)
    pcall(function() controls:Show(true) end)
    pcall(function()
        controls:PlayFadeEffectSequence({ { nil, 1, COLUMN_SHOW_MS }, showOnStart = true })
    end)
end

local function ColumnHide(controls)
    pcall(function() controls:FinishAllEffects() end)
    pcall(function()
        controls:PlayFadeEffectSequence({ { nil, 0, COLUMN_HIDE_MS }, hideOnFinish = true })
    end)
end

local function KeepColumnVisible(now)
    if not Valid(MM.square) then return end
    local controls = MM.square:GetChildUnchecked("Controls", false)
    if not Valid(controls) then return end

    if HoverActive(now) then
        MM.wasHot = true
        ColumnShow(controls)
    elseif MM.wasHot then
        MM.wasHot = false
        if MM.hoverMap ~= true then ColumnHide(controls) end
    end
end

local function EnsureControlsSensor(controls)
    if not Valid(controls) or not mainForm then return nil end
    if Valid(MM.controlsSensor) then return MM.controlsSensor end
    local desc = S.GetAddonWidget("LibGUI_Main", "HoverSensor")
    if not desc then return nil end
    local ok, sens = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Valid(sens) then return nil end
    if not pcall(function() controls:AddChild(sens) end) then
        pcall(function() sens:DestroyWidget() end)
        return nil
    end
    pcall(function() sens:SetName("MM_ControlsSensor") end)
    if sens.SetPickChildrenOnly then
        pcall(function() sens:SetPickChildrenOnly(false) end)
    end
    pcall(function() sens:SetPriority(1) end)
    pcall(function() sens:SetFade(1.0) end)
    pcall(function() sens:SetTransparentInput(true) end)
    pcall(function() sens:Show(true) end)
    MM.controlsSensor = sens
    return sens
end

local function HookHover()
    if MM.hoverHooked then return end
    MM.hoverHooked = true
    local function bind(reaction, name, handleGetter, field)
        pcall(function()
            common.RegisterReactionHandler(function(params)
                local handle = handleGetter and handleGetter() or nil
                if not IsWidget(params, name, handle) then return end
                local active = params.active ~= false
                MM[field] = active
                if not active and common and common.GetAbsTimeMs then
                    MM.hoverControlsUntilMs = common.GetAbsTimeMs() + CONTROLS_HOVER_GRACE_MS
                end
            end, reaction)
        end)
    end
    bind("pin_over", "BtnPin", function() return MM.btnPin end, "hoverPin")
    bind("setting_over", "IF_Settings", function() return MM.settingsClone end, "hoverSettings")

    pcall(function()
        common.RegisterReactionHandler(function(params)
            if not params then return end
            if not IsWidget(params, "MM_ControlsSensor", MM.controlsSensor) then return end
            local active = params.active == true
            MM.hoverControls = active
            if common and common.GetAbsTimeMs then
                MM.hoverControlsUntilMs = common.GetAbsTimeMs() + CONTROLS_HOVER_GRACE_MS
            end
        end, "hpm_panel_hover")
    end)

    pcall(function()
        common.RegisterReactionHandler(function(params)
            if not params then return end
            MM.hoverMap = params.active ~= false
        end, "show_controls")
    end)
end

local function NativeFormVisible()
    local formName = MM.leaveNativeForm
    if not formName or not stateMainForm then return true end
    local form = stateMainForm:GetChildUnchecked(formName, false)
    if not Valid(form) then return false end
    local ok, vis = pcall(function() return form:IsVisible() end)
    if not ok then return true end
    return vis == true
end

local function MinimapShown()
    local sq = MM.square
    if not Valid(sq) then return false end
    local okV, vis = pcall(function() return sq:IsVisibleEx() end)
    if not okV then okV, vis = pcall(function() return sq:IsVisible() end) end
    if okV and vis ~= true then return false end
    local okF, fade = pcall(function() return sq:GetFade() end)
    if okF and type(fade) == "number" and fade < 0.5 then return false end
    return true
end

local LEAVE_CORNER_INSET = 14
local LEAVE_CORNER_TOP = 2
local LEAVE_CORNER_PRIO = 4800

local function CornerLeavePlacement(host, sizeX, sizeY)
    local r = ScreenRect()
    if not r or not Valid(host) then return nil end
    local ok, hr = pcall(function() return host:GetRealRect() end)
    if not ok or type(hr) ~= "table" or type(hr.x1) ~= "number" then return nil end
    local s = UiScale()
    if s <= 0 then return nil end
    local leftPx = r.x2 - (S.MM_HOME_RIGHT + S.MM_HEADER_W) * s + LEAVE_CORNER_INSET * s
    local topPx = r.y1 + (S.MM_HEADER_TOP + S.MM_HEADER_H + LEAVE_CORNER_TOP) * s
    return {
        alignX = WIDGET_ALIGN_LOW_ABS, alignY = WIDGET_ALIGN_LOW_ABS,
        posX = leftPx - hr.x1, highPosX = 0,
        posY = topPx - hr.y1, highPosY = 0,
        sizeX = sizeX, sizeY = sizeY
    }
end

local function LayoutLeave()
    local w = MM.leaveClone
    if not Valid(w) then return end
    local s = UiScale()
    if s <= 0 then return end
    local size = MM.leaveSize
    local wUnits = size and size.w or 32
    local hUnits = size and size.h or 9.5
    local onMap = MinimapShown()

    local host = onMap and MM.square or (mainForm or MM.root)
    if not Valid(host) then return end
    local mode = onMap and "map" or "corner"
    if MM.leaveHost ~= mode then
        MM.leaveHost = mode
        pcall(function() host:AddChild(w) end)
        pcall(function() w:SetPriority(onMap and CLONE_PRIO or LEAVE_CORNER_PRIO) end)
        pcall(function() w:SetTransparentInput(false) end)
    end
    if onMap then
        local okR, sr = pcall(function() return MM.square:GetRealRect() end)
        if not okR or type(sr) ~= "table" or type(sr.x1) ~= "number" then return end
        local leftPx = sr.x1 + (CTRL_INSET + CTRL_MARGIN) * s
        local topPx = sr.y2 - (CTRL_INSET + CTRL_MARGIN) * s - hUnits * s
        PlaceAtSmart(w, leftPx, topPx, { x = sr.x1, y = sr.y1 }, s, wUnits, hUnits)
        return
    end
    local pl = CornerLeavePlacement(host, wUnits, hUnits)
    if not pl then return end
    local ok, cur = pcall(function() return w:GetPlacementPlain() end)
    if ok and type(cur) == "table"
        and math.abs((cur.posX or 0) - pl.posX) < 1
        and math.abs((cur.posY or 0) - pl.posY) < 1
        and math.abs((cur.sizeX or 0) - pl.sizeX) < 0.5
        and math.abs((cur.sizeY or 0) - pl.sizeY) < 0.5
        and cur.alignX == pl.alignX and cur.alignY == pl.alignY then
        return
    end
    pcall(function() w:SetPlacementPlain(pl) end)
end

local function LeaveApi()
    if MM.leaveApi then return MM.leaveApi end
    local api = {}
    local okP, pdl = pcall(function() return proceduralDungeonLib end)
    api.pdl = okP and pdl or nil
    local okS, lib = pcall(function() return spellLib end)
    api.spell = okS and lib or nil
    local okM, mmLib = pcall(function() return matchMaking end)
    api.match = okM and mmLib or nil
    MM.leaveApi = api
    return api
end

local function WidgetEnabled(w)
    if not Valid(w) then return nil end
    local ok, en = pcall(function() return w:IsEnabled() end)
    if ok and type(en) == "boolean" then return en end
    return nil
end

local function LeavePossible(w)
    local api = LeaveApi()
    local pdl = api.pdl
    if type(pdl) == "table" and type(pdl.IsExist) == "function" then
        local okE, exist = pcall(pdl.IsExist)
        if okE then
            if exist then
                local okG, spell = pcall(pdl.GetEscapeSpell)
                if not okG or spell == nil then return false end
                local lib = api.spell
                if type(lib) == "table" and type(lib.CanRunAvatar) == "function" then
                    local okC, can = pcall(lib.CanRunAvatar, spell)
                    if okC and type(can) == "boolean" then return can end
                end
                local en = WidgetEnabled(w)
                return en ~= false
            end

            local mmLib = api.match
            if type(mmLib) == "table" and type(mmLib.GetCurrentBattleInfo) == "function" then
                local okB, info = pcall(mmLib.GetCurrentBattleInfo)
                if okB and type(info) == "table" and type(info.allowQuickExit) == "boolean" then
                    return info.allowQuickExit
                end
            end
            return false
        end
    end

    return NativeFormVisible()
end

local function NativeLeaveVisible()
    local w = MM.leaveClone
    if not Valid(w) then
        w = FindNativeLeave()
        if Valid(w) then MM.leaveClone = w end
    end
    if not Valid(w) then return false end

    return MM.leavePossible == true
end

local LEAVE_SETTLE_MS = 500

local function ApplyLeaveShown(want)
    MM.leaveShown = want
    local w = MM.leaveClone
    if not Valid(w) then return end
    pcall(function() w:Show(want) end)
    if want then
        pcall(function() w:SetFade(1) end)
        MM.lastSquareKey = nil
    end
end

local function GuardLeave(now)
    if not Valid(MM.leaveClone) then return end
    local want = NativeLeaveVisible()
    if MM.leaveShown == nil then
        MM.leaveWant, MM.leaveWantMs = want, now
        ApplyLeaveShown(want)
        return
    end
    if want ~= MM.leaveWant then
        MM.leaveWant, MM.leaveWantMs = want, now
        return
    end
    if (now - (MM.leaveWantMs or 0)) < LEAVE_SETTLE_MS then return end
    if MM.leaveShown ~= want then ApplyLeaveShown(want) end
end

local MOD_ROW_GAP = 6
local MOD_ROW_TOP = 4
local MOD_ROW_EDGE = 4
local MOD_ROW_STEP_MS = 50

local BUFF_SLOT_GAP = 2

local MOD_ICON_UNITS = 44

local MOD_ROW_ITEMS = { "container", "buffs", "counter" }

local function WidgetRectPx(w)
    if not Valid(w) then return nil end
    local ok, r = pcall(function() return w:GetRealRect() end)
    if not ok or type(r) ~= "table" or type(r.x1) ~= "number" then return nil end
    return r
end

local function WidgetShown(w)
    if not Valid(w) then return false end
    local ok, vis = pcall(function() return w:IsVisible() end)
    return ok and vis == true
end

local function SelectParent(w)
    if not Valid(w) then return nil end
    local ok, par = pcall(function() return w:GetParent() end)
    if ok and Valid(par) then return par end
    return nil
end

local function RestorePlacement(w, key)
    local pl = MM.modOrigPlacement[key]
    MM.modOrigPlacement[key] = nil
    MM.modPlaced[key] = nil
    if not (Valid(w) and pl) then return end
    pcall(function() w:SetPlacementPlain(pl) end)
end

local function RestoreModItem(key)
    RestorePlacement(MM.modItems[key], key)
end

local MOD_ROW_FORMS = { "InstanceModifiers", "InstanceModifier", "Buffs", "Minimap" }

local function AddonForm(name)
    if common and common.GetAddonMainForm then
        local ok, form = pcall(function() return common.GetAddonMainForm(name) end)
        if ok and Valid(form) then return form end
    end
    if stateMainForm then
        local form = stateMainForm:GetChildUnchecked(name, false)
        if Valid(form) then return form end
    end
    return nil
end

local function ChildrenOf(w)
    local ok, chs = pcall(function() return w:GetNamedChildren() end)
    if ok and type(chs) == "table" then return chs end
    return nil
end

local function NameHasSuffix(name, want)
    if type(name) ~= "string" then return false end
    return #name >= #want and name:sub(#name - #want + 1) == want
end

local function NameIs(name, want)
    if type(name) ~= "string" then return false end
    return name == want or NameHasSuffix(name, want)
end

local function FormNodes(form, depth)
    local out, queue, head = {}, nil, 1
    if not Valid(form) then return out end
    queue = { { form, 0 } }
    while head <= #queue and #out < 400 do
        local node = queue[head]
        head = head + 1
        local w, d = node[1], node[2]
        local okN, nm = pcall(function() return w:GetName() end)
        out[#out + 1] = { w = w, name = okN and nm or nil }
        if d < depth then
            local chs = ChildrenOf(w)
            if chs then
                for _, ch in ipairs(chs) do
                    if Valid(ch) then queue[#queue + 1] = { ch, d + 1 } end
                end
            end
        end
    end
    return out
end

local function FindByName(nodes, want)
    for _, node in ipairs(nodes) do
        if node.name == want then return node.w end
    end
    for _, node in ipairs(nodes) do
        if NameIs(node.name, want) then return node.w end
    end
    return nil
end

local function FindModifiersHolder(nodes)
    local byName = FindByName(nodes, "ModifiersContainer")
    if Valid(byName) then return byName end
    local counts, best, bestCount = {}, nil, 0
    for _, node in ipairs(nodes) do
        if NameHasSuffix(node.name, "InstanceModifier") then
            local par = SelectParent(node.w)
            if Valid(par) then counts[par] = (counts[par] or 0) + 1 end
        end
    end
    for par, n in pairs(counts) do
        if n > bestCount then best, bestCount = par, n end
    end
    return best
end

local function FindByGlobalName(want)
    if not stateMainForm then return nil end
    local ok, w = pcall(function() return stateMainForm:GetChildUnchecked(want, true) end)
    if ok and Valid(w) then return w end
    return nil
end

local function FindModChild(want)
    local direct = FindByGlobalName(want)
    if Valid(direct) then return direct end
    for _, formName in ipairs(MOD_ROW_FORMS) do
        local nodes = FormNodes(AddonForm(formName), 5)
        local w = nil
        if want == "ModifiersContainer" then
            w = FindModifiersHolder(nodes)
        else
            w = FindByName(nodes, want)
        end
        if Valid(w) then return w end
    end
    return nil
end

local function FindImportantBuff()
    local direct = FindByGlobalName("ImportantBuff")
    if Valid(direct) then return direct end
    return FindByName(FormNodes(AddonForm("Buffs"), 4), "ImportantBuff")
end

local function UnclipChain(w)
    local cur = w
    for _ = 1, 5 do
        if not Valid(cur) then return end
        pcall(function() cur:SetClipContent(false) end)
        cur = SelectParent(cur)
    end
end

local MOD_ITEM_PICTURES = { "Icon", "Difficult", "Blink", "Countdown" }

local function PickChildrenOnly(w)
    if not Valid(w) or not w.SetPickChildrenOnly then return end
    local ok, cur = pcall(function() return w:GetPickChildrenOnly() end)
    if ok and cur == true then return end
    pcall(function() w:SetPickChildrenOnly(true) end)
end

local function TransparentInput(w)
    if not Valid(w) or not w.SetTransparentInput then return end
    local ok, cur = pcall(function() return w:GetTransparentInput() end)
    if ok and cur == true then return end
    pcall(function() w:SetTransparentInput(true) end)
end

local function ItemHoverable(item, depth)
    if not Valid(item) then return end
    PickChildrenOnly(item)
    local chs = ChildrenOf(item)
    if not chs then return end
    local found = false
    for _, ch in ipairs(chs) do
        local okN, name = pcall(function() return ch:GetName() end)
        if okN and type(name) == "string" then
            for _, want in ipairs(MOD_ITEM_PICTURES) do
                if NameIs(name, want) then
                    TransparentInput(ch)
                    found = true
                    break
                end
            end
        end
    end
    if found or depth >= 2 then return end
    for _, ch in ipairs(chs) do ItemHoverable(ch, depth + 1) end
end

local function EnableRowHover(container)
    if not Valid(container) then return end
    PickChildrenOnly(container)
    local chs = ChildrenOf(container)
    if not chs then return end
    for _, ch in ipairs(chs) do ItemHoverable(ch, 1) end
end

local function HostModContainer(w)
    if not Valid(w) or not mainForm then return end
    local par = SelectParent(w)
    if par ~= mainForm then
        if not MM.modContainerParent then MM.modContainerParent = par end
        if not pcall(function() mainForm:AddChild(w) end) then return end
    end

    if MM.modHosted ~= w then
        MM.modHosted = w
        pcall(function() w:SetTransparentInput(false) end)
        pcall(function() w:SetPriority(CLONE_PRIO) end)
    end

    local chs = ChildrenOf(w)
    local filled = false
    if chs then
        for _, ch in ipairs(chs) do
            local r = WidgetRectPx(ch)
            if r and (r.x2 - r.x1) > 1 then
                filled = true
                break
            end
        end
    end
    if filled then
        pcall(function() w:Show(true) end)
        pcall(function() w:SetFade(1) end)
    end
end

local function UnhostModContainer()
    local w = MM.modItems.container
    local par = MM.modContainerParent
    MM.modContainerParent = nil
    MM.modHosted = nil
    if not (Valid(w) and Valid(par)) then return end
    pcall(function() par:AddChild(w) end)
end

local function TrackModItem(key, w)
    if w == MM.modItems[key] then return end

    if key == "container" then UnhostModContainer() end
    MM.modItems[key] = w
    MM.modOrigPlacement[key] = nil
    MM.modPlaced[key] = nil
    if Valid(w) then UnclipChain(w) end
end

local MOD_FIND_MS = 500
local function EnsureModRow()
    local have = Valid(MM.modItems.container) and Valid(MM.modItems.counter)
        and Valid(MM.modItems.buffs)
    if not have then
        local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
        if now > 0 and (now - MM.modFindMs) < MOD_FIND_MS then return end
        MM.modFindMs = now

        local w = MM.modItems.container
        if not Valid(w) then w = FindModChild("ModifiersContainer") end
        TrackModItem("container", w)
        HostModContainer(w)
        w = MM.modItems.counter
        if not Valid(w) then w = FindModChild("Counter") end
        TrackModItem("counter", w)
        w = MM.modItems.buffs
        if not Valid(w) then w = FindImportantBuff() end
        TrackModItem("buffs", w)
    end

    if Valid(MM.modItems.container) then
        HostModContainer(MM.modItems.container)
        EnableRowHover(MM.modItems.container)
    end
end

local function BoxOf(w)
    local r = WidgetRectPx(w)
    if not r then return nil end
    local b = { left = r.x1, top = r.y1, right = r.x2, bottom = r.y2 }
    if (b.right - b.left) <= 1 or (b.bottom - b.top) <= 1 then
        local chs = ChildrenOf(w)
        if chs then
            for _, ch in ipairs(chs) do
                local cr = WidgetRectPx(ch)
                if cr and (cr.x2 - cr.x1) > 1 then
                    if cr.x1 < b.left then b.left = cr.x1 end
                    if cr.y1 < b.top then b.top = cr.y1 end
                    if cr.x2 > b.right then b.right = cr.x2 end
                    if cr.y2 > b.bottom then b.bottom = cr.y2 end
                end
            end
        end
    end
    b.w, b.h = b.right - b.left, b.bottom - b.top
    return b
end

local function IconSizeUnits(w)
    if not Valid(w) then return nil end
    local s = UiScale()
    if s <= 0 then return nil end
    local chs = ChildrenOf(w)
    if chs then
        for _, ch in ipairs(chs) do
            local r = WidgetRectPx(ch)
            if r and (r.y2 - r.y1) > 1 then return (r.y2 - r.y1) / s end
        end
    end
    local r = WidgetRectPx(w)
    if r and type(r.y) == "number" and r.y > 1 then return r.y / s end
    return nil
end

local function ModRowAnchor(screen)
    local s = UiScale()
    if s <= 0 then return nil end
    local rightPx = screen.x2 - (S.MM_HOME_RIGHT + MOD_ROW_EDGE) * s
    if MM.attached and MinimapShown() then
        local sr = WidgetRectPx(MM.square)
        if sr then
            return rightPx, sr.y2 + MOD_ROW_TOP * s, s
        end
    end
    return rightPx, screen.y1 + (S.MM_HEADER_TOP + S.MM_HEADER_H + MOD_ROW_TOP) * s, s
end

local PLACE_RETRY_MS = 150

local function PlaceModItem(key, w, leftPx, topPx, wPx, hPx, s)
    local par = SelectParent(w)
    if not par then return false end
    local pr = WidgetRectPx(par)
    if not pr or s <= 0 then return false end
    local r = WidgetRectPx(w)

    if r and math.abs(r.x1 - leftPx) <= 1 and math.abs(r.y1 - topPx) <= 1 then
        return true
    end
    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    local last = MM.modPlaced[key]
    if now > 0 and last and (now - last.ms) < PLACE_RETRY_MS
        and math.abs(last.left - leftPx) <= 1 and math.abs(last.top - topPx) <= 1 then
        return true
    end
    local pl = ReadPlacement(w)
    if not pl then return false end

    if not MM.modOrigPlacement[key] then
        local orig = {}
        for k, v in pairs(pl) do orig[k] = v end
        MM.modOrigPlacement[key] = orig
    end
    MM.modPlaced[key] = { left = leftPx, top = topPx, ms = now }

    local ax, ay = pl.alignX, pl.alignY
    local moved = false
    if ax == WIDGET_ALIGN_HIGH then
        pl.highPosX = (pr.x2 - (leftPx + wPx)) / s
        moved = true
    elseif ax == WIDGET_ALIGN_LOW then
        pl.posX = (leftPx - pr.x1) / s
        moved = true
    elseif ax == WIDGET_ALIGN_CENTER then
        pl.posX = ((leftPx + wPx / 2) - (pr.x1 + pr.x2) / 2) / s
        moved = true
    elseif ax == WIDGET_ALIGN_LOW_ABS then
        pl.posX = leftPx - pr.x1
        moved = true
    end
    if ay == WIDGET_ALIGN_HIGH then
        pl.highPosY = (pr.y2 - (topPx + hPx)) / s
        moved = true
    elseif ay == WIDGET_ALIGN_LOW then
        pl.posY = (topPx - pr.y1) / s
        moved = true
    elseif ay == WIDGET_ALIGN_CENTER then
        pl.posY = ((topPx + hPx / 2) - (pr.y1 + pr.y2) / 2) / s
        moved = true
    elseif ay == WIDGET_ALIGN_LOW_ABS then
        pl.posY = topPx - pr.y1
        moved = true
    end
    if not moved then return false end
    return pcall(function() w:SetPlacementPlain(pl) end)
end

local TIMER_GAP = 6
local CHANNEL_GAP = 6
local TITLE_GOLD_INSET = 0.33

local TITLE_CHANNEL_NAMES = { "ChannelPlate", "wtChannelPlate", "Channel", "ChannelSelector" }

local function SetTitleIndent(units)
    local w = MM.titleText
    if not Valid(w) then return end
    local pl = ReadPlacement(w)
    if not pl then return end
    if math.abs((pl.posX or 0) - units) < 0.5 then return end
    pl.posX = units
    pcall(function() w:SetPlacementPlain(pl) end)
end

local function TitleChild(names)
    if not Valid(MM.title) then return nil end
    for _, name in ipairs(names) do
        local ch = MM.title:GetChildUnchecked(name, false)
        if Valid(ch) then return ch end
        ch = MM.title:GetChildUnchecked(name, true)
        if Valid(ch) then return ch end
    end
    return nil
end

local function ShownBox(w)
    if not Valid(w) then return nil end
    local okV, vis = pcall(function() return w:IsVisibleEx() end)
    if not okV then okV, vis = pcall(function() return w:IsVisible() end) end
    if not (okV and vis == true) then return nil end
    local b = BoxOf(w)
    if not b or b.w <= 1 or b.h <= 1 then return nil end
    return b
end

local function PlaceTitleItem(key, w, boxLeftPx, boxTopPx, s)
    local par = SelectParent(w)
    if not par then return false end
    local pr = WidgetRectPx(par)
    local b = ShownBox(w)
    if not pr or not b or s <= 0 then return false end

    local dx, dy = 0, 0
    local r = WidgetRectPx(w)
    if r and (r.x2 - r.x1) > 1 then dx, dy = b.left - r.x1, b.top - r.y1 end
    local leftPx, topPx = boxLeftPx - dx, boxTopPx - dy

    if r and math.abs(r.x1 - leftPx) <= 1 and math.abs(r.y1 - topPx) <= 1 then
        return true
    end
    local pl = ReadPlacement(w)
    if not pl then return false end
    if not MM.modOrigPlacement[key] then
        local orig = {}
        for k, v in pairs(pl) do orig[k] = v end
        MM.modOrigPlacement[key] = orig
    end

    local wPx, hPx = b.w, b.h
    if r and (r.x2 - r.x1) > 1 then wPx, hPx = r.x2 - r.x1, r.y2 - r.y1 end
    local parW, parH = (pr.x2 - pr.x1) / s, (pr.y2 - pr.y1) / s
    local ax, ay = pl.alignX, pl.alignY
    if ax == WIDGET_ALIGN_HIGH then
        pl.highPosX = (pr.x2 - (leftPx + wPx)) / s
    elseif ax == WIDGET_ALIGN_LOW then
        pl.posX = (leftPx - pr.x1) / s
    elseif ax == WIDGET_ALIGN_CENTER then
        pl.posX = ((leftPx + wPx / 2) - (pr.x1 + pr.x2) / 2) / s
    elseif ax == WIDGET_ALIGN_LOW_ABS then
        pl.posX = leftPx - pr.x1
    else
        pl.posX = (leftPx - pr.x1) / s
        pl.highPosX = parW - pl.posX - wPx / s
    end
    if ay == WIDGET_ALIGN_HIGH then
        pl.highPosY = (pr.y2 - (topPx + hPx)) / s
    elseif ay == WIDGET_ALIGN_LOW then
        pl.posY = (topPx - pr.y1) / s
    elseif ay == WIDGET_ALIGN_CENTER then
        pl.posY = ((topPx + hPx / 2) - (pr.y1 + pr.y2) / 2) / s
    elseif ay == WIDGET_ALIGN_LOW_ABS then
        pl.posY = topPx - pr.y1
    else
        pl.posY = (topPx - pr.y1) / s
        pl.highPosY = parH - pl.posY - hPx / s
    end
    return pcall(function() w:SetPlacementPlain(pl) end)
end

local function LayoutTitleTimer()
    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    local refind = now <= 0 or (now - (MM.timerFindMs or 0)) >= MOD_FIND_MS
    if not Valid(MM.title) and Valid(MM.root) and refind then
        MM.timerFindMs = now
        MM.title = MM.root:GetChildUnchecked("Title", false)
        MM.channelPlate = nil
        if Valid(MM.title) then
            MM.nativeLocation = MM.title:GetChildUnchecked("Location", false)
            MM.nativeMazeIcon = MM.title:GetChildUnchecked("MainMazeIcon", false)
        end
    end
    if refind then
        MM.timerFindMs = now
        if not Valid(MM.timer) and Valid(MM.title) then
            MM.timer = MM.title:GetChildUnchecked("Timer", false)
        end
        if not Valid(MM.channelPlate) and Valid(MM.title) then
            MM.channelPlate = TitleChild(TITLE_CHANNEL_NAMES)
        end
    end

    local hr = WidgetRectPx(MM.header)
    local s = UiScale()
    if not hr or s <= 0 then
        SetTitleIndent(0)
        return
    end

    local linePx = hr.y1 + S.MM_HEADER_H * s / 2
    local tr = WidgetRectPx(MM.titleText)
    if tr then linePx = (tr.y1 + tr.y2) / 2 end

    local goldPx = hr.y1 + (S.MM_HEADER_H - TITLE_GOLD_INSET) * s
    local cursorPx = hr.x1

    local function FitTop(topPx, hPx)
        local top = topPx
        if top + hPx > goldPx then top = goldPx - hPx end
        if top < hr.y1 then top = hr.y1 end
        return top
    end

    local cb = ShownBox(MM.channelPlate)
    if cb then
        local topPx = FitTop(linePx - cb.h / 2, cb.h)
        if PlaceTitleItem("channel", MM.channelPlate, cursorPx, topPx, s) then
            cursorPx = cursorPx + cb.w + CHANNEL_GAP * s
        end
    end

    local tb = ShownBox(MM.timer)
    if tb then
        local topPx = FitTop(linePx - tb.h / 2, tb.h)
        if PlaceTitleItem("timer", MM.timer, cursorPx, topPx, s) then
            cursorPx = cursorPx + tb.w + TIMER_GAP * s
        end
    end

    SetTitleIndent((cursorPx - hr.x1) / s)
end

local function LayoutTitleTimerStep(now)
    local t = now or 0
    if (t - (MM.timerMs or 0)) < MOD_ROW_STEP_MS then return end
    MM.timerMs = t
    pcall(LayoutTitleTimer)
end

local function ScaleItemSize(w, ratio)
    local pl = ReadPlacement(w)
    if not pl then return false end
    local sizeX, sizeY = pl.sizeX, pl.sizeY
    if type(sizeX) ~= "number" or sizeX <= 0 then return false end
    if type(sizeY) ~= "number" or sizeY <= 0 then sizeY = sizeX end
    pl.sizeX, pl.sizeY = math.max(2, sizeX * ratio), math.max(2, sizeY * ratio)
    return pcall(function() w:SetPlacementPlain(pl) end)
end

local function FitItemSize(panel, targetUnits)
    if not Valid(panel) or targetUnits <= 0 then return end
    local s = UiScale()
    if s <= 0 then return end
    local pb = BoxOf(panel)
    if not pb or pb.h <= 1 then return end
    local want = targetUnits * s

    local level = { panel }
    for _ = 1, 3 do
        local nextLevel = {}
        for _, w in ipairs(level) do
            local r = WidgetRectPx(w)
            local h = (r and (r.y2 - r.y1)) or 0
            if h > 1 then
                local ratio = want / h
                if math.abs(ratio - 1) > 0.02 then ScaleItemSize(w, ratio) end
            end
            local chs = ChildrenOf(w)
            if chs then
                for _, ch in ipairs(chs) do
                    if Valid(ch) then
                        local cr = WidgetRectPx(ch)
                        if cr and math.abs((cr.y2 - cr.y1) - pb.h) <= 2 then
                            nextLevel[#nextLevel + 1] = ch
                        end
                    end
                end
            end
        end
        level = nextLevel
        if #level == 0 then return end
    end
end

local function ArrangeBuffSlots(panel, units)
    if not Valid(panel) or units <= 0 then return end
    local chs = ChildrenOf(panel)
    if not chs then return end
    local slots = {}
    for _, ch in ipairs(chs) do
        if Valid(ch) then
            local r = WidgetRectPx(ch)
            if r and (r.x2 - r.x1) > 1 and (r.y2 - r.y1) > 1 then
                slots[#slots + 1] = { w = ch, x = r.x1, y = r.y1 }
            end
        end
    end
    if #slots < 2 then return end

    table.sort(slots, function(a, b)
        if math.abs(a.x - b.x) > 1 then return a.x < b.x end
        return a.y < b.y
    end)
    for i, slot in ipairs(slots) do
        local pl = ReadPlacement(slot.w)
        if pl then
            local step = (units + BUFF_SLOT_GAP)
            local x = (i - 1) * step
            local changed = false
            if pl.alignX == WIDGET_ALIGN_LOW then
                if math.abs((pl.posX or 0) - x) > 0.5 then
                    pl.posX = x
                    changed = true
                end
            elseif pl.alignX == WIDGET_ALIGN_LOW_ABS then
                local px = x * UiScale()
                if math.abs((pl.posX or 0) - px) > 0.5 then
                    pl.posX = px
                    changed = true
                end
            elseif pl.alignX == WIDGET_ALIGN_HIGH then
                local off = (#slots - i) * step
                if math.abs((pl.highPosX or 0) - off) > 0.5 then
                    pl.highPosX = off
                    changed = true
                end
            end

            if pl.alignY == WIDGET_ALIGN_LOW or pl.alignY == WIDGET_ALIGN_LOW_ABS then
                if math.abs(pl.posY or 0) > 0.5 then
                    pl.posY = 0
                    changed = true
                end
            elseif pl.alignY == WIDGET_ALIGN_HIGH then
                if math.abs(pl.highPosY or 0) > 0.5 then
                    pl.highPosY = 0
                    changed = true
                end
            end
            if changed then pcall(function() slot.w:SetPlacementPlain(pl) end) end
        end
    end
end

local function SlotsBox(panel)
    if not Valid(panel) then return nil end
    local chs = ChildrenOf(panel)
    if not chs or #chs == 0 then return BoxOf(panel) end
    local b = nil
    for _, ch in ipairs(chs) do
        local r = WidgetRectPx(ch)
        if r and (r.x2 - r.x1) > 1 and (r.y2 - r.y1) > 1 then
            if not b then
                b = { left = r.x1, top = r.y1, right = r.x2, bottom = r.y2 }
            else
                if r.x1 < b.left then b.left = r.x1 end
                if r.y1 < b.top then b.top = r.y1 end
                if r.x2 > b.right then b.right = r.x2 end
                if r.y2 > b.bottom then b.bottom = r.y2 end
            end
        end
    end
    if not b then return nil end
    b.w, b.h = b.right - b.left, b.bottom - b.top
    return b
end

local function PlaceModRow(now)
    local screen = ScreenRect()
    if not screen then return end
    local rightPx, topPx, s = ModRowAnchor(screen)
    if not rightPx then return end

    local units = IconSizeUnits(MM.modItems.container) or MOD_ICON_UNITS
    if Valid(MM.modItems.buffs) then
        FitItemSize(MM.modItems.buffs, units)
        ArrangeBuffSlots(MM.modItems.buffs, units)
    end

    local boxes = {
        container = BoxOf(MM.modItems.container),
        buffs = SlotsBox(MM.modItems.buffs),
        counter = BoxOf(MM.modItems.counter),
    }
    local ref = nil
    for _, key in ipairs(MOD_ROW_ITEMS) do
        local b = boxes[key]
        if b and b.w > 1 and not ref then ref = b end
    end
    if not ref then return end

    local centerPx = topPx + ref.h / 2
    local cursorPx = rightPx
    for _, key in ipairs(MOD_ROW_ITEMS) do
        local b = boxes[key]
        if b then
            local w = MM.modItems[key]
            local r = WidgetRectPx(w)
            local dx, dy, wPx, hPx = 0, 0, b.w, b.h
            if r then
                dx, dy = r.x1 - b.left, r.y1 - b.top
                wPx, hPx = r.x2 - r.x1, r.y2 - r.y1
            end
            PlaceModItem(key, w, cursorPx - b.w + dx, centerPx - b.h / 2 + dy, wPx, hPx, s)
            cursorPx = cursorPx - b.w - MOD_ROW_GAP * s
        end
    end
end

LayoutModRow = function(now)
    local t = now or (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if (t - (MM.modRowMs or 0)) < MOD_ROW_STEP_MS then return end
    MM.modRowMs = t
    pcall(PlaceModRow, t)
end

RestoreModRow = function()
    UnhostModContainer()
    for _, key in ipairs(MOD_ROW_ITEMS) do
        RestoreModItem(key)
        MM.modItems[key] = nil
        MM.modOrigPlacement[key], MM.modPlaced[key] = nil, nil
    end
end

RestoreTimer = function()
    RestorePlacement(MM.timer, "timer")
    RestorePlacement(MM.channelPlate, "channel")
    SetTitleIndent(0)
end

local ROUND_MAP_DROP = 30

local function CircleShown()
    if not Valid(MM.circle) then return false end
    local ok, vis = pcall(function() return MM.circle:IsVisible() end)
    return ok and vis == true
end

function S.MM_IsRoundMode()
    return CircleShown()
end

local IsRoundMode = S.MM_IsRoundMode

local function PlaceRoundCircle()
    local w = MM.circle
    if not Valid(w) then return end
    local pl = ReadPlacement(w)
    if not pl then return end
    if type(MM.roundCircleHome) ~= 'table' then
        MM.roundCircleHome = {
            alignX = pl.alignX, alignY = pl.alignY,
            posX = pl.posX, highPosX = pl.highPosX or 0,
            posY = pl.posY, highPosY = pl.highPosY or 0,
            sizeX = pl.sizeX, sizeY = pl.sizeY
        }
    end
    local home = MM.roundCircleHome
    local sizeX = tonumber(home.sizeX)
    local sizeY = tonumber(home.sizeY)
    if not sizeX or not sizeY or sizeX <= 0 or sizeY <= 0 then return end
    local r = ScreenRect()
    if not r or type(r.x2) ~= 'number' then return end
    local ok, rr = pcall(function() return MM.root:GetRealRect() end)
    if not ok or type(rr) ~= 'table' or type(rr.x1) ~= 'number' then return end
    local s = UiScale()
    if s <= 0 then return end

    local rightPx = r.x2 - S.MM_HOME_RIGHT * s
    local stripCenterPx = rightPx - (S.MM_HEADER_W * s) / 2
    local leftPx = stripCenterPx - (sizeX * s) / 2
    local topPx = r.y1 + (S.MM_HEADER_TOP + S.MM_HEADER_H + ROUND_MAP_DROP) * s

    local wantX = leftPx - rr.x1
    local wantY = topPx - rr.y1
    if type(pl.posX) == 'number' and math.abs(pl.posX - wantX) < 1
        and type(pl.posY) == 'number' and math.abs(pl.posY - wantY) < 1
        and type(pl.sizeX) == 'number' and math.abs(pl.sizeX - sizeX) < 0.5 then
        return
    end
    pcall(function()
        w:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW_ABS, alignY = WIDGET_ALIGN_LOW_ABS,
            posX = wantX, highPosX = 0,
            posY = wantY, highPosY = 0,
            sizeX = sizeX, sizeY = sizeY
        })
    end)
end

local function RestoreRoundCircle()
    local home = MM.roundCircleHome
    MM.roundCircleHome = nil
    if type(home) ~= 'table' or not Valid(MM.circle) then return end
    pcall(function() MM.circle:SetPlacementPlain(home) end)
end

function S.MM_RoundKeep()
    if not IsRoundMode() then
        if type(MM.roundCircleHome) == 'table' then RestoreRoundCircle() end
        return
    end
    PlaceRoundCircle()
end

local function LayoutControls()
    if IsRoundMode() then
        PlaceRoundCircle()
        return
    end
    RestoreRoundCircle()

    if not Valid(MM.square) then return end
    local controls = MM.square:GetChildUnchecked("Controls", false)
    if not Valid(controls) then return end
    local okCP, cp = pcall(function() return controls:GetPriority() end)
    if not okCP or (type(cp) == "number" and cp < 250) then
        pcall(function() controls:SetPriority(250) end)
    end
    local okR, r = pcall(function() return controls:GetRealRect() end)
    local s = UiScale()
    if not okR or type(r) ~= "table" or type(r.x) ~= "number" or s <= 0 then return end

    local mode = controls:GetChildUnchecked("BtnMode", false)
    if Valid(mode) then
        local ok, vis = pcall(function() return mode:IsVisible() end)
        if not ok or vis then pcall(function() mode:Show(false) end) end
    end

    BuildSettings(controls)

    local origin = { x = r.x1, y = r.y1 }
    local rightPx = r.x2 - (CTRL_INSET + CTRL_MARGIN) * s
    local row = 0
    for _, name in ipairs(CTRL_COLUMN) do
        local w = controls:GetChildUnchecked(name, false)
        if Valid(w) then
            local leftPx = rightPx - CTRL_SIZE * s
            local topPx = r.y1 + (CTRL_INSET + CTRL_TOP + row * CTRL_STEP) * s
            PlaceRow(w, leftPx, topPx, origin, s, CTRL_SIZE)
            if name == "BtnPin" then
                MM.btnPin = w
                MM.pinLeftPx, MM.pinTopPx = leftPx, topPx
            end
            row = row + 1
        end
    end

    HookPin()
    HookHover()

    if Valid(MM.btnPin) then
        SyncPinVariant()
    end

    local totalRows = row
    if Valid(MM.settingsClone) then
        local okE, en = pcall(function() return MM.settingsClone:IsEnabled() end)
        if not okE or en ~= true then
            pcall(function() MM.settingsClone:Enable(true) end)
        end
        local setSize = CTRL_SIZE + 4
        local offsetPx = ((setSize - CTRL_SIZE) * 0.5) * s
        local leftPx = rightPx - CTRL_SIZE * s - offsetPx
        local topPx = r.y1 + (CTRL_INSET + CTRL_TOP + row * CTRL_STEP) * s - offsetPx
        local bg = BuildSettingsBg(controls)
        if Valid(bg) then
            PlaceAt(bg, leftPx, topPx, origin, s, setSize, setSize)
        end
        PlaceAt(MM.settingsClone, leftPx, topPx, origin, s, setSize, setSize)
        if not MM.settingsColored then
            MM.settingsColored = true
            StyleSettingsButton(MM.settingsClone, 0)
        end
        totalRows = totalRows + 1
    end

    local sens = EnsureControlsSensor(controls)
    if Valid(sens) and totalRows > 0 then
        local padPx = 6 * s
        local colW = CTRL_SIZE + 12
        local colH = totalRows * CTRL_STEP + 10
        local sLeftPx = rightPx - CTRL_SIZE * s - padPx
        local sTopPx = r.y1 + (CTRL_INSET + CTRL_TOP) * s - padPx
        PlaceAt(sens, sLeftPx, sTopPx, origin, s, colW, colH)
    end

    local slider = controls:GetChildUnchecked("OpacitySlider", false)
    if Valid(slider) then
        local leftPx = r.x1 + (CTRL_INSET + CTRL_MARGIN) * s
        local topPx = r.y1 + (CTRL_INSET + CTRL_TOP) * s
        PlaceRow(slider, leftPx, topPx, origin, s, 95)
    end

    BuildLeave(MM.square)
    LayoutLeave()
end

local function PlacementKey(pl)
    if not pl then return nil end
    return string.format("%s|%s|%s|%s|%s", tostring(pl.alignX), tostring(pl.highPosX),
        tostring(pl.posY), tostring(pl.sizeX), tostring(pl.sizeY))
end

function IsPinned()
    local sq = MM.square
    if not Valid(sq) then return false end
    local okR, r = pcall(function() return sq:GetRealRect() end)
    if not okR or type(r) ~= "table" or not r.x1 then return false end
    local d = DockRect()
    if not d then return false end
    local s = UiScale()
    return math.abs(r.x2 - d.x2) <= 3 * s
       and math.abs(r.y1 - d.y1) <= 3 * s
       and math.abs(r.x - (S.MM_HEADER_W * s)) <= 3 * s
       and math.abs(r.y - (S.MM_HOME_H * s)) <= 3 * s
end

local function PinPlacement()
    return CornerPlacement(S.MM_HEADER_W, S.MM_HOME_H,
        S.MM_HEADER_TOP + S.MM_HEADER_H + S.MM_HOME_GAP)
end

local function PinMap()
    local sq = MM.square
    if not Valid(sq) then return false end
    return pcall(function() sq:SetPlacementPlain(PinPlacement()) end)
end

function S.MM_PlaceOnce()
    if S.genCfg and S.genCfg.minimapPlacedOnce == true then return false end
    if not Valid(MM.square) then return false end
    if not IsPinned() then
        if not PinMap() then return false end
    end
    S.genCfg.minimapPlacedOnce = true
    pcall(S.SaveCfg)

    MM.lastKey = nil
    return true
end

local function UnstickMap()
    local sq = MM.square
    if not Valid(sq) then return false end
    local pl = ReadPlacement(sq)
    if not pl then return false end
    pl.placementLocked = false
    return pcall(function() sq:SetPlacementPlain(pl) end)
end

local function InsideDock()
    local sq = MM.square
    if not Valid(sq) then return false end
    local okR, r = pcall(function() return sq:GetRealRect() end)
    if not okR or type(r) ~= "table" or not r.x1 then return false end
    local d = DockRect()
    if not d then return false end
    local cx = (r.x1 + r.x2) / 2
    local cy = (r.y1 + r.y2) / 2
    local tol = S.MM_ZONE_TOL * UiScale()
    return cx >= d.x1 - tol and cx <= d.x2 + tol
       and cy >= d.y1 - tol and cy <= d.y2 + tol
end

function S.MM_TogglePin()
    if not Valid(MM.square) then return end
    if MM.attached then
        UnstickMap()
        MM.attached = false
        MM.userUnlocked = true
        SetSquareDragEnabled(true)
        SyncPinVariant()
        SetResizeHandles(true)
        MM.lastKey = nil
        return
    end
    if PinMap() then
        MM.attached = true
        MM.userUnlocked = false
        SetSquareDragEnabled(false)
        SyncPinVariant()
        MM.lastKey = nil
        SetResizeHandles(false)
    end
end

function S.MM_UpdateMagnet()
    local sq = MM.square
    if not Valid(sq) then return end
    if DnD and DnD.IsDragging and DnD.IsDragging() then return end
    local pl = ReadPlacement(sq)
    if not pl then return end

    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    local key = PlacementKey(pl)
    if key ~= MM.lastKey then
        MM.lastKey = key
        MM.lastChangeMs = now
        return
    end
    if (now - MM.lastChangeMs) < S.MM_IDLE_MS then return end

    if MM.attached then
        if not IsPinned() then
            MM.attached = false
            SetSquareDragEnabled(true)
            SyncPinVariant()
            SetResizeHandles(true)
        else
            SetSquareDragEnabled(false)
        end
        return
    end

    if MM.userUnlocked then
        if not InsideDock() then
            MM.userUnlocked = false
        else
            SetSquareDragEnabled(true)
            return
        end
    end

    if InsideDock() and PinMap() then
        MM.attached = true
        MM.userUnlocked = false
        SetSquareDragEnabled(false)
        SyncPinVariant()
        MM.lastKey = nil
        MM.lastChangeMs = now
        SetResizeHandles(false)
    end
end

function S.MM_FrameStep()
    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0

    S.MM_RoundKeep()

    if LayoutModRow then LayoutModRow(now) end

    LayoutTitleTimerStep(now)
    if not Valid(MM.square) then return end
    local okR, r = pcall(function() return MM.square:GetRealRect() end)
    local key = nil
    if okR and type(r) == "table" and type(r.x1) == "number" and type(r.y1) == "number" then
        key = string.format("%.1f|%.1f|%.1f|%.1f", r.x1, r.y1, r.x, r.y)
    end
    local moving = key ~= nil and key ~= MM.lastSquareKey
    if moving then MM.lastSquareKey = key end

    if MM.pinPending ~= nil then
        local want = MM.pinPending
        MM.pinPending = nil
        if want ~= MM.attached then
            if S.MM_TogglePin then S.MM_TogglePin() end
        end
    end

    KeepColumnVisible(now)
    SyncPinVariant()
    GuardLeave(now)

    if not moving and (now - MM.frameMs) < S.MM_STEP_MS then return end
    MM.frameMs = now
    LayoutControls()
    S.MM_UpdateMagnet()
end

function S.MM_Refresh(forceTitle)
    HideNativePlate()
    if not (Valid(MM.square) or Valid(MM.circle)) then return end
    if not Valid(MM.header) then
        Kill(MM.header)
        MM.header, MM.titleText = nil, nil
        BuildHeader()
    end
    PlaceHeader()
    PlaceNativeTitle()
    if forceTitle and not MM.userUnlocked and IsPinned() then
        MM.attached = true
        SetResizeHandles(false)
    end
    LayoutControls()
    SyncPinVariant()
    S.MM_UpdateTitle(forceTitle)
    S.MM_UpdateMagnet()
    SetSquareDragEnabled(not MM.attached)
end

function S.MM_Tick()
    if not Valid(MM.root) then
        MM.retryTick = MM.retryTick + 1
        if MM.retryTick < 2 then return end
        MM.retryTick = 0
        DropNative()
        if not S.MM_Find() then return end
        S.MM_Refresh(true)
        return
    end

    pcall(EnsureModRow)

    local want = LeavePossible(MM.leaveClone)
    if MM.leavePossible ~= want then
        MM.leavePossible = want
    end
    S.MM_Refresh(false)
end

function S.MM_OnZoneChanged()
    DropNative()
    if not S.MM_Find() then return end
    pcall(EnsureModRow)
    S.MM_Refresh(true)
end

function S.MM_Init()
    if not S.MM_Find() then return end
    pcall(EnsureModRow)

    pcall(S.MM_PlaceOnce)
    S.MM_Refresh(true)
end
