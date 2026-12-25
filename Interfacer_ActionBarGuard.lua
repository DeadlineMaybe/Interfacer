local S = Interfacer_S

local ARM_WINDOW_MS = 15000
local REHIDE_DELAY_MS = 60

local armedUntilMs = 0
local lastControlsVis = nil
local lastBarVis = nil
local lastHideMs = 0
local hideCount = 0

local cachedControls = nil
local cachedBar = nil
local cachedControlsSeq = 0
local cachedBarSeq = 0

local GUARD_POLL_MS = 16
local lastGuardPoll = 0
local lastHiddenHideMs = 0

local function NowMs()
    return (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
end

local function WidgetValid(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, res = pcall(w.IsValid, w)
    return ok and res == true
end

local function Form(name)
    if not stateMainForm then return nil end
    local ok, w = pcall(stateMainForm.GetChildUnchecked, stateMainForm, name, false)
    if ok then return w end
    return nil
end

local function Vis(w)
    if not w then return nil end
    local ok, v = pcall(w.IsVisible, w)
    if not ok then return nil end
    return v == true
end

local function CachedForm(which)
    local cached = (which == "controls") and cachedControls or cachedBar
    if cached and WidgetValid(cached) then return cached end

    local names
    if which == "controls" then
        names = { "ActionbarControls", "ActionBarControls" }
    else
        names = { "ContextActionbar", "ContextActionBar" }
    end
    local found = nil
    for _, nm in ipairs(names) do
        found = Form(nm)
        if found then break end
    end

    if which == "controls" then
        cachedControls = found
        cachedControlsSeq = cachedControlsSeq + 1
    else
        cachedBar = found
        cachedBarSeq = cachedBarSeq + 1
    end
    return found
end

function S.BAR_GUARD_ResetCache()
    cachedControls = nil
    cachedBar = nil
end

function S.BAR_GUARD_FrameStep()
    if not stateMainForm then return end

    local nowMs = NowMs()
    if nowMs - (lastGuardPoll or 0) < GUARD_POLL_MS then return end
    lastGuardPoll = nowMs

    local controls = CachedForm("controls")
    local bar = CachedForm("bar")
    local cVis = Vis(controls)
    local bVis = Vis(bar)
    if cVis == nil or bVis == nil then return end

    if S.AB_IsInterfaceHidden and S.AB_IsInterfaceHidden() then
        if bVis == true and (nowMs - (lastHiddenHideMs or 0)) >= REHIDE_DELAY_MS then
            lastHiddenHideMs = nowMs
            pcall(bar.Show, bar, false)
            bVis = false
        end
        lastControlsVis = cVis
        lastBarVis = bVis
        return
    end

    if lastControlsVis == true and cVis == false and lastBarVis == true and bVis == false then
        armedUntilMs = nowMs + ARM_WINDOW_MS
        hideCount = 0
        lastHideMs = 0
    end

    if cVis == true then
        armedUntilMs = 0
    end

    if armedUntilMs > 0 and nowMs <= armedUntilMs and cVis == false and bVis == true then
        if (nowMs - lastHideMs) >= REHIDE_DELAY_MS then
            lastHideMs = nowMs
            hideCount = hideCount + 1
            if bar then pcall(bar.Show, bar, false) end
        end
    end

    lastControlsVis = cVis
    lastBarVis = bVis
end

function S.BAR_GUARD_Status()
    local nowMs = NowMs()
    return {
        armed = armedUntilMs > 0 and nowMs <= armedUntilMs,
        hides = hideCount,
        remainingMs = math.max(0, armedUntilMs - nowMs),
        cacheSeq = cachedControlsSeq + cachedBarSeq
    }
end
