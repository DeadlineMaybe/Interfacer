
local S = Interfacer_S

local AB = S.AB or {}
S.AB = AB

local AB_RIGHT_INSET = 0
local AB_BOTTOM_LIFT_PX = 250
local AB_SIZE = 28.5
local AB_GAP = 2.5
local AB_STEP = AB_SIZE + AB_GAP
local AB_STEP_MS = 60
local AB_BG_W = 30
local AB_BG_SHIFT_PX = 0
local AB_PRIO = 500

local function Valid(w)
    if not w then return false end
    local ok, v = pcall(function() return w:IsValid() end)
    return ok and v == true
end

local function Alive(w)
    return w ~= nil and Valid(w)
end

local function UiScale()
    local cm = rawget(_G, "common")
    if type(cm) == "table" and type(cm.GetPosConverterParams) == "function" then
        local ok, conv = pcall(cm.GetPosConverterParams)
        if ok and type(conv) == "table" then
            local rY = tonumber(conv.realSizeY)
            local vY = tonumber(conv.fullVirtualSizeY)
            if rY and vY and rY > 0 and vY > 0 then
                local s = rY / vY
                if s > 0.2 and s < 8 then return s end
            end
            local rX = tonumber(conv.realSizeX)
            local vX = tonumber(conv.fullVirtualSizeX)
            if rX and vX and rX > 0 and vX > 0 then
                local s = rX / vX
                if s > 0.2 and s < 8 then return s end
            end
        end
    end
    return 1
end

local function CloneNative(formName, path, name, parent)
    if not mainForm then return nil end
    if not stateMainForm then return nil end
    local w = stateMainForm:GetChildUnchecked(formName, false)
    if not Alive(w) then return nil end
    for _, child in ipairs(path) do
        w = w:GetChildUnchecked(child, false) or w:GetChildUnchecked(child, true)
        if not Alive(w) then return nil end
    end
    local okD, desc = pcall(function() return w:GetWidgetDesc() end)
    if not okD or not desc then return nil end
    local okC, made = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not okC or not Alive(made) then return nil end
    if not pcall(function() parent:AddChild(made) end) then
        pcall(function() made:DestroyWidget() end)
        return nil
    end
    pcall(function() made:SetName(name) end)
    pcall(function() made:Show(true) end)
    pcall(function() made:SetTransparentInput(true) end)
    return made
end

local FindAbControlsFormRef = function() return nil end

local function BuildBg()
    if Alive(AB.bg) then return AB.bg end
    if not mainForm then return nil end
    local desc = S.GetAddonWidget and S.GetAddonWidget("ActionBarWidgets", "ActionBarBg") or nil
    if not desc then
        return nil
    end
    local ok, made = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Alive(made) then
        return nil
    end
    local parent = FindAbControlsFormRef()
    if not Alive(parent) then parent = mainForm end
    local parentName = "mainForm"
    if Alive(parent) and parent ~= mainForm then parentName = "ActionbarControls" end
    if not pcall(function() parent:AddChild(made) end) then
        pcall(function() made:DestroyWidget() end)
        return nil
    end
    pcall(function() made:SetName("IF_ActionBarBg") end)
    pcall(function() made:SetTransparentInput(true) end)
    pcall(function() made:SetPriority(-100) end)
    pcall(function() made:Show(true) end)
    pcall(function() made:SetFade(1) end)
    AB.bg = made
    AB.bgSource = "ActionBarWidgets/ActionBarBg"
    AB.bgParent = parentName
    return made
end

local function FindAbControlsForm()
    if not stateMainForm then return nil end
    for _, name in ipairs({ "ActionbarControls", "ActionBarControls" }) do
        local ok, w = pcall(function() return stateMainForm:GetChildUnchecked(name, false) end)
        if ok and Alive(w) then return w end
    end
    if common and common.GetAddonMainForm then
        for _, name in ipairs({ "ActionbarControls", "ActionBarControls" }) do
            local ok, form = pcall(function() return common.GetAddonMainForm(name) end)
            if ok and Alive(form) then return form end
        end
    end
    return nil
end

FindAbControlsFormRef = FindAbControlsForm

local function FindNativeButton(form, name)
    if not Alive(form) then return nil end
    local ok1, w1 = pcall(function() return form:GetChildUnchecked(name, false) end)
    if ok1 and Alive(w1) then return w1 end
    local ok2, w2 = pcall(function() return form:GetChildUnchecked(name, true) end)
    if ok2 and Alive(w2) then return w2 end
    return nil
end

local function BuildGear()
    if Alive(AB.gear) then return AB.gear end
    if not mainForm then return nil end
    local desc = S.GetAddonWidget and S.GetAddonWidget("ActionBarWidgets", "GearRed") or nil
    if not desc then
        return nil
    end
    local ok, made = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Alive(made) then
        return nil
    end
    if not pcall(function() mainForm:AddChild(made) end) then
        pcall(function() made:DestroyWidget() end)
        return nil
    end
    pcall(function() made:SetName("IF_ActionBarGear") end)
    pcall(function() made:SetTransparentInput(false) end)
    pcall(function() made:SetPriority(AB_PRIO) end)
    pcall(function() made:Show(true) end)
    pcall(function() made:SetFade(1) end)
    AB.gear = made

    if not AB.gearHooked and common and common.RegisterReactionHandler then
        AB.gearHooked = true
        pcall(function()
            common.RegisterReactionHandler(function(params)
                if S.ToggleMainSettingsWindow then S.ToggleMainSettingsWindow() end
            end, "if_gear_click")
        end)
    end
    return made
end

local function TipText(key)
    if not (common and common.GetAddonRelatedTextGroup) then return nil end
    local okG, group = pcall(common.GetAddonRelatedTextGroup, "Tip", true)
    if not okG or group == nil then return nil end
    local okH, has = pcall(function() return group:HasText(key) end)
    if not okH or not has then return nil end
    local okT, txt = pcall(function() return group:GetText(key) end)
    if okT and txt ~= nil then return txt end
    return nil
end

local function EnsureGearHover()
    if AB.gearHoverHooked then return end
    if not (common and common.RegisterReactionHandler) then return end
    AB.gearHoverHooked = true
    pcall(function()
        common.RegisterReactionHandler(function(params)
            if not params then return end
            local w = params.widget
            local mine = AB.gear
            local mineOk = Alive(mine)
            local hit = mineOk and (w == mine)
            if not hit and Alive(w) and mineOk then
                local okP, par = pcall(function() return w:GetParent() end)
                if okP and par == mine then hit = true end
            end
            if not hit then return end
            local on = params.active ~= false
            if not (common and common.CallTooltip) then return end
            if not on then
                pcall(common.CallTooltip, false, nil)
                return
            end
            if not mine then return end
            local okR, rect = pcall(function() return mine:GetRealRect() end)
            local data = {
                tooltip = TOOLTIP_SIMPLEDESC,
                name = TipText("TipAddonHeader"),
                desc = TipText("TipAddon"),
            }
            local useRect = nil
            if okR and type(rect) == "table" and type(rect.x1) == "number" then
                useRect = rect
            else
                local okP, par = pcall(function() return mine:GetParent() end)
                local okPl, pl = pcall(function() return mine:GetPlacementPlain() end)
                local okPr, pr = pcall(function() return par and par:GetRealRect() end)
                if okPl and type(pl) == "table" and okPr and type(pr) == "table"
                    and type(pr.x1) == "number" and type(pl.posX) == "number" then
                    local s2 = UiScale()
                    local x1 = pr.x1 + pl.posX * s2
                    local y1 = pr.y1 + pl.posY * s2
                    local wpx = (pl.sizeX or 0) * s2
                    local hpx = (pl.sizeY or 0) * s2
                    useRect = { x1 = x1, y1 = y1, x2 = x1 + wpx, y2 = y1 + hpx }
                end
            end
            if useRect then data.rect = useRect end
            pcall(common.CallTooltip, true, data)
        end, "if_gear_over")
    end)
end

local function ButtonPoint(i, s, topBasePx, bgLeftPx)
    local r = nil
    if mainForm then
        local ok, rr = pcall(function() return mainForm:GetRealRect() end)
        if ok and type(rr) == "table" and type(rr.x2) == "number" then r = rr end
    end
    if not r then return nil end
    local leftPx
    if bgLeftPx then
        leftPx = bgLeftPx + ((AB_BG_W - AB_SIZE) * 0.5) * s
    else
        local rightPx = (r.x2 or 0) - AB_RIGHT_INSET * s
        leftPx = rightPx - AB_SIZE * s
    end
    local topPx = topBasePx + (i - 1) * AB_STEP * s
    return leftPx, topPx
end

local function PlaceNative(w, form, leftPx, topPx, s)
    if not Alive(w) or not Alive(form) then return false end
    local okF, rF = pcall(function() return form:GetRealRect() end)
    if not okF or type(rF) ~= "table" or type(rF.x1) ~= "number" then return false end
    local pl = nil
    local okP, cur = pcall(function() return w:GetPlacementPlain() end)
    if okP and type(cur) == "table" then pl = cur end
    local t = {}
    if pl then for k, v in pairs(pl) do t[k] = v end end
    t.alignX = WIDGET_ALIGN_LOW
    t.alignY = WIDGET_ALIGN_LOW
    t.posX = (leftPx - rF.x1) / s
    t.posY = (topPx - rF.y1) / s
    t.highPosX = 0
    t.highPosY = 0
    t.sizeX = AB_SIZE
    t.sizeY = AB_SIZE
    pcall(function() w:SetPlacementPlain(t) end)
    pcall(function() w:SetPriority(AB_PRIO) end)
    pcall(function() w:Show(true) end)
    return true
end

local function PlaceOwn(w, leftPx, topPx, s, wPx, hPx)
    if not Alive(w) then return false end
    local okP, par = pcall(function() return w:GetParent() end)
    if not okP or not Alive(par) then return false end
    local okR, pr = pcall(function() return par:GetRealRect() end)
    if not okR or type(pr) ~= "table" or type(pr.x1) ~= "number" then return false end
    if hPx == nil then
        local units = wPx / s
        pcall(function()
            w:SetPlacementPlain({
                alignX = WIDGET_ALIGN_LOW,
                alignY = WIDGET_ALIGN_LOW,
                posX = (leftPx - pr.x1) / s,
                posY = (topPx - pr.y1) / s,
                highPosX = 0, highPosY = 0,
                sizeX = units, sizeY = units
            })
        end)
    else
        pcall(function()
            w:SetPlacementPlain({
                alignX = WIDGET_ALIGN_BOTH,
                alignY = WIDGET_ALIGN_BOTH,
                posX = (leftPx - pr.x1) / s,
                highPosX = ((pr.x2 or pr.x1) - (leftPx + wPx)) / s,
                posY = (topPx - pr.y1) / s,
                highPosY = ((pr.y2 or pr.y1) - (topPx + hPx)) / s
            })
        end)
    end
    pcall(function() w:Show(true) end)
    pcall(function() w:SetFade(1) end)
    pcall(function() w:SetPriority(AB_PRIO) end)
    return true
end

function S.AB_Init()
    if not mainForm then return end
    pcall(BuildBg)
    pcall(BuildGear)
    pcall(EnsureGearHover)
    if not AB.uiToggleHooked and common and common.RegisterEventHandler then
        AB.uiToggleHooked = true
        pcall(function()
            common.RegisterEventHandler(function(params)
                AB.uiHidden = params and params.hide == true or false
                if S.AB_Place then pcall(S.AB_Place, true) end
            end, "EVENT_INTERFACE_TOGGLE")
        end)
    end
    S.AB_Place(true)
end

local HUD_REF_NAMES = { "Minimap", "ChatLog", "QuestTracker" }
function S.AB_IsInterfaceHidden()
    if AB.uiHidden then return true end
    if not stateMainForm then return false end
    local found, visible = 0, 0
    for i = 1, #HUD_REF_NAMES do
        local okG, w = pcall(stateMainForm.GetChildUnchecked, stateMainForm, HUD_REF_NAMES[i], false)
        if okG and Alive(w) then
            found = found + 1
            local okV, v = pcall(w.IsVisibleEx, w)
            if not okV then okV, v = pcall(w.IsVisible, w) end
            if okV and v == true then visible = visible + 1 end
        end
    end
    return found >= 2 and visible == 0
end

local function InterfaceHiddenByGame()
    return S.AB_IsInterfaceHidden()
end

local function HideBarWidgets()
    local form = FindAbControlsForm()
    if Alive(form) then pcall(form.Show, form, false) end
    if Alive(AB.bg) then pcall(AB.bg.Show, AB.bg, false) end
    if Alive(AB.gear) then pcall(AB.gear.Show, AB.gear, false) end
    if Alive(form) then
        local locked = FindNativeButton(form, "Locked")
        if Alive(locked) then pcall(locked.Show, locked, false) end
        local settings = FindNativeButton(form, "Settings")
        if Alive(settings) then pcall(settings.Show, settings, false) end
    end
end

local function EnsureAbFormShown()
    local form = FindAbControlsForm()
    if not Alive(form) then return end
    local okX, vx = pcall(form.IsVisibleEx, form)
    if not okX then okX, vx = pcall(form.IsVisible, form) end
    if okX and vx ~= true then pcall(form.Show, form, true) end
end

function S.AB_FrameCheck()
    if not mainForm then return end
    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if now - (AB.lastFrameCheckMs or 0) < 80 then return end
    AB.lastFrameCheckMs = now

    local special = (S.PANEL_SpecialActive and S.PANEL_SpecialActive()) or false
    if special then
        HideBarWidgets()
        AB.lastHidden = true
        return
    end

    local hidden = InterfaceHiddenByGame()
    if hidden ~= AB.lastHidden then
        AB.lastHidden = hidden
        S.AB_Place(true)
    end
end

function S.AB_Place(force)
    if not mainForm then return end
    local s = UiScale()
    if s <= 0 then return end

    local now = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if not force and (now - (AB.lastMs or 0)) < AB_STEP_MS then return end
    AB.lastMs = now

    if S.PANEL_SpecialActive and S.PANEL_SpecialActive() then
        if not AB.hideApplied then
            AB.hideApplied = true
            HideBarWidgets()
        end
        AB.lastHidden = true
        return
    end

    local hidden = InterfaceHiddenByGame()
    AB.lastHidden = hidden
    if hidden then
        if not AB.hideApplied then
            AB.hideApplied = true
            HideBarWidgets()
        end
        return
    end
    AB.hideApplied = false
    EnsureAbFormShown()
    local okR, rForm = pcall(function() return mainForm:GetRealRect() end)
    if not okR or type(rForm) ~= "table" or type(rForm.x1) ~= "number" then return end

    local rows = 3
    local gapTop = 4.17
    local gapBottom = 4.17
    local barPx = ((rows - 1) * AB_STEP + AB_SIZE) * s

    local bottomBasePx = (rForm.y2 or 0) - AB_BOTTOM_LIFT_PX
    local bgTopPx = bottomBasePx - (barPx + (gapTop + gapBottom) * s)
    local topBasePx = bgTopPx + gapTop * s

    local bgLeftPx = (rForm.x2 or 0) - AB_BG_W * s + AB_BG_SHIFT_PX * s

    local bg = BuildBg()
    if Alive(bg) then
        PlaceOwn(bg, bgLeftPx, bgTopPx, s,
            AB_BG_W * s, barPx + (gapTop + gapBottom) * s)
        pcall(function() bg:SetPriority(-100) end)
        local okV, vis = pcall(function() return bg:IsVisible() end)
        if not okV or vis ~= true then
            pcall(function() bg:Show(true) end)
        end
        local okF, fade = pcall(function() return bg:GetFade() end)
        if okF and type(fade) == "number" and fade < 0.99 then
            pcall(function() bg:SetFade(1) end)
        end
    end

    local form = FindAbControlsForm()
    local locked = form and FindNativeButton(form, "Locked") or nil
    local settings = form and FindNativeButton(form, "Settings") or nil

    local lx, ly = ButtonPoint(1, s, topBasePx, bgLeftPx)
    local sx, sy = ButtonPoint(2, s, topBasePx, bgLeftPx)
    local gx, gy = ButtonPoint(3, s, topBasePx, bgLeftPx)

    if Alive(locked) and lx then PlaceNative(locked, form, lx, ly, s) end
    if Alive(settings) and sx then PlaceNative(settings, form, sx, sy, s) end

    local gear = BuildGear()
    if Alive(gear) and gx then
        PlaceOwn(gear, gx, gy, s, AB_SIZE * s, AB_SIZE * s)
    end
end

function S.AB_Tick()
    pcall(S.AB_Place, false)
end
