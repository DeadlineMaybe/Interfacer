local S = Interfacer_S

local IC = {
    labels = {},
    desc = nil,
    seq = 0,
    frame = 0,
    lastMode = nil,
    wasEnabled = false,
    markers = {},
    widgets = {},
    scanned = {},
    api = {},
    apiReady = false,
    bindTries = 0,
    classCache = {},
    names = {},
    bound = {},
    classTex = {},
    icons = {},
    iconDesc = nil,
    classGroup = nil,
    memberTex = nil,
    styled = {},
    installed = false,
    installTries = 0,
    tickBound = false,
    tick = 0,
    popupBound = false,
    rawByWrapper = {}
}

local MODE_CLASS, MODE_CLASS_NAME, MODE_NAME = "class", "class_name", "name"
local ICON_SIZE = 18
local LABEL_W = 200
local LABEL_H = 18
local LABEL_GAP = 2

local CLASS_COLOR = {
    BARD        = { r = 0.4157, g = 0.9020, b = 0.8745 },
    DRUID       = { r = 1.0000, g = 0.4627, b = 0.2353 },
    ENGINEER    = { r = 0.5255, g = 0.6118, b = 0.6824 },
    MAGE        = { r = 0.4941, g = 0.6235, b = 1.0000 },
    NECROMANCER = { r = 0.8157, g = 0.2706, b = 0.2941 },
    PALADIN     = { r = 0.8118, g = 0.8627, b = 0.6078 },
    PRIEST      = { r = 1.0000, g = 0.8588, b = 0.6078 },
    PSIONIC     = { r = 0.8667, g = 0.4824, b = 0.9608 },
    STALKER     = { r = 0.5882, g = 0.8000, b = 0.3373 },
    WARLOCK     = { r = 0.5843, g = 0.4863, b = 1.0000 },
    WARRIOR     = { r = 0.5608, g = 0.4667, b = 0.2941 }
}
local CLASS_COLOR_MISS = { r = 0.85, g = 0.85, b = 0.85 }

function S.MMI_ClassColor(cn)
    if type(cn) == "string" then
        local c = CLASS_COLOR[cn] or CLASS_COLOR[string.upper(cn)]
        if c then return { r = c.r, g = c.g, b = c.b, a = 1 } end
    end
    return { r = CLASS_COLOR_MISS.r, g = CLASS_COLOR_MISS.g, b = CLASS_COLOR_MISS.b, a = 1 }
end

local LABEL_COLOR = "0xFF5FA8FF"
local LABEL_OUTLINE = "0xFF000000"

local function LabelFormat(centered, text)
    local align = "left"
    if centered then align = "center" end
    local body = "<body fontsize=\"14\" color=\"" .. LABEL_COLOR
        .. "\" outline=\"1\" outlinecolor=\"" .. LABEL_OUTLINE
        .. "\" alignx=\"" .. align .. "\" aligny=\"middle\">"
    if text ~= nil then return body .. text .. "</body>" end
    return body .. "<r name=\"value\"/></body>"
end

local MMI_PATCH = false

local MMI_WRITE = true

local Valid = S.MM_Valid
local Kill = S.MM_Kill
local Scale = S.MM_UiScale

local function RawOf(w)
    if not w then return nil end
    local cached = IC.rawByWrapper[w]
    if cached then return cached end
    local ok, raw = pcall(w.GetRaw, w)
    if not ok or raw == nil then return w end
    IC.rawByWrapper[w] = raw
    return raw
end

local function ReadField(w, key)
    local raw = RawOf(w)
    if not raw then return nil end
    local ok, v = pcall(function() return raw[key] end)
    if ok then return v end
    return nil
end

local function LitProbe(fn)
    local ok, value = pcall(fn)
    if ok then return value end
    return nil
end

local function Bind()
    local api = IC.api

    if IC.bindTries >= 3 then return end
    IC.bindTries = IC.bindTries + 1
    local function probe(key, fn)
        if api[key] == nil then api[key] = LitProbe(fn) end
    end
    probe("object", function() return object end)
    probe("group", function() return group end)
    probe("avatar", function() return avatar end)
    probe("cartographer", function() return cartographer end)
    probe("form", function() return mainForm end)
    probe("lowAbs", function() return WIDGET_ALIGN_LOW_ABS end)
    probe("ws", function() return userMods end)

    IC.apiReady = true
end

local function Enabled()
    return S.genCfg ~= nil
end

local function Mode()
    local m = S.genCfg and S.genCfg.minimapMarkerMode
    if m == MODE_NAME then return MODE_NAME end
    if m == MODE_CLASS_NAME or m == "avatar" then return MODE_CLASS_NAME end
    return MODE_CLASS
end

local function MemberType()
    local types = IC.api.types
    return types and types.MEMBER or nil
end

local ApplyMarker

local MARKER_TEMPLATE = "MarkMember"

local function OnMarkerPopup(payload)
    if type(payload) ~= "table" then return end
    local oid = payload.unitId
    if oid == nil then return end
    local name = payload.unitName
    local plain = name and tostring(name) or "?"
    local ws = IC.api.ws
    if ws and type(ws.FromWString) == "function" and name then
        local ok, s = pcall(ws.FromWString, name)
        if ok and type(s) == "string" then plain = s end
    end

    IC.names = IC.names or {}
    IC.names[oid] = { w = name, plain = plain }
end

local function PatchEvent()
    local ev = IC.api.event
    if type(ev) ~= "table" then return false end
    if ev.mmiPatched then return true end
    local send = ev.SendEventLocal
    if type(send) ~= "function" then return false end
    local okSet = pcall(function()
        ev.SendEventLocal = function(self, eventId, payload, ...)
            if eventId == "SCRIPT_LOCAL_MAP_MARKER_POPUP_SHOW" then
                pcall(OnMarkerPopup, payload)
            end
            return send(self, eventId, payload, ...)
        end
    end)
    if not okSet then return false end

    pcall(function() ev.mmiPatched = true end)
    return true
end

local function OnPopupEvent()
    return function(params)
        pcall(OnMarkerPopup, params)
    end
end

local function BindPopupEvents()
    if IC.popupBound then return true end
    if not (common and common.RegisterEventHandler) then return false end
    IC.popupBound = true
    for _, name in ipairs({ "SCRIPT_LOCAL_MAP_MARKER_POPUP_SHOW", "MAP_MARKER_POPUP_SHOW" }) do
        pcall(function() common.RegisterEventHandler(OnPopupEvent(), name) end)
    end
    return true
end

local function TrackWidget(w, templateName)
    if not w or templateName ~= MARKER_TEMPLATE then return end
    IC.widgets[w] = true
end

local function PatchFactory()
    local f = IC.api.factory
    if type(f) ~= "table" then return false end
    if f.mmiPatched then return true end
    local get = f.Get
    if type(get) ~= "function" then return false end
    f.Get = function(self, templateName)
        local w = get(self, templateName)
        if templateName == MARKER_TEMPLATE then
            pcall(TrackWidget, w, templateName)
        end
        return w
    end
    f.mmiPatched = true
    return true
end

local function RegisterMarker(w, oid)
    if not w then return end
    if oid == nil then
        for k, e in pairs(IC.markers) do
            if e.w == w then IC.markers[k] = nil end
        end
        return
    end
    local e = IC.markers[oid]
    if e and e.w == w then return end
    IC.markers[oid] = { w = w, oid = oid }
end

local function InstanceKey(w)
    local ok, id = pcall(function() return w:GetInstanceId() end)
    if ok and id ~= nil then return "w" .. tostring(id) end
    return nil
end

local function EntryKey(w, oid)
    if oid ~= nil then return "u" .. tostring(oid) end
    local k = InstanceKey(w)
    if k then return k end
    return "x" .. tostring(w)
end

local lmOut = {}
local lmSeen = {}
local lmBound = nil

local function LmPush(w, oid, name)
    if not Valid(w) then return end
    if lmSeen[w] then return end
    lmSeen[w] = true

    if oid == nil and lmBound then oid = lmBound[w] end
    local slot = lmOut[#lmOut + 1]
    if slot then
        slot.w = w
        slot.oid = oid
        slot.name = name
        slot.key = EntryKey(w, oid)
    else
        lmOut[#lmOut + 1] = { w = w, oid = oid, name = name, key = EntryKey(w, oid) }
    end
end

local function LiveMarkers()
    for i = #lmOut, 1, -1 do lmOut[i] = nil end
    for k in pairs(lmSeen) do lmSeen[k] = nil end
    lmBound = IC.bound

    local w, oid, e
    for w2 in pairs(IC.widgets) do
        if not Valid(w2) then
            IC.widgets[w2] = nil
            IC.styled[w2] = nil
        else
            LmPush(w2, ReadField(w2, "objectId"))
        end
    end
    for w2, e2 in pairs(IC.scanned) do
        if not Valid(w2) then
            IC.scanned[w2] = nil
            IC.styled[w2] = nil
        else
            LmPush(w2, ReadField(w2, "objectId"), e2.name)
        end
    end
    for oid2, e2 in pairs(IC.markers) do
        if Valid(e2.w) then
            local cur = ReadField(e2.w, "objectId")
            if cur == oid2 then
                LmPush(e2.w, oid2)
            else
                IC.markers[oid2] = nil
            end
        else
            IC.markers[oid2] = nil
        end
    end
    return lmOut
end

local function MemberTextures()
    if IC.memberTex ~= nil then return IC.memberTex end
    local fn = IC.api.addonTex
    if type(fn) ~= "function" then return nil end
    local party, raid
    local okP, p = pcall(fn, "MapEngine", "MarkMemberParty")
    if okP then party = p end
    local okR, r = pcall(fn, "MapEngine", "MarkMemberRaid")
    if okR then raid = r end
    if party == nil and raid == nil then return nil end
    IC.memberTex = { party = party, raid = raid }
    return IC.memberTex
end

local function TemplateOf(ch)
    local f = IC.api.factory
    if type(f) ~= "table" or type(f.GetTemplateName) ~= "function" then return nil end
    local ok, res = pcall(function() return f:GetTemplateName(ch) end)
    if ok and type(res) == "string" then return res end
    return nil
end

local function IsMemberWidget(ch, name)
    local tpl = TemplateOf(ch)
    if tpl ~= nil then return tpl == MARKER_TEMPLATE end
    if name and string.find(name, "MarkMember", 1, true)
        and not string.find(name, "Target", 1, true) then
        return true
    end
    local mt = MemberType()
    if mt ~= nil then
        local t = ReadField(ch, "type")
        if t == mt then return true end
    end
    local tex = MemberTextures()
    if tex then
        local okB, bg = pcall(function() return ch:GetBackgroundTexture() end)
        if okB and bg ~= nil and (bg == tex.party or bg == tex.raid) then return true end
    end
    return false
end

local function ChildNamed(parent, name)
    if not Valid(parent) then return nil end
    local ok, w = pcall(parent.GetChildUnchecked, parent, name, false)
    if ok and Valid(w) then return w end
    return nil
end

local markersCache = nil

local function MarkerContainer()
    if Valid(markersCache) then return markersCache end
    markersCache = nil

    local root = S.mm and S.mm.root
    if not Valid(root) then return nil end
    local square = S.mm and S.mm.square
    if not Valid(square) then square = ChildNamed(root, "Square") end
    if not Valid(square) then return nil end
    local map = ChildNamed(square, "Map")
    if not Valid(map) then return nil end
    local engine = ChildNamed(map, "MapEngine")
    if not Valid(engine) then return nil end
    local markers = ChildNamed(engine, "Markers")
    if not Valid(markers) then return nil end
    markersCache = markers
    return markers
end

function S.MMI_ResetContainerCache()
    markersCache = nil
end

local function CollectMarker(ch, name)
    if not IsMemberWidget(ch, name) then return end
    local e = IC.scanned[ch]
    if not e then
        IC.scanned[ch] = { w = ch, name = name }
    else
        e.name = name
    end
end

local function WalkTree(start, maxDepth, budget)
    local stack = { { w = start, d = 0 } }
    while #stack > 0 and budget.n > 0 do
        local item = table.remove(stack)
        budget.n = budget.n - 1
        local okC, chs = pcall(item.w.GetNamedChildren, item.w)
        if okC and type(chs) == "table" then
            for _, ch in ipairs(chs) do
                local okN, nm = pcall(ch.GetName, ch)
                local name = (okN and type(nm) == "string") and nm or ""
                if string.find(name, "Mark", 1, true) then
                    CollectMarker(ch, name)
                end
                if item.d < maxDepth then
                    stack[#stack + 1] = { w = ch, d = item.d + 1 }
                end
            end
        end
    end
end

local scanFallbackMs = 0
local SCAN_FALLBACK_EVERY_MS = 5000

local function ScanMarkers()
    local wt = MarkerContainer()
    if wt then
        local okC, chs = pcall(wt.GetNamedChildren, wt)
        if okC and type(chs) == "table" then
            for _, ch in ipairs(chs) do
                local okN, nm = pcall(ch.GetName, ch)
                local name = (okN and type(nm) == "string") and nm or ""
                CollectMarker(ch, name)
            end
        end
        return
    end

    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if (nowMs - scanFallbackMs) < SCAN_FALLBACK_EVERY_MS then return end
    scanFallbackMs = nowMs

    if S.mm then
        local budget = { n = 900 }
        if Valid(S.mm.square) then WalkTree(S.mm.square, 6, budget) end
    end
end

local function PatchMarkerClass(cls)
    if type(cls) ~= "table" then return false end
    if cls.mmiPatched then return true end
    local base = IC.api.monitor
    local assign = type(base) == "table" and base.Assign or cls.Assign
    local repaint = cls.Repaint
    if type(assign) ~= "function" then return false end
    cls.Assign = function(self, object)
        local ok, res = pcall(assign, self, object)

        IC.styled[self] = nil
        if not ok then return end
        pcall(RegisterMarker, self, object)
        return res
    end
    if type(repaint) == "function" then
        cls.Repaint = function(self, object)
            local ok, res = pcall(repaint, self, object)

            IC.styled[self] = nil
            if not ok then return end
            local oid = object
            if oid == nil then oid = ReadField(self, "objectId") end
            if oid ~= nil then
                pcall(RegisterMarker, self, oid)
                if Enabled() then pcall(ApplyMarker, self, oid, Mode(), true) end
            end
            return res
        end
    end
    cls.mmiPatched = true
    return true
end

local function EachMarker(fn)
    local list = LiveMarkers()
    for i = 1, #list do
        local e = list[i]
        if e.w then fn(e.w, e.oid, e.key) end
    end
end

local function Qualifies(w, oid)
    local types = IC.api.types
    if types and types.MEMBER ~= nil then
        local t = ReadField(w, "type")
        if t ~= nil and t ~= types.MEMBER then return false end
    end

    if oid == nil then return false end
    return true
end

local function ClassNameOf(oid)
    local cache = IC.classCache
    return cache and cache[oid] or nil
end

local function ClassTexture(cn)
    if not cn then return nil end
    local tex = IC.classTex[cn]
    if tex == false then return nil end
    return tex
end

local function ClassGroup()
    if IC.classGroup ~= nil then return IC.classGroup or nil end
    local commonApi = common
    if type(commonApi) ~= "table" then
        IC.classGroup = false
        return nil
    end
    local getters = { "GetAddonRelatedTextureGroup", "GetStateRelatedTextureGroup" }
    for i = 1, #getters do
        local fn = commonApi[getters[i]]
        if type(fn) == "function" then
            local okG, group = pcall(fn, "PlayerClasses", true)
            if okG and group ~= nil then
                IC.classGroup = group
                return group
            end
        end
    end
    IC.classGroup = false
    return nil
end

local function TextureVariants(cn)
    local out = { cn }
    local lower = string.lower(cn)
    if lower ~= cn then out[#out + 1] = lower end
    local first = string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
    if first ~= cn and first ~= lower then out[#out + 1] = first end
    local upper = string.upper(cn)
    if upper ~= cn and upper ~= lower and upper ~= first then out[#out + 1] = upper end
    return out
end

local function ResolveClassTexture(cn)
    if not cn or IC.classTex[cn] ~= nil then return IC.classTex[cn] end
    local tex
    local names = TextureVariants(cn)

    local addonTex = IC.api.addonTex
    if type(addonTex) == "function" then
        for i = 1, #names do
            local okT, t = pcall(addonTex, "PlayerClasses", names[i], true)
            if okT and t and t ~= false then tex = t break end
        end
    end
    if tex == nil then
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
    end
    IC.classTex[cn] = tex or false
    return tex
end

local function IconFor(oid)
    local tex = ClassTexture(ClassNameOf(oid))
    if tex then return tex end
    local fn = IC.api.icon
    if type(fn) == "function" then
        local ok, res = pcall(fn, oid)
        if ok and res then return res end
    end
    return nil
end

local function HideMarker(w)
    local okF, fade = pcall(function() return w:GetFade() end)
    if okF and fade == 0 then return end
    pcall(function() w:SetFade(0) end)
end

local function ClassColor(cn)
    if type(cn) == "string" then
        local c = CLASS_COLOR[cn]
        if c then return { r = c.r, g = c.g, b = c.b, a = 1 } end
        local up = string.upper(cn)
        c = CLASS_COLOR[up]
        if c then return { r = c.r, g = c.g, b = c.b, a = 1 } end
    end
    return { r = CLASS_COLOR_MISS.r, g = CLASS_COLOR_MISS.g, b = CLASS_COLOR_MISS.b, a = 1 }
end

ApplyMarker = function(w, oid, mode, modeChanged, verify)
    if not MMI_WRITE then return end
    if not Valid(w) or not Qualifies(w, oid) then return end

    HideMarker(w)
    IC.styled[w] = true
end

function S.MMI_Install()
    if not IC.apiReady then Bind() end
    if IC.apiReady then
        PatchEvent()
        BindPopupEvents()
    end
    if not MMI_PATCH then return false end
    if IC.installed then return true end

    if IC.installTries >= 3 then return false end
    IC.installTries = IC.installTries + 1
    if not IC.apiReady then Bind() end
    local memberOk = PatchMarkerClass(IC.api.member)
    local factoryOk = PatchFactory()
    local eventOk = PatchEvent()
    BindPopupEvents()
    if memberOk or factoryOk or eventOk then IC.installed = true end
    return memberOk or factoryOk or eventOk
end

local function BuildLabel(centered)
    if not IC.desc then
        IC.desc = S.GetAddonWidget("MinimapWidgets", "MinimapMarkerName")
    end
    local root = S.mm and S.mm.root
    local form = IC.api.form
    if not IC.desc or not form or not Valid(root) then return nil end
    local ok, w = pcall(function() return form:CreateWidgetByDesc(IC.desc) end)
    if not ok or not w then return nil end
    if not pcall(function() root:AddChild(w) end) then
        pcall(function() w:DestroyWidget() end)
        return nil
    end
    IC.seq = IC.seq + 1
    pcall(function() w:SetName("InterfacerMarkerName" .. IC.seq) end)
    pcall(function() w:SetPriority(4000) end)
    pcall(function() w:SetTransparentInput(true) end)
    pcall(function() w:SetClipContent(false) end)

    pcall(function() w:SetFormat(LabelFormat(centered, nil)) end)

    pcall(function() w:SetFade(1) end)
    pcall(function() w:Show(true) end)
    return w
end

local function ClearLabels()
    for _, e in pairs(IC.labels) do Kill(e.w) end
    IC.labels = {}

end

local function NameOf(oid)
    local e = IC.names and IC.names[oid]
    if not e then return nil, nil end
    return e.w, e.plain
end

local function WsPlain(v)
    if v == nil then return nil end
    local api = IC.api and IC.api.ws
    if api and type(api.FromWString) == "function" then
        local ok, s = pcall(api.FromWString, v)
        if ok and type(s) == "string" then return s end
    end
    return nil
end

local function LabelTextLen(lbl)
    if not Valid(lbl) then return 0 end
    local ok, ws = pcall(function() return lbl:GetWString() end)
    if not ok or ws == nil then return 0 end
    local plain = WsPlain(ws)
    if plain == nil then return 0 end
    return #plain
end

local function SetLabelText(lbl, value, plain, allowFmt, centered)
    if not Valid(lbl) then return false, false end
    if LabelTextLen(lbl) > 0 then return true, false end
    local function TrySet(tag, v)
        pcall(function() lbl:SetVal(tag, v) end)
        return LabelTextLen(lbl) > 0
    end
    if value ~= nil then
        if TrySet("value", value) then return true, false end

        local okT, tag = pcall(function() return lbl:GetDefaultTag() end)
        if okT and tag ~= nil then
            if TrySet(tag, value) then return true, false end
        end
    end

    local fallback = plain
    if fallback == nil then fallback = WsPlain(value) end
    if fallback ~= nil then
        if TrySet("value", fallback) then return true, false end
    end

    if allowFmt and fallback ~= nil and fallback ~= "" then
        local escaped = fallback:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
        pcall(function()
            lbl:SetFormat(LabelFormat(centered, escaped))
        end)
        if LabelTextLen(lbl) > 0 then return true, true end

        local okT, tr = pcall(function() return lbl:GetTextRect() end)
        if okT and type(tr) == "table" and type(tr.sizeX) == "number" and tr.sizeX > 0 then
            return true, true
        end
        return false, true
    end

    local payload = value
    if payload == nil then payload = fallback end
    if payload ~= nil then
        pcall(function() lbl:SetTextValues({ value = payload }) end)
    end
    return LabelTextLen(lbl) > 0, false
end

local function PlaceLabel(lbl, anchorPx, cy, s, rightOfIcon)
    local root = S.mm and S.mm.root
    local lowAbs = IC.api.lowAbs
    if lowAbs == nil or not Valid(lbl) or not Valid(root) then return false end
    local ok, rr = pcall(root.GetRealRect, root)
    if not ok or type(rr) ~= "table" or type(rr.x1) ~= "number" then return false end
    local leftPx
    if rightOfIcon then
        leftPx = anchorPx + (ICON_SIZE * s) / 2 + LABEL_GAP * s
    else
        leftPx = anchorPx - (LABEL_W * s) / 2
    end
    local topPx = cy - (LABEL_H * s) / 2
    pcall(function()
        lbl:SetPlacementPlain({
            alignX = lowAbs, alignY = lowAbs,
            posX = leftPx - rr.x1, highPosX = 0,
            posY = topPx - rr.y1, highPosY = 0,
            sizeX = LABEL_W, sizeY = LABEL_H
        })
    end)
    return true
end

local function BuildIcon()
    if IC.iconDesc == nil then
        local desc = S.GetAddonWidget("MinimapWidgets", "InterfacerMarkerIcon")
        IC.iconDesc = desc or false
    end
    local root = S.mm and S.mm.root
    local form = IC.api.form
    if not IC.iconDesc or not form or not Valid(root) then return nil end
    local ok, w = pcall(function() return form:CreateWidgetByDesc(IC.iconDesc) end)
    if not ok or not w then return nil end
    if not pcall(function() root:AddChild(w) end) then
        pcall(function() w:DestroyWidget() end)
        return nil
    end
    IC.seq = IC.seq + 1
    pcall(function() w:SetName("InterfacerMarkerIcon" .. IC.seq) end)
    pcall(function() w:SetPriority(3999) end)
    pcall(function() w:SetTransparentInput(true) end)
    pcall(function() w:SetClipContent(false) end)
    pcall(function() w:SetFade(1) end)
    return w
end

local function PlaceIcon(w, anchorPx, cy, s)
    local root = S.mm and S.mm.root
    local lowAbs = IC.api.lowAbs
    if lowAbs == nil or not Valid(w) or not Valid(root) then return false end
    local ok, rr = pcall(root.GetRealRect, root)
    if not ok or type(rr) ~= "table" or type(rr.x1) ~= "number" then return false end
    local half = (ICON_SIZE * s) / 2
    pcall(function()
        w:SetPlacementPlain({
            alignX = lowAbs, alignY = lowAbs,
            posX = anchorPx - half - rr.x1, highPosX = 0,
            posY = cy - half - rr.y1, highPosY = 0,
            sizeX = ICON_SIZE, sizeY = ICON_SIZE
        })
    end)
    return true
end

local function Step(createLabels)
    if not MMI_WRITE then
        if next(IC.labels) then ClearLabels() end
        return
    end
    local mode = Mode()
    local modeChanged = (mode ~= IC.lastMode)
    IC.lastMode = mode
    if not Enabled() then
        if next(IC.labels) then ClearLabels() end
        if IC.wasEnabled then
            IC.wasEnabled = false
            EachMarker(function(w, oid)
                if Qualifies(w, oid) then
                    pcall(function() w:SetFade(1) end)
                    if oid ~= nil then pcall(function() w:Repaint(oid) end) end
                end
            end)
        end
        return
    end
    IC.wasEnabled = true
    local holder = S.mm and S.mm.square
    local root = S.mm and S.mm.root
    if not Valid(holder) or not Valid(root) then
        if next(IC.labels) then ClearLabels() end
        return
    end
    local okM, mapR = pcall(holder.GetRealRect, holder)
    if not okM or type(mapR) ~= "table" or type(mapR.x1) ~= "number" then
        if next(IC.labels) then ClearLabels() end
        return
    end
    local okF, fade = pcall(holder.GetFade, holder)
    local mapVisible = (not okF) or (type(fade) ~= "number") or fade > 0.5
    local s = Scale()
    if type(s) ~= "number" or s <= 0 then s = 1 end
    local wantIcon = mapVisible and (mode ~= MODE_NAME)
    local wantLabels = mapVisible and (mode ~= MODE_CLASS)
    local seen = {}
    local seenIcon = {}
    EachMarker(function(w, oid, key)
        if not Qualifies(w, oid) then return end
        ApplyMarker(w, oid, mode, modeChanged, createLabels)
        if not key then return end

        if mode ~= MODE_NAME then
            local okV, vis = pcall(w.IsVisible, w)
            if okV and not vis then return end
        end
        local okR, r = pcall(w.GetRealRect, w)
        if not okR or type(r) ~= "table" or type(r.x1) ~= "number" or r.x2 <= r.x1 then return end
        local cx, cy = (r.x1 + r.x2) / 2, (r.y1 + r.y2) / 2
        if cx < mapR.x1 or cx > mapR.x2 or cy < mapR.y1 or cy > mapR.y2 then return end

        if oid == nil then return end

        if wantIcon then
            local ie = IC.icons[key]
            if ie and not Valid(ie.w) then
                ie = nil
                IC.icons[key] = nil
            end
            local cn = ClassNameOf(oid)
            local tex = IconFor(oid)

            if not ie and tex and createLabels then
                local iw = BuildIcon()
                if iw then
                    ie = { w = iw, cls = nil, tex = nil }
                    IC.icons[key] = ie
                end
            end
            if ie and tex then
                if ie.tex ~= tex then
                    pcall(function() ie.w:SetBackgroundTexture(tex) end)
                    ie.tex = tex
                end
                if ie.cls ~= cn then
                    pcall(function() ie.w:SetBackgroundColor(ClassColor(cn)) end)
                    ie.cls = cn
                end
                pcall(function() ie.w:Show(true) end)
                if PlaceIcon(ie.w, cx, cy, s) then
                    seenIcon[key] = true
                else
                    pcall(function() ie.w:Show(false) end)
                end
            end
        end
        if not wantLabels then return end
        local e = IC.labels[key]
        if e and not Valid(e.w) then
            e = nil
            IC.labels[key] = nil
        end

        local centered = (mode == MODE_NAME)
        if not e then
            if not createLabels then return end
            local lbl = BuildLabel(centered)
            if not lbl then return end
            e = { w = lbl, text = nil, fmtTried = false, centered = centered }
            IC.labels[key] = e
        elseif e.centered ~= centered then
            e.centered = centered
            e.fmtTried = false
            e.text = nil
            pcall(function() e.w:SetFormat(LabelFormat(centered, nil)) end)
        end
        local name, plain = NameOf(oid)
        local want = plain
        if want == nil and name ~= nil then want = tostring(name) end

        if e.text ~= nil and want ~= nil and e.text ~= want then
            Kill(e.w)
            IC.labels[key] = nil
            e = nil
            if not createLabels then return end
            local lbl = BuildLabel(centered)
            if not lbl then return end
            e = { w = lbl, text = nil, fmtTried = false, centered = centered }
            IC.labels[key] = e
        end

        if want ~= nil and e.text == nil then
            pcall(function() e.w:Show(true) end)
            local okText, usedFmt = SetLabelText(e.w, name, plain, not e.fmtTried, centered)
            if usedFmt then e.fmtTried = true end
            if okText then e.text = want end
        end
        if PlaceLabel(e.w, cx, cy, s, not centered) then
            seen[key] = true
        else
            pcall(function() e.w:Show(false) end)
        end
    end)
    if createLabels then
        for key, e in pairs(IC.labels) do
            if not seen[key] then
                Kill(e.w)
                IC.labels[key] = nil
            end
        end
        for key, e in pairs(IC.icons) do
            if not seenIcon[key] then
                Kill(e.w)
                IC.icons[key] = nil
            end
        end
    end
end

local function FrameStepInner()
    IC.frame = IC.frame + 1
    if IC.frame % 4 ~= 0 then return end
    if not IC.apiReady then return end
    Step(false)
end

function S.MMI_FrameStep()
    pcall(FrameStepInner)
end

local function MapWidget()
    local square = S.mm and S.mm.square
    if not Valid(square) then return nil end
    local map = ChildNamed(square, "Map")
    if Valid(map) then return map end
    return nil
end

local function PlainName(v)
    if v == nil then return nil end
    local ws = IC.api.ws
    if ws and type(ws.FromWString) == "function" then
        local ok, s = pcall(ws.FromWString, v)
        if ok and type(s) == "string" then return s end
    end
    return tostring(v)
end

local function GroupMembers()
    local g = IC.api.group
    if type(g) ~= "table" or type(g.GetMembers) ~= "function" then return nil end
    local ok, res = pcall(g.GetMembers)
    if not ok or type(res) ~= "table" then return nil end
    local out = {}
    for _, m in pairs(res) do
        if type(m) == "table" then out[#out + 1] = m end
    end
    return out
end

local function MapFraction(oid, zonesMapId)
    local cart, obj = IC.api.cartographer, IC.api.object
    if type(cart) ~= "table" or type(obj) ~= "table" then return nil, "api-missing" end
    if type(cart.GetObjectGeodata) ~= "function" or type(obj.GetPos) ~= "function" then
        return nil, "api"
    end
    local okG, geo = pcall(cart.GetObjectGeodata, oid, zonesMapId)
    if not okG or type(geo) ~= "table" then return nil, "geodata" end
    if type(geo.x) ~= "number" or type(geo.y) ~= "number"
        or type(geo.width) ~= "number" or geo.width <= 0
        or type(geo.height) ~= "number" or geo.height <= 0 then
        return nil, "geodata-fields"
    end
    local okP, pos = pcall(obj.GetPos, oid)
    if not okP or type(pos) ~= "table" then return nil, "pos" end
    if type(pos.posX) ~= "number" or type(pos.posY) ~= "number" then return nil, "pos-fields" end
    local fx = 0.5 + (pos.posX - (geo.x + geo.width / 2)) / geo.width
    local fy = 0.5 - (pos.posY - (geo.y + geo.height / 2)) / geo.height
    return fx, fy
end

local function MarkerRects()
    local out = {}
    local list = LiveMarkers()
    for i = 1, #list do
        local w = list[i].w
        local okR, r = pcall(function() return w:GetRealRect() end)
        if okR and type(r) == "table" and type(r.x1) == "number" and r.x2 > r.x1 then
            out[#out + 1] = { w = w, key = list[i].key, id = InstanceKey(w), r = r }
        end
    end
    return out
end

local function RectOf(w)
    if not Valid(w) then return nil end
    local ok, r = pcall(function() return w:GetRealRect() end)
    if ok and type(r) == "table" and type(r.x1) == "number" and r.x2 > r.x1 then return r end
    return nil
end

local function CurrentZonesMapId()
    local cart = IC.api.cartographer
    if type(cart) ~= "table" or type(cart.GetCurrentZoneInfo) ~= "function" then return nil end
    local ok, info = pcall(cart.GetCurrentZoneInfo)
    if ok and type(info) == "table" then return info.zonesMapId end
    return nil
end

local BIND_RADIUS_PX = 14

local function CanvasRect()
    local r = RectOf(MarkerContainer())
    if r then return r end
    local map = MapWidget()
    if Valid(map) then
        local engine = ChildNamed(map, "MapEngine")
        r = RectOf(engine)
        if r then return r end
        r = RectOf(map)
        if r then return r end
    end
    return nil
end

local function MemberScreenPoint(oid, zonesMapId)
    local fx, fy = MapFraction(oid, zonesMapId)
    if fx == nil then return nil end
    local c = CanvasRect()
    if not c then return nil end
    return c.x1 + fx * (c.x2 - c.x1), c.y1 + fy * (c.y2 - c.y1)
end

local function BindByPosition()
    local bound = {}
    IC.bound = bound
    local members = GroupMembers()
    if not members then return 0 end
    local rects = MarkerRects()
    if #rects == 0 then return 0 end
    local zonesMapId = CurrentZonesMapId()
    local selfId
    local avatarApi = IC.api.avatar
    if type(avatarApi) == "table" and type(avatarApi.GetId) == "function" then
        local ok, id = pcall(avatarApi.GetId)
        if ok then selfId = id end
    end
    local taken, n = {}, 0
    for i = 1, #members do
        local oid = members[i].id
        if oid ~= nil and oid ~= selfId then
            local px, py = MemberScreenPoint(oid, zonesMapId)
            if px then
                local best, bestD
                for k = 1, #rects do
                    local e = rects[k]
                    if not taken[e.w] then
                        local r = e.r
                        local dx = (r.x1 + r.x2) / 2 - px
                        local dy = (r.y1 + r.y2) / 2 - py
                        local d = math.sqrt(dx * dx + dy * dy)
                        if d <= BIND_RADIUS_PX and (bestD == nil or d < bestD) then
                            best, bestD = e, d
                        end
                    end
                end
                if best then
                    taken[best.w] = true
                    bound[best.w] = oid
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function Prefetch()
    local members = GroupMembers()
    if not members then return 0 end
    for i = 1, #members do
        local m = members[i]
        local oid = m.id
        if oid ~= nil then
            local cn = m.className
            if type(cn) == "string" and cn ~= "" then
                IC.classCache[oid] = cn
                ResolveClassTexture(cn)
            end
            if m.name ~= nil and IC.names[oid] == nil then
                IC.names[oid] = { w = m.name, plain = PlainName(m.name) }
            end
        end
    end
    return #members
end

local function ApplyInner()
    if not IC.apiReady then Bind() end
    S.MMI_Install()
    ScanMarkers()

    if IC.apiReady then
        Prefetch()
        BindByPosition()
    end
    ClearLabels()
    IC.lastMode = nil
    IC.frame = 0
    if not Enabled() then
        if MMI_WRITE then
            EachMarker(function(w, oid)
                if Qualifies(w, oid) then
                    pcall(function() w:SetFade(1) end)
                    if oid ~= nil then pcall(function() w:Repaint(oid) end) end
                end
            end)
        end
        IC.wasEnabled = false
        return
    end
    IC.wasEnabled = true
    local mode = Mode()
    if not MMI_WRITE then return end
    EachMarker(function(w, oid)
        if not Qualifies(w, oid) then return end

        if oid ~= nil then pcall(function() w:Repaint(oid) end) end
        ApplyMarker(w, oid, mode, true, true)
    end)
    Step(true)
end

function S.MMI_Apply()
    pcall(ApplyInner)
end

local function TickInner()
    IC.tick = IC.tick + 1
    if not Enabled() then return end

    if IC.apiReady then
        Prefetch()
        BindByPosition()
    end
    if not IC.installed then
        if IC.tick % 5 == 1 then Bind() end
        S.MMI_Install()
        if IC.installed then S.MMI_Apply() end
    end

    ScanMarkers()
    Step(true)
end

function S.MMI_Tick()
    pcall(TickInner)
end

function S.MMI_Init()
    pcall(function()
        if not S.genCfg then return end
        Bind()
        S.MMI_Install()
        S.MMI_Apply()
        if not IC.tickBound and common and common.RegisterEventHandler then
            IC.tickBound = true
            pcall(function() common.RegisterEventHandler(S.MMI_Tick, "EVENT_SECOND_TIMER") end)
        end
    end)
end
