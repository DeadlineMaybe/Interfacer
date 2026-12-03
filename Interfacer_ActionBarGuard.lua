local S = Interfacer_S

local ARM_WINDOW_MS = 15000
local REHIDE_DELAY_MS = 60

local armedUntilMs = 0
local lastControlsVis = nil
local lastBarVis = nil
local lastHideMs = 0
local hideCount = 0

local function NowMs()
    return (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
end

local function Form(name)
    if not stateMainForm then return nil end
    local ok, w = pcall(function() return stateMainForm:GetChildUnchecked(name, false) end)
    if ok then return w end
    return nil
end

local function Vis(w)
    if not w then return nil end
    local ok, v = pcall(function() return w:IsVisible() end)
    if not ok then return nil end
    return v == true
end

function S.BAR_GUARD_FrameStep()
    if not stateMainForm then return end
    local controls = Form("ActionbarControls")
    local bar = Form("ContextActionbar")
    local cVis = Vis(controls)
    local bVis = Vis(bar)
    if cVis == nil or bVis == nil then return end

    local nowMs = NowMs()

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
            pcall(function() bar:Show(false) end)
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
        remainingMs = math.max(0, armedUntilMs - nowMs)
    }
end
