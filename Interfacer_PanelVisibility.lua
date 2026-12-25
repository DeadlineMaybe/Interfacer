local S = Interfacer_S

local HIDDEN_FADE = 0.01
local SHOWN_FADE = 1.0
local MAX_DEPTH = 6
local EPS = 0.5
local RUN_INTERVAL_MS = 150

local CACHE = {
    expBar = nil,
    soulBar = nil,
    addLeft = nil,
    addRight = nil,
    backExtended = nil,
    backMono = nil,
    backParent = nil,
    classPanel = nil,
    classClipCleared = false,
    classPanelHidden = false,
    classBackdrop = nil,
    classBackdrops = nil,
    classBackdropParent = nil,
    classBackdropShift = nil,
    actionBar = nil,
    spellCenterOn = false,
    spellCenterSaved = nil,
    spellCenterLeftVirt = nil,
    spellCenterOrigins = nil,
    spellCenterOrigLeft = nil,
    spellCenterWidthReal = nil,
    classPanelShift = nil,
    classPanelShiftOrigin = nil,
    modernOrigins = nil,
    barOrigins = nil,
    snapshot = nil,
    lastPanelMode = nil,
    base = nil,
    nextRunMs = 0,
    resetPending = false,
    fadeState = setmetatable({}, { __mode = "k" })
}

local BAR_FORMS = {
    "ContextActionbar", "Actionbar", "ContextActionbar2",
    "ContextActionBar", "ActionBar", "MainPanel"
}

local EXP_NAMES = { "Experience", "wtExperience", "ExperienceBar" }
local SOUL_NAMES = { "SoulExperience", "wtSoulExperience", "SoulExperienceBar" }
local ADD_LEFT_NAMES = { "AddLeft", "wtAddLeft" }
local ADD_RIGHT_NAMES = { "AddRight", "wtAddRight" }

local ACTION_BAR_NAMES = { "ActionBar", "wtActionBar" }

local BACK_NAMES = { "ActionBarBack", "wtActionBarBack" }
local EXTENDED_NAMES = { "Extended", "wtExtended" }
local MONO_NAMES = { "Mono", "wtMono" }

local CLASS_BACKDROP_WIDGET = "ClassPanelBackdrop"
local CLASS_BACKDROP_GROUP = "ClassPanelWidgets"
local CLASS_BACKDROP_W = 255
local CLASS_BACKDROP_H = 64

local CLASS_BACKDROP_REL_X = 75
local CLASS_BACKDROP_OFFSET_Y = -8

local CLASS_BACKDROP_TWEAK = {
    DRUID = { x = -100, y = 0, widget = "ClassPanelBackdropDruid", width = 295 },
    NECROMANCER = { x = -100, y = 0, widget = "ClassPanelBackdropDruid", width = 295 },
    ENGINEER = { x = 573, y = 0 },
    MAGE = { x = -105, y = 0 },
    PSIONIC = { x = -100, y = 0 },
    WARLOCK = { x = -100, y = 0, widget = "ClassPanelBackdropDruid", width = 295 },
    PALADIN = { x = -95, y = 0 },
}

local CLASS_ADDONS = {
    DRUID = "ClassAddonDruid",
    ENGINEER = "ClassAddonEngineer",
    MAGE = "ClassAddonMage",
    NECROMANCER = "ClassAddonNecromancer",
    PALADIN = "ClassAddonPaladin",
    PSIONIC = "ClassAddonPsionic",
    WARLOCK = "ClassAddonWarlock",
    WARRIOR = "ClassAddonWarrior"
}

local function Alive(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, valid = pcall(function() return w:IsValid() end)
    if not ok then return false end
    return valid == true
end

local function FormOf(name)
    if not name then return nil end
    if common and common.GetAddonMainForm then
        local ok, form = pcall(function() return common.GetAddonMainForm(name) end)
        if ok and Alive(form) then return form end
    end
    if stateMainForm then
        local ok, form = pcall(function() return stateMainForm:GetChildUnchecked(name, false) end)
        if ok and Alive(form) then return form end
    end
    return nil
end

local function ChildOf(form, name)
    if not Alive(form) or not name then return nil end
    local ok, w = pcall(function() return form:GetChildUnchecked(name, false) end)
    if ok and Alive(w) then return w end
    return nil
end

local function FirstChild(form, names)
    for _, n in ipairs(names) do
        local w = ChildOf(form, n)
        if Alive(w) then return w end
    end
    return nil
end

local function ActionForm()
    for _, formName in ipairs(BAR_FORMS) do
        local form = FormOf(formName)
        if Alive(form) then return form end
    end
    return nil
end

local function ResetLayoutCaches()
    CACHE.snapshot = nil
    CACHE.base = nil
    CACHE.barOrigins = nil
    CACHE.modernOrigins = nil
    CACHE.abSlotOrigins = nil
    CACHE.abSlotList = nil
    CACHE.abSlotWidth = nil
    CACHE.spellCenterOrigins = nil
    CACHE.spellShiftOnlyOrigins = nil
    CACHE.spellCenterSaved = nil
    CACHE.spellCenterLeftVirt = nil
    CACHE.spellCenterWidthReal = nil
    CACHE.classPanelShiftOrigin = nil
    CACHE.classPanelShift = nil
    CACHE.classBackdropParent = nil
    CACHE.classBackdropShift = nil
    CACHE.classBackdrop = nil
    CACHE.classPanel = nil
    CACHE.classClipCleared = false
    CACHE.lastPanelMode = nil
    if S.DRAGBACK_Reset then S.DRAGBACK_Reset() end
end

local function Resolve()
    local form = ActionForm()
    if not Alive(form) then return end

    if Alive(CACHE.actionBar) and CACHE.actionBar ~= FirstChild(form, ACTION_BAR_NAMES) then
        ResetLayoutCaches()
        CACHE.actionBar = nil
        CACHE.expBar = nil
        CACHE.soulBar = nil
        CACHE.addLeft = nil
        CACHE.addRight = nil
    end

    if not Alive(CACHE.expBar) then CACHE.expBar = FirstChild(form, EXP_NAMES) end
    if not Alive(CACHE.soulBar) then CACHE.soulBar = FirstChild(form, SOUL_NAMES) end
    if not Alive(CACHE.addLeft) then CACHE.addLeft = FirstChild(form, ADD_LEFT_NAMES) end
    if not Alive(CACHE.addRight) then CACHE.addRight = FirstChild(form, ADD_RIGHT_NAMES) end
    if not Alive(CACHE.actionBar) then CACHE.actionBar = FirstChild(form, ACTION_BAR_NAMES) end

    if not Alive(CACHE.backExtended) or not Alive(CACHE.backMono) then
        local back = FirstChild(form, BACK_NAMES)
        if Alive(back) then
            CACHE.backParent = back
            if not Alive(CACHE.backExtended) then
                CACHE.backExtended = FirstChild(back, EXTENDED_NAMES)
            end
            if not Alive(CACHE.backMono) then
                CACHE.backMono = FirstChild(back, MONO_NAMES)
            end
        end
    end
end

local function PlacementOf(w)
    if not Alive(w) then return nil end
    local ok, pl = pcall(function() return w:GetPlacementPlain() end)
    if not ok or type(pl) ~= "table" then return nil end
    return pl
end

local function RectOf(w)
    if not Alive(w) then return nil end
    local ok, rect = pcall(function() return w:GetRealRect() end)
    if not ok or type(rect) ~= "table" then return nil end
    if type(rect.y1) ~= "number" or type(rect.y2) ~= "number" then return nil end
    if rect.y2 - rect.y1 < 1 then return nil end
    return rect
end

local function Shown(w)
    if not Alive(w) then return false end
    local ok, vis = pcall(function() return w:IsVisible() end)
    if not ok then return false end
    return vis == true
end

local function SetFadeDeep(w, value, depth)
    if not Alive(w) or depth > MAX_DEPTH then return end
    pcall(function() w:SetFade(value) end)
    local ok, kids = pcall(function() w:GetNamedChildren() end)
    if ok and type(kids) == "table" then
        for _, ch in pairs(kids) do
            SetFadeDeep(ch, value, depth + 1)
        end
    end
end

local function Fade(w, shouldHide)
    if not Alive(w) then return end
    local want = shouldHide and HIDDEN_FADE or SHOWN_FADE
    if CACHE.fadeState[w] == want then return end
    CACHE.fadeState[w] = want
    SetFadeDeep(w, want, 0)
end

local function VerticalField(pl)
    if pl.alignY == WIDGET_ALIGN_HIGH or pl.alignY == WIDGET_ALIGN_BOTH then
        return "highPosY"
    end
    return "posY"
end

local function BuildPlacement(pl, field, value)
    local out = { alignX = pl.alignX, alignY = pl.alignY }

    if pl.alignX == WIDGET_ALIGN_HIGH then
        out.highPosX = pl.highPosX
    elseif pl.alignX == WIDGET_ALIGN_BOTH then
        out.posX = pl.posX
        out.highPosX = pl.highPosX
    else
        out.posX = pl.posX
    end

    out.posY = pl.posY
    out.highPosY = pl.highPosY

    if pl.alignY ~= WIDGET_ALIGN_BOTH and type(pl.sizeY) == "number" then
        out.sizeY = pl.sizeY
    end

    out[field] = value
    return out
end

local function VirtualScaleY()
    if not (common and common.GetPosConverterParams) then return nil end
    local ok, p = pcall(function() return common.GetPosConverterParams() end)
    if not ok or type(p) ~= "table" then return nil end
    local fv, rv = p.fullVirtualSizeY, p.realSizeY
    if type(fv) ~= "number" or type(rv) ~= "number" then return nil end
    if rv <= 0 or fv <= 0 then return nil end
    return fv / rv
end

local function VirtualScaleX()
    if not (common and common.GetPosConverterParams) then return nil end
    local ok, p = pcall(function() return common.GetPosConverterParams() end)
    if not ok or type(p) ~= "table" then return nil end
    local fv, rv = p.fullVirtualSizeX, p.realSizeX
    if type(fv) ~= "number" or type(rv) ~= "number" then return nil end
    if rv <= 0 or fv <= 0 then return nil end
    return fv / rv
end

local function ShiftWidgetX(w, deltaReal)
    if not Alive(w) then return false end
    if type(deltaReal) ~= "number" or math.abs(deltaReal) < 0.01 then return true end
    local sx = VirtualScaleX()
    if not sx or sx <= 0 then return false end
    local d = deltaReal * sx

    local pl = PlacementOf(w)
    if not pl then return false end

    local out = { alignX = pl.alignX, alignY = pl.alignY }

    if pl.alignX == WIDGET_ALIGN_HIGH then
        if type(pl.highPosX) ~= "number" then return false end
        out.highPosX = pl.highPosX - d
    elseif pl.alignX == WIDGET_ALIGN_BOTH then
        if type(pl.posX) ~= "number" or type(pl.highPosX) ~= "number" then return false end
        out.posX = pl.posX + d
        out.highPosX = pl.highPosX - d
    else
        if type(pl.posX) ~= "number" then return false end
        out.posX = pl.posX + d
        if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
    end

    out.posY = pl.posY
    out.highPosY = pl.highPosY
    if pl.alignY ~= WIDGET_ALIGN_BOTH and type(pl.sizeY) == "number" then
        out.sizeY = pl.sizeY
    end

    return pcall(function() w:SetPlacementPlain(out) end)
end

local function ShiftWidgetY(w, deltaReal)
    if not Alive(w) then return false end
    if type(deltaReal) ~= "number" or math.abs(deltaReal) < 0.01 then return true end
    local sy = VirtualScaleY()
    if not sy or sy <= 0 then return false end
    local d = deltaReal * sy

    local pl = PlacementOf(w)
    if not pl then return false end

    local out = { alignX = pl.alignX, alignY = pl.alignY }

    if pl.alignX == WIDGET_ALIGN_HIGH then
        out.highPosX = pl.highPosX
    elseif pl.alignX == WIDGET_ALIGN_BOTH then
        out.posX = pl.posX
        out.highPosX = pl.highPosX
    else
        out.posX = pl.posX
        if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
    end

    if pl.alignY == WIDGET_ALIGN_HIGH then
        if type(pl.highPosY) ~= "number" then return false end
        out.highPosY = pl.highPosY + d
        out.posY = pl.posY
    elseif pl.alignY == WIDGET_ALIGN_BOTH then
        if type(pl.posY) ~= "number" or type(pl.highPosY) ~= "number" then return false end
        out.posY = pl.posY + d
        out.highPosY = pl.highPosY + d
    else
        if type(pl.posY) ~= "number" then return false end
        out.posY = pl.posY - d
        out.highPosY = pl.highPosY
        if type(pl.sizeY) == "number" then out.sizeY = pl.sizeY end
    end

    return pcall(function() w:SetPlacementPlain(out) end)
end

local function CaptureBarOrigins()
    if CACHE.barOrigins then return end
    local origins = {}
    for _, w in ipairs({ CACHE.expBar, CACHE.soulBar }) do
        if Alive(w) then
            local pl = PlacementOf(w)
            if pl then origins[w] = pl end
        end
    end
    if next(origins) ~= nil then
        CACHE.barOrigins = origins
    end
end

local function RestoreBarOrigins()
    if not CACHE.barOrigins then return end
    for w, pl0 in pairs(CACHE.barOrigins) do
        if Alive(w) then
            local cur = PlacementOf(w)
            if cur then
                if cur.alignY ~= pl0.alignY
                    or cur.posY ~= pl0.posY
                    or cur.highPosY ~= pl0.highPosY then
                    pcall(function() w:SetPlacementPlain(pl0) end)
                end
            end
        end
    end
end

local SNAPSHOT_NAMES = {
    "ActionBar", "wtActionBar",
    "AddLeft", "wtAddLeft",
    "AddRight", "wtAddRight",
    "Experience", "wtExperience",
    "SoulExperience", "wtSoulExperience",
}

local function SnapshotIsStale()
    if not CACHE.snapshot then return false end
    local n, dead = 0, 0
    for w in pairs(CACHE.snapshot) do
        n = n + 1
        if not Alive(w) then dead = dead + 1 end
    end
    return n > 0 and dead > 0
end

local function CaptureSnapshot()
    if CACHE.snapshot then
        if not SnapshotIsStale() then return end
        ResetLayoutCaches()
    end
    local snap = {}
    local function Put(w)
        if not Alive(w) then return end
        local pl = PlacementOf(w)
        if not pl then return end
        local r = RectOf(w)
        snap[w] = {
            pl = pl,
            y1 = r and r.y1 or nil,
            y2 = r and r.y2 or nil
        }
    end

    Put(CACHE.expBar)
    Put(CACHE.soulBar)
    Put(CACHE.addLeft)
    Put(CACHE.addRight)

    local form = ActionForm()
    if Alive(form) then
        for _, name in ipairs(SNAPSHOT_NAMES) do
            Put(ChildOf(form, name))
        end
    end

    if next(snap) ~= nil then CACHE.snapshot = snap end
end

local function CaptureWidget(w)
    if not Shown(w) then return nil end

    local snap = CACHE.snapshot and CACHE.snapshot[w]
    local pl, y1, y2
    if snap then
        pl, y1, y2 = snap.pl, snap.y1, snap.y2
    else
        pl = PlacementOf(w)
        local r = RectOf(w)
        if r then y1, y2 = r.y1, r.y2 end
    end
    if not pl then return nil end
    if type(y1) ~= "number" or type(y2) ~= "number" then return nil end
    if y2 - y1 < 1 then return nil end

    local field = VerticalField(pl)
    local y = pl[field]
    if type(y) ~= "number" then return nil end
    return {
        w = w,
        field = field,
        y = y,
        y1 = y1,
        y2 = y2
    }
end

local function BuildBaseSlots()
    local exp = CaptureWidget(CACHE.expBar)
    local soul = CaptureWidget(CACHE.soulBar)
    local left = CaptureWidget(CACHE.addLeft)
    local right = CaptureWidget(CACHE.addRight)

    local add = left or right
    if not add then return nil end
    if not exp and not soul then return nil end

    add.extra = (left and right) and right or nil

    local slots = { add }
    if soul then slots[#slots + 1] = soul end
    if exp then slots[#slots + 1] = exp end

    for _, slot in ipairs(slots) do
        if slot == add then slot.key = "add"
        elseif slot == soul then slot.key = "soul"
        else slot.key = "exp" end
    end

    table.sort(slots, function(a, b) return a.y1 < b.y1 end)
    return { slots = slots, scaleY = VirtualScaleY() }
end

local function BuildPlacementFromSnapshot(w, field, value)
    local pl = PlacementOf(w)
    if not pl then return nil end

    local out = { alignX = pl.alignX, alignY = pl.alignY }

    if pl.alignX == WIDGET_ALIGN_HIGH then
        out.highPosX = pl.highPosX
    elseif pl.alignX == WIDGET_ALIGN_BOTH then
        out.posX = pl.posX
        out.highPosX = pl.highPosX
    else
        out.posX = pl.posX
    end

    out.posY = pl.posY
    out.highPosY = pl.highPosY

    if pl.alignY ~= WIDGET_ALIGN_BOTH and type(pl.sizeY) == "number" then
        out.sizeY = pl.sizeY
    end
    if pl.alignX ~= WIDGET_ALIGN_BOTH and type(pl.sizeX) == "number" then
        out.sizeX = pl.sizeX
    end

    out[field] = value
    return out
end

local function SetY(w, baseY)
    if not Alive(w) then return false end
    local pl = PlacementOf(w)
    if not pl then return false end
    local field = VerticalField(pl)
    local cur = pl[field]
    if type(cur) ~= "number" then return false end
    if math.abs(cur - baseY) <= EPS then return true end
    local out = BuildPlacementFromSnapshot(w, field, baseY)
    if not out then return false end
    pcall(function() w:SetPlacementPlain(out) end)
    return true
end

local function RestoreBase()
    local base = CACHE.base
    if not base then return end
    for _, slot in ipairs(base.slots) do
        SetY(slot.w, slot.y)
        if slot.extra then SetY(slot.extra.w, slot.extra.y) end
    end
end

local function ShiftWidget(w, baseY, deltaPixels)
    local base = CACHE.base
    if not base then return false end
    local scale = base.scaleY or VirtualScaleY()
    if not scale then return false end
    local pl = PlacementOf(w)
    if not pl then return false end
    local field = VerticalField(pl)
    local cur = pl[field]
    if type(cur) ~= "number" then return false end

    local deltaVirtual = deltaPixels * scale
    if field == "highPosY" then deltaVirtual = -deltaVirtual end
    local target = baseY + deltaVirtual
    if math.abs(cur - target) <= EPS then return true end

    local out = BuildPlacementFromSnapshot(w, field, target)
    if not out then return false end
    pcall(function() w:SetPlacementPlain(out) end)

    local after = PlacementOf(w)
    if after and type(after[field]) == "number"
        and math.abs(after[field] - target) > EPS then
        return false
    end
    return true
end

local LIFT_PX = 15

local function ApplyLayout(cfg, exists)
    local base = CACHE.base
    local slots = base.slots

    local addSlot, barSlots = nil, {}
    for _, slot in ipairs(slots) do
        if slot.key == "add" then
            addSlot = slot
        else
            barSlots[#barSlots + 1] = slot
        end
    end
    if not addSlot or #barSlots == 0 then return 0 end

    local activeBars = {}
    for _, slot in ipairs(barSlots) do
        local on
        if slot.key == "exp" then
            on = exists.exp and not cfg.hideCharExpPanel
        else
            on = exists.soul and not cfg.hideSoulExpPanel
        end
        if on then activeBars[#activeBars + 1] = slot end
    end

    local moved = 0
    local function Move(w, slot, delta)
        if math.abs(delta) <= 0.5 then
            SetY(w, slot.y)
            return
        end
        if ShiftWidget(w, slot.y, delta) then moved = moved + 1 end
    end

    if #activeBars == #barSlots then
        Move(addSlot.w, addSlot, 0)
        if addSlot.extra then Move(addSlot.extra.w, addSlot.extra, 0) end
        for _, slot in ipairs(barSlots) do Move(slot.w, slot, 0) end
        return 0
    end

    local bottomSlot = barSlots[1]
    for _, slot in ipairs(barSlots) do
        if slot.y1 > bottomSlot.y1 then bottomSlot = slot end
    end

    local addDelta
    if #activeBars == 1 then
        local bar = activeBars[1]
        Move(bar.w, bar, bottomSlot.y1 - bar.y1)
        for _, slot in ipairs(barSlots) do
            if slot ~= bar then Move(slot.w, slot, 0) end
        end
        local overlap = addSlot.y2 - barSlots[1].y1
        addDelta = (bottomSlot.y1 + overlap) - addSlot.y2
    else
        local blockBottom = 0
        for _, slot in ipairs(slots) do
            if slot.y2 > blockBottom then blockBottom = slot.y2 end
        end
        addDelta = (blockBottom - LIFT_PX) - addSlot.y2
        for _, slot in ipairs(barSlots) do Move(slot.w, slot, 0) end
    end

    Move(addSlot.w, addSlot, addDelta)
    if addSlot.extra then Move(addSlot.extra.w, addSlot.extra, addDelta) end

    return moved
end

local function ApplySpellBack(mode)
    local ext, mono = CACHE.backExtended, CACHE.backMono
    if not Alive(ext) and not Alive(mono) then return end

    if Alive(CACHE.backParent) and not Shown(CACHE.backParent) then return end

    local wantExt, wantMono
    if mode == "compact" then
        wantExt, wantMono = false, true
    elseif mode == "classic" then
        wantExt, wantMono = true, false
    else
        wantExt, wantMono = false, false
    end

    if Alive(ext) and Shown(ext) ~= wantExt then
        pcall(function() ext:Show(wantExt) end)
    end
    if Alive(mono) and Shown(mono) ~= wantMono then
        pcall(function() mono:Show(wantMono) end)
    end
end

local function ClassPanelForm()
    if Alive(CACHE.classPanel) then return CACHE.classPanel end
    local okClass, className = pcall(function() return avatar.GetClass() end)
    if not okClass or type(className) ~= "string" then return nil end
    local addonName = CLASS_ADDONS[className]
    if not addonName then return nil end
    local form = FormOf(addonName)
    if not Alive(form) then return nil end
    CACHE.classPanel = form
    return form
end

local function ClassBackdrop()
    local widgetName = CLASS_BACKDROP_WIDGET
    local okCls, cls = pcall(function() return avatar.GetClass() end)
    if okCls and type(cls) == "string" then
        local tw = CLASS_BACKDROP_TWEAK[cls]
        if tw and type(tw.widget) == "string" then
            widgetName = tw.widget
        end
    end

    CACHE.classBackdrops = CACHE.classBackdrops or {}
    local w = CACHE.classBackdrops[widgetName]
    if Alive(w) then
        CACHE.classBackdrop = w
        return w
    end

    if not mainForm then return nil end

    local desc = S.GetAddonWidget and S.GetAddonWidget(CLASS_BACKDROP_GROUP, widgetName)
    if not desc then return nil end
    local ok, created = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
    if not ok or not Alive(created) then return nil end
    pcall(function() created:SetName("InterfacerClassBackdrop_" .. widgetName) end)
    pcall(function() created:SetTransparentInput(true) end)
    pcall(function() created:SetPriority(-5) end)
    CACHE.classBackdrops[widgetName] = created
    CACHE.classBackdrop = created
    return created
end

local function HideOtherClassBackdrops(keep)
    if not CACHE.classBackdrops then return end
    for _, w in pairs(CACHE.classBackdrops) do
        if w ~= keep and Alive(w) and Shown(w) then
            pcall(function() w:Show(false) end)
        end
    end
end

local function HideAllClassBackdrops()
    HideOtherClassBackdrops(nil)
end

local function ApplyClassPanelVisibility(mode)
    local form = ClassPanelForm()
    if not Alive(form) then return end

    if mode == "off" then
        if Shown(form) then
            pcall(function() form:Show(false) end)
            CACHE.classPanelHidden = true
        end
        return
    end

    if CACHE.classPanelHidden then
        CACHE.classPanelHidden = false
        pcall(function() form:Show(true) end)
    end
end

local function ApplyClassBackdrop(mode, shiftReal)
    local w = ClassBackdrop()

    if mode ~= "backdrop" then
        HideAllClassBackdrops()
        return
    end

    if not Alive(w) then return end

    local form = ClassPanelForm()

    if not Alive(form) then
        HideAllClassBackdrops()
        return
    end

    if CACHE.classBackdropParent ~= form then
        if not pcall(function() form:AddChild(w) end) then return end
        CACHE.classBackdropParent = form
    end
    pcall(function() w:SetPriority(-1) end)

    shiftReal = shiftReal or CACHE.classBackdropShift or 0

    local okP, conv = pcall(function() return common.GetPosConverterParams() end)
    if not okP or type(conv) ~= "table"
        or type(conv.fullVirtualSizeY) ~= "number" or type(conv.realSizeY) ~= "number"
        or type(conv.realSizeX) ~= "number"
        or conv.realSizeY <= 0 or conv.realSizeX <= 0 then
        return
    end

    local scaleY = conv.fullVirtualSizeY / conv.realSizeY
    if scaleY <= 0 then return end

    local fr = RectOf(form)
    if not fr or type(fr.x1) ~= "number" or type(fr.y1) ~= "number" then
        if Shown(w) then pcall(function() w:Show(false) end) end
        return
    end

    local posX = CLASS_BACKDROP_REL_X
    local sizeX = CLASS_BACKDROP_W
    local offsetY = CLASS_BACKDROP_OFFSET_Y

    local okClass, className = pcall(function() return avatar.GetClass() end)
    if okClass and type(className) == "string" then
        local tweak = CLASS_BACKDROP_TWEAK[className]
        if tweak then
            posX = posX + (tonumber(tweak.x) or 0)
            if type(tweak.width) == "number" then
                sizeX = tweak.width
            end
            if type(tweak.y) == "number" then
                local sp = S.genCfg and S.genCfg.spellPanelMode
                if sp == "compact" or sp == "modern" then
                    offsetY = offsetY - tweak.y
                end
            end
        end
    end

    if not CACHE.classClipCleared then
        CACHE.classClipCleared = true
        local node = form
        local guard = 0
        while Alive(node) and guard < 6 do
            pcall(function() node:SetClipContent(false) end)
            guard = guard + 1
            local okP, parent = pcall(function() return node:GetParent() end)
            if not okP or not Alive(parent) then break end
            node = parent
        end
    end

    local absY = (conv.fullVirtualSizeY - CLASS_BACKDROP_H - offsetY) / scaleY
    local posY = absY - fr.y1

    pcall(function()
        w:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            posX = posX,
            sizeX = sizeX,
            alignY = WIDGET_ALIGN_LOW_ABS,
            posY = posY,
            sizeY = CLASS_BACKDROP_H
        })
    end)

    if not Shown(w) then pcall(function() w:Show(true) end) end
    HideOtherClassBackdrops(w)
end

local CENTER_CHILD_NAMES = {
    "ActionBar", "wtActionBar",
    "AddLeft", "wtAddLeft",
    "AddRight", "wtAddRight",
    "Experience", "wtExperience",
    "SoulExperience", "wtSoulExperience",
}

local CENTER_SHIFT_ONLY_NAMES = {
    "ActionBarBack", "wtActionBarBack",
}

local CENTER_MAX_WIDTH_RATIO = 0.8

local function CollectChildren(form, screenWReal)
    local list = {}
    if not Alive(form) then return list end
    local limit = (screenWReal or 0) * CENTER_MAX_WIDTH_RATIO
    for _, name in ipairs(CENTER_CHILD_NAMES) do
        local ch = ChildOf(form, name)
        if Alive(ch) then
            local r = RectOf(ch)
            if r and type(r.x2) == "number" and type(r.x1) == "number" then
                local wReal = r.x2 - r.x1
                if wReal > 0 and (limit <= 0 or wReal < limit) then
                    list[#list + 1] = ch
                end
            end
        end
    end
    return list
end

local function CollectShiftOnly(form)
    local list = {}
    if not Alive(form) then return list end
    for _, backName in ipairs({ "ActionBarBack", "wtActionBarBack" }) do
        local back = ChildOf(form, backName)
        if Alive(back) then
            for _, sub in ipairs({ "Mono", "wtMono" }) do
                local ch = ChildOf(back, sub)
                if Alive(ch) and RectOf(ch) then list[#list + 1] = ch end
            end
        end
    end
    return list
end

local function LayoutActionBarSlots(form)
    local bar = ChildOf(form, "ActionBar") or ChildOf(form, "wtActionBar")
    if not Alive(bar) then return end

    if not CACHE.abSlotList then
        local ok, kids = pcall(function() return bar:GetNamedChildren() end)
        if not ok or type(kids) ~= "table" then return end

        local slots = {}
        for name, ch in pairs(kids) do
            if Alive(ch) then
                local r = RectOf(ch)
                if r and type(r.x1) == "number" and type(r.x2) == "number" then
                    local wReal = r.x2 - r.x1
                    local hReal = r.y2 - r.y1
                    if wReal > 20 and hReal > 20
                        and math.abs(wReal - hReal) <= (wReal * 0.5) then
                        local nm = tostring(name)
                        slots[#slots + 1] = {
                            w = ch,
                            name = nm,
                            index = tonumber(nm:match("(%d+)")),
                            wReal = wReal
                        }
                    end
                end
            end
        end
        if #slots < 4 then return end

        table.sort(slots, function(a, b)
            if a.index and b.index then return a.index < b.index end
            if a.index then return true end
            if b.index then return false end
            return a.name < b.name
        end)
        CACHE.abSlotList = slots
        CACHE.abSlotWidth = slots[1].wReal
    end

    local slots = CACHE.abSlotList
    local n = #slots
    if n < 2 then return end

    local sx = VirtualScaleX()
    if not sx or sx <= 0 then return end

    local conv
    local okP, p = pcall(function() return common.GetPosConverterParams() end)
    if okP and type(p) == "table" then conv = p end
    if not conv or type(conv.realSizeX) ~= "number" or conv.realSizeX <= 0 then
        return
    end

    local wReal = CACHE.abSlotWidth or 0
    if wReal <= 0 then return end

    local minGap = nil
    for i = 1, n - 1 do
        local ra = RectOf(slots[i].w)
        local rb = RectOf(slots[i + 1].w)
        if ra and rb then
            local gap = rb.x1 - ra.x2
            if gap >= 0 and (minGap == nil or gap < minGap) then
                minGap = gap
            end
        end
    end
    if minGap == nil or minGap < 0 then minGap = 0 end

    local step = wReal + minGap
    local totalW = n * wReal + (n - 1) * minGap
    local startReal = (conv.realSizeX - totalW) / 2

    for i, item in ipairs(slots) do
        if Alive(item.w) then
            local cur = RectOf(item.w)
            local pl = PlacementOf(item.w)
            if cur and pl then
                local targetReal = startReal + (i - 1) * step
                local deltaReal = targetReal - cur.x1
                if math.abs(deltaReal) > 0.5 then
                    local out = { alignX = pl.alignX, alignY = pl.alignY }
                    local d = deltaReal * sx

                    if pl.alignX == WIDGET_ALIGN_HIGH then
                        out.highPosX = (pl.highPosX or 0) - d
                    elseif pl.alignX == WIDGET_ALIGN_BOTH then
                        out.posX = (pl.posX or 0) + d
                        out.highPosX = (pl.highPosX or 0) - d
                    else
                        out.posX = (pl.posX or 0) + d
                    end

                    out.posY = pl.posY
                    out.highPosY = pl.highPosY
                    if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
                    if pl.alignY ~= WIDGET_ALIGN_BOTH
                        and type(pl.sizeY) == "number" then
                        out.sizeY = pl.sizeY
                    end

                    pcall(function() item.w:SetPlacementPlain(out) end)
                end
            end
        end
    end
end

local MODERN_LIFT_REAL = 50

local MODERN_SINGLE_UP = 10

local MODERN_SOUL_DOWN = 7

local CLASS_PANEL_EXTRA_LEFT = 20

local CLASS_PANEL_TWEAK = {
    DRUID = { extraLeft = 40, downReal = 12 },
    NECROMANCER = { extraLeft = 40, downReal = 12 },
    ENGINEER = { extraLeft = 20 },
    MAGE = { extraLeft = 30 },
    PSIONIC = { extraLeft = 30, downReal = 5 },
    WARLOCK = { extraLeft = 40 },
    PALADIN = { extraLeft = 20 },
}

local MODERN_LIFT_NAMES = {
    "ActionBar", "wtActionBar",
}

local MODERN_ADD_DOWN = 17
local MODERN_ADD_SQUEEZE = 13

local MODERN_ADD_OVERLAP = 7

local function AlignAddsToActionBar(form)
    local bar = ChildOf(form, "ActionBar") or ChildOf(form, "wtActionBar")
    if not Alive(bar) then return end
    local barRect = RectOf(bar)
    if not barRect or type(barRect.y1) ~= "number" then return end

    local sy = VirtualScaleY()
    if not sy or sy <= 0 then return end

    local conv
    local okP, p = pcall(function() return common.GetPosConverterParams() end)
    if okP and type(p) == "table" then conv = p end
    if not conv or type(conv.realSizeY) ~= "number" or conv.realSizeY <= 0 then
        return
    end

    local targetBottomReal = barRect.y1 + MODERN_ADD_OVERLAP

    local function AlignOne(w)
        if not Alive(w) then return end
        local pl = PlacementOf(w)
        local r = RectOf(w)
        if not pl or not r then return end

        local hReal = r.y2 - r.y1
        if hReal <= 0 then return end

        local targetTopReal = targetBottomReal - hReal
        local deltaReal = targetTopReal - r.y1
        if math.abs(deltaReal) < 0.5 then return end

        local d = deltaReal * sy

        local out = { alignX = pl.alignX, alignY = pl.alignY }

        if pl.alignX == WIDGET_ALIGN_HIGH then
            out.highPosX = pl.highPosX
        elseif pl.alignX == WIDGET_ALIGN_BOTH then
            out.posX = pl.posX
            out.highPosX = pl.highPosX
        else
            out.posX = pl.posX
            if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
        end

        if pl.alignY == WIDGET_ALIGN_HIGH then
            out.highPosY = (pl.highPosY or 0) - d
            out.posY = pl.posY
        elseif pl.alignY == WIDGET_ALIGN_BOTH then
            out.posY = (pl.posY or 0) + d
            out.highPosY = (pl.highPosY or 0) - d
        else
            out.posY = (pl.posY or 0) + d
            out.highPosY = pl.highPosY
            if type(pl.sizeY) == "number" then out.sizeY = pl.sizeY end
        end

        pcall(function() w:SetPlacementPlain(out) end)
    end

    AlignOne(ChildOf(form, "AddLeft") or ChildOf(form, "wtAddLeft"))
    AlignOne(ChildOf(form, "AddRight") or ChildOf(form, "wtAddRight"))
end

local function ApplyModernVertical(mode)
    local form = ActionForm()
    if not Alive(form) then return end

    local conv
    local okP, p = pcall(function() return common.GetPosConverterParams() end)
    if okP and type(p) == "table" then conv = p end
    if not conv or type(conv.fullVirtualSizeY) ~= "number"
        or type(conv.realSizeY) ~= "number" or conv.realSizeY <= 0 then
        return
    end
    local sy = conv.fullVirtualSizeY / conv.realSizeY
    if sy <= 0 then return end

    local function LiftOne(w, downReal, hShiftReal)
        if not Alive(w) then return end
        local pl = PlacementOf(w)
        if not pl then return end

        if not CACHE.modernOrigins then CACHE.modernOrigins = {} end
        if not CACHE.modernOrigins[w] then
            local basePl = CACHE.snapshot and CACHE.snapshot[w] and CACHE.snapshot[w].pl
            local srcY = basePl or pl
            CACHE.modernOrigins[w] = {
                alignX = pl.alignX,
                posX = pl.posX,
                highPosX = pl.highPosX,
                sizeX = pl.sizeX,
                alignY = srcY.alignY,
                posY = srcY.posY,
                highPosY = srcY.highPosY,
                sizeY = srcY.sizeY
            }
        end
        local orig = CACHE.modernOrigins[w]
        if type(orig) ~= "table" then return end

        local out = { alignX = pl.alignX, alignY = orig.alignY }

        local sxLocal = VirtualScaleX() or 1
        local hOff = (hShiftReal or 0) * sxLocal
        if pl.alignX == WIDGET_ALIGN_HIGH then
            out.highPosX = (pl.highPosX or 0) - hOff
        elseif pl.alignX == WIDGET_ALIGN_BOTH then
            out.posX = (pl.posX or 0) + hOff
            out.highPosX = (pl.highPosX or 0) - hOff
        else
            out.posX = (pl.posX or 0) + hOff
            if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
        end

        local lift = (MODERN_LIFT_REAL - (downReal or 0)) * sy
        if orig.alignY == WIDGET_ALIGN_HIGH then
            out.highPosY = (orig.highPosY or 0) + lift
            out.posY = orig.posY
        elseif orig.alignY == WIDGET_ALIGN_BOTH then
            out.posY = (orig.posY or 0) + lift
            out.highPosY = (orig.highPosY or 0) + lift
        else
            out.posY = (orig.posY or 0) - lift
            out.highPosY = orig.highPosY
            if type(orig.sizeY) == "number" then out.sizeY = orig.sizeY end
        end

        pcall(function() w:SetPlacementPlain(out) end)
    end

    for _, name in ipairs(MODERN_LIFT_NAMES) do
        LiftOne(ChildOf(form, name))
    end
    local halfSqueeze = MODERN_ADD_SQUEEZE / 2
    LiftOne(ChildOf(form, "AddLeft") or ChildOf(form, "wtAddLeft"),
        MODERN_ADD_DOWN, halfSqueeze)
    LiftOne(ChildOf(form, "AddRight") or ChildOf(form, "wtAddRight"),
        MODERN_ADD_DOWN, -halfSqueeze)
    for _, w in ipairs(CollectShiftOnly(form)) do
        LiftOne(w)
    end

    AlignAddsToActionBar(form)

    local cfg = S.genCfg or {}
    local soulOn = Alive(CACHE.soulBar) and Shown(CACHE.soulBar)
        and not cfg.hideSoulExpPanel
    local expOn = Alive(CACHE.expBar) and Shown(CACHE.expBar)
        and not cfg.hideCharExpPanel

    local function PlaceBar(w, highPosY)
        if not Alive(w) then return end
        local pl = PlacementOf(w)
        if not pl then return end
        local h = pl.sizeY
        if type(h) ~= "number" or h <= 0 then
            local r = RectOf(w)
            if r then h = (r.y2 - r.y1) / sy end
        end
        if type(h) ~= "number" or h <= 0 then return end

        local out = { alignX = pl.alignX, alignY = WIDGET_ALIGN_HIGH }
        if pl.alignX == WIDGET_ALIGN_HIGH then
            out.highPosX = pl.highPosX
        elseif pl.alignX == WIDGET_ALIGN_BOTH then
            out.posX = pl.posX
            out.highPosX = pl.highPosX
        else
            out.posX = pl.posX
            if type(pl.sizeX) == "number" then out.sizeX = pl.sizeX end
        end
        out.highPosY = highPosY
        out.sizeY = h
        pcall(function() w:SetPlacementPlain(out) end)
    end

    if soulOn and expOn then
        local expPl = PlacementOf(CACHE.expBar)
        local expH = expPl and expPl.sizeY or 0
        if type(expH) ~= "number" or expH <= 0 then
            local r = RectOf(CACHE.expBar)
            if r then expH = (r.y2 - r.y1) / sy end
        end
        if type(expH) ~= "number" or expH <= 0 then expH = 0 end

        local soulPos = expH - MODERN_SOUL_DOWN * sy
        if soulPos < 0 then soulPos = 0 end

        PlaceBar(CACHE.expBar, 0)
        PlaceBar(CACHE.soulBar, soulPos)
    else
        local upVirt = MODERN_SINGLE_UP * sy
        if soulOn then
            PlaceBar(CACHE.soulBar, upVirt)
        elseif expOn then
            PlaceBar(CACHE.expBar, upVirt)
        end
    end
end

local function RestoreModernVertical()
    if not CACHE.modernOrigins then return end
    for w, orig in pairs(CACHE.modernOrigins) do
        if Alive(w) and type(orig) == "table" then
            local out = { alignX = orig.alignX, alignY = orig.alignY }

            out.posX = orig.posX
            out.highPosX = orig.highPosX
            if type(orig.sizeX) == "number" then out.sizeX = orig.sizeX end

            out.posY = orig.posY
            out.highPosY = orig.highPosY
            if type(orig.sizeY) == "number" then out.sizeY = orig.sizeY end

            pcall(function() w:SetPlacementPlain(out) end)
        end
    end
    CACHE.modernOrigins = nil

    if CACHE.abSlotOrigins then
        for _, item in ipairs(CACHE.abSlotOrigins) do
            if Alive(item.w) and item.pl then
                pcall(function() item.w:SetPlacementPlain(item.pl) end)
            end
        end
        CACHE.abSlotOrigins = nil
    end
end

local function ApplySpellCentering(mode)
    local form = ActionForm()
    if not Alive(form) then return end

    local needCenter = (mode == "compact" or mode == "modern")

    if mode ~= "modern" and CACHE.modernOrigins then
        RestoreModernVertical()
    end

    if not needCenter then
        local function RestoreXOnly(w, pl0)
            if not Alive(w) or not pl0 then return end
            local cur = PlacementOf(w)
            if not cur then
                pcall(function() w:SetPlacementPlain(pl0) end)
                return
            end
            local out = { alignX = pl0.alignX, alignY = cur.alignY }
            out.posX = pl0.posX
            out.highPosX = pl0.highPosX
            if type(pl0.sizeX) == "number" then out.sizeX = pl0.sizeX end
            out.posY = cur.posY
            out.highPosY = cur.highPosY
            if type(cur.sizeY) == "number" then out.sizeY = cur.sizeY end
            pcall(function() w:SetPlacementPlain(out) end)
        end

        if CACHE.spellCenterOrigins then
            for w, pl0 in pairs(CACHE.spellCenterOrigins) do
                RestoreXOnly(w, pl0)
            end
            CACHE.spellCenterOrigins = nil
        end
        if CACHE.classPanelShiftOrigin then
            local cp = ClassPanelForm()
            if Alive(cp) then
                pcall(function() cp:SetPlacementPlain(CACHE.classPanelShiftOrigin) end)
            end
            CACHE.classPanelShiftOrigin = nil
        end
        if CACHE.spellShiftOnlyOrigins then
            for w, pl0 in pairs(CACHE.spellShiftOnlyOrigins) do
                RestoreXOnly(w, pl0)
            end
            CACHE.spellShiftOnlyOrigins = nil
        end
        CACHE.classBackdropShift = nil
        if CACHE.classBackdrop and Shown(CACHE.classBackdrop) then
            ApplyClassBackdrop("backdrop", 0)
        end
        CACHE.spellCenterOn = false
        return
    end

    local conv
    local okP, p = pcall(function() return common.GetPosConverterParams() end)
    if okP and type(p) == "table" then conv = p end
    if not conv or type(conv.fullVirtualSizeX) ~= "number" then return end
    local sx = VirtualScaleX()
    if not sx or sx <= 0 then return end

    local targets = CollectChildren(form, conv.realSizeX)
    if #targets == 0 then return end

    if not CACHE.spellCenterOrigins then
        CACHE.spellCenterOrigins = {}
        for _, w in ipairs(targets) do
            local pl0 = PlacementOf(w)
            if pl0 then CACHE.spellCenterOrigins[w] = pl0 end
        end

        local minX, maxX
        for _, w in ipairs(targets) do
            local r = RectOf(w)
            if r then
                if not minX or r.x1 < minX then minX = r.x1 end
                if not maxX or r.x2 > maxX then maxX = r.x2 end
            end
        end
        if not minX or not maxX then return end
        CACHE.spellCenterOrigLeft = minX
        CACHE.spellCenterWidthReal = maxX - minX
    end

    local widthReal = CACHE.spellCenterWidthReal
    if not widthReal or widthReal <= 0 then return end
    local widthVirt = widthReal * sx

    local targetLeftVirt = (conv.fullVirtualSizeX - widthVirt) / 2
    if targetLeftVirt < 0 then targetLeftVirt = 0 end

    local deltaReal = targetLeftVirt / sx - CACHE.spellCenterOrigLeft

    if math.abs(deltaReal) < 0.5 then
        deltaReal = 0
    end

    local function RestoreXOnly(w, pl0)
        if not Alive(w) or not pl0 then return end
        local cur = PlacementOf(w)
        if not cur then
            pcall(function() w:SetPlacementPlain(pl0) end)
            return
        end
        local out = { alignX = pl0.alignX, alignY = cur.alignY }
        out.posX = pl0.posX
        out.highPosX = pl0.highPosX
        if type(pl0.sizeX) == "number" then out.sizeX = pl0.sizeX end
        out.posY = cur.posY
        out.highPosY = cur.highPosY
        if type(cur.sizeY) == "number" then out.sizeY = cur.sizeY end
        pcall(function() w:SetPlacementPlain(out) end)
    end

    for w, pl0 in pairs(CACHE.spellCenterOrigins) do
        if Alive(w) then
            RestoreXOnly(w, pl0)
            if deltaReal ~= 0 then ShiftWidgetX(w, deltaReal) end
        end
    end

    for _, w in ipairs(CollectShiftOnly(form)) do
        local key = w
        if not CACHE.spellCenterOrigins[key] then
            if not CACHE.spellShiftOnlyOrigins then
                CACHE.spellShiftOnlyOrigins = {}
            end
            if not CACHE.spellShiftOnlyOrigins[key] then
                CACHE.spellShiftOnlyOrigins[key] = PlacementOf(w)
            end
        end
        local pl0 = CACHE.spellShiftOnlyOrigins and CACHE.spellShiftOnlyOrigins[key]
        if pl0 then
            RestoreXOnly(w, pl0)
            if deltaReal ~= 0 then ShiftWidgetX(w, deltaReal) end
        end
    end

    if mode == "modern" then
        ApplyModernVertical(mode)
    end

    local cp = ClassPanelForm()
    local classExtra = 0
    local classDownReal = 0
    if mode == "compact" or mode == "modern" then
        classExtra = -CLASS_PANEL_EXTRA_LEFT
        local okCls, cls = pcall(function() return avatar.GetClass() end)
        if okCls and type(cls) == "string" then
            local tw = CLASS_PANEL_TWEAK[cls]
            if tw then
                if type(tw.extraLeft) == "number" then
                    classExtra = classExtra - tw.extraLeft
                end
                if type(tw.downReal) == "number" then
                    classDownReal = tw.downReal
                end
            end
        end
    end
    if Alive(cp) then
        if not CACHE.classPanelShiftOrigin then
            CACHE.classPanelShiftOrigin = PlacementOf(cp)
        end
        if CACHE.classPanelShiftOrigin then
            pcall(function() cp:SetPlacementPlain(CACHE.classPanelShiftOrigin) end)
            ShiftWidgetX(cp, deltaReal + classExtra)
            if classDownReal > 0 then
                ShiftWidgetY(cp, -classDownReal)
            end
        end
    end

    CACHE.classBackdropShift = deltaReal + classExtra
    local cb = CACHE.classBackdrop
    if Alive(cb) and Shown(cb) then
        ApplyClassBackdrop("backdrop", deltaReal + classExtra)
    end

    CACHE.spellCenterOn = true
end

local function SPD_FlagsVis(w)
    if not Alive(w) then return nil end
    local okX, vx = pcall(function() return w:IsVisibleEx() end)
    if not okX then
        local okV, v = pcall(function() return w:IsVisible() end)
        if not okV then return nil end
        return v == true
    end
    return vx == true
end

local function SPD_FindChildDeep(root, name, depth)
    if not Alive(root) or depth > 4 then return nil end
    local ok, w = pcall(root.GetChildUnchecked, root, name, false)
    if ok and Alive(w) then return w end
    local okK, kids = pcall(root.GetNamedChildren, root)
    if not okK or type(kids) ~= "table" then return nil end
    for _, ch in pairs(kids) do
        if Alive(ch) then
            local found = SPD_FindChildDeep(ch, name, depth + 1)
            if found then return found end
        end
    end
    return nil
end

local function SPD_SpellPanelSlotsVisible()
    local main = stateMainForm
    if not main then return false end
    local sp = nil
    for _, nm in ipairs({ "SpellPanel", "ContextSpellPanel" }) do
        local ok, w = pcall(main.GetChildUnchecked, main, nm, false)
        if ok and Alive(w) then sp = w break end
    end
    if not Alive(sp) then return false end
    local spells = SPD_FindChildDeep(sp, "Spells", 0)
    if not Alive(spells) then return false end
    local vis = SPD_FlagsVis(spells)
    return vis == true
end

local function PanelHiddenByGame()
    local form = ActionForm()
    if not Alive(form) then return false end
    local v = SPD_FlagsVis(form)
    if v == nil then return false end
    return v ~= true
end

function S.PANEL_SpecialActive()
    if SPD_SpellPanelSlotsVisible() then return true end
    return PanelHiddenByGame()
end

local SPECIAL_BAR_NAMES = {
    "ActionBar", "wtActionBar",
    "AddLeft", "wtAddLeft",
    "AddRight", "wtAddRight",
    "ActionBarBack", "wtActionBarBack",
    "wtExperience", "Experience",
    "wtSoulExperience", "SoulExperience",
}

local function SPD_ForEachBarWidget(form, fn)
    if not Alive(form) then return end
    for _, nm in ipairs(SPECIAL_BAR_NAMES) do
        local w = ChildOf(form, nm)
        if Alive(w) then fn(w) end
    end
    local back = ChildOf(form, "ActionBarBack") or ChildOf(form, "wtActionBarBack")
    if Alive(back) then
        for _, nm in ipairs({ "Extended", "wtExtended", "Mono", "wtMono" }) do
            local w = ChildOf(back, nm)
            if Alive(w) then fn(w) end
        end
    end
end

local function SPD_HideBarForSpecial()
    local form = ActionForm()
    if not Alive(form) then return end
    CACHE.specialHid = CACHE.specialHid or {}
    local hid = CACHE.specialHid
    SPD_ForEachBarWidget(form, function(w)
        local v = SPD_FlagsVis(w)
        if v == true then
            hid[w] = true
            pcall(w.Show, w, false)
        end
    end)
end

local function SPD_RestoreBarAfterSpecial()
    local hid = CACHE.specialHid
    if not hid then return end
    CACHE.specialHid = nil
    for w in pairs(hid) do
        if Alive(w) then
            local v = SPD_FlagsVis(w)
            if v ~= true then pcall(w.Show, w, true) end
        end
    end
end
function S.PANEL_ApplyVisibility()
    local cfg = S.genCfg
    if not cfg then return end

    if S.PANEL_SpecialActive and S.PANEL_SpecialActive() then
        SPD_HideBarForSpecial()
        return
    end
    SPD_RestoreBarAfterSpecial()

    Resolve()

    CaptureSnapshot()

    CaptureBarOrigins()

    ApplySpellBack(cfg.spellPanelMode)

    ApplyClassPanelVisibility(cfg.classPanelMode)

    ApplyClassBackdrop(cfg.classPanelMode)

    local exists = {
        exp = Shown(CACHE.expBar),
        soul = Shown(CACHE.soulBar)
    }

    Fade(CACHE.expBar, cfg.hideCharExpPanel)
    Fade(CACHE.soulBar, cfg.hideSoulExpPanel)

    if CACHE.resetPending then
        CACHE.resetPending = false
        RestoreBase()
        CACHE.base = nil
    end

    local sig = tostring(exists.exp) .. "/" .. tostring(exists.soul)
    if CACHE.base and CACHE.base.sig ~= sig then
        RestoreBase()
        CACHE.base = nil
    end

    if CACHE.lastPanelMode == "modern" and cfg.spellPanelMode ~= "modern" then
        RestoreBarOrigins()
    end
    CACHE.lastPanelMode = cfg.spellPanelMode

    local hiding = cfg.hideCharExpPanel or cfg.hideSoulExpPanel

    if not hiding then
        if CACHE.base then RestoreBase() end
        CACHE.base = nil
    else
        if not CACHE.base then
            CACHE.base = BuildBaseSlots()
            if CACHE.base then CACHE.base.sig = sig end
        end
        if CACHE.base then
            ApplyLayout(cfg, exists)
        end
    end

    ApplySpellCentering(cfg.spellPanelMode)

    if cfg.spellPanelMode == "modern" then
        local form = ActionForm()
        if Alive(form) then LayoutActionBarSlots(form) end
    end
end

function S.PANEL_OnPosConverterChanged()
    CACHE.resetPending = true
end

function S.PANEL_OnAvatarChanged()
    ResetLayoutCaches()
end

function S.PANEL_FrameStep()
    if not S.genCfg then return end
    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if CACHE.nextRunMs and nowMs < CACHE.nextRunMs then return end
    CACHE.nextRunMs = nowMs + RUN_INTERVAL_MS
    S.PANEL_ApplyVisibility()
end
