-- In-game performance benchmark for GMod DHTML panels.
-- Runs automatically in singleplayer after map load, writes JSON to garrysmod/data/zz_ui_bench,
-- then either quits or waits for a showcase capture flag.
-- No framework, no network, client realm only.
-- Modes: write "smoke" to data/zz_ui_bench/mode.txt to run only the first three cases.

if ZZ_UI_BENCH_LOADED then return end
ZZ_UI_BENCH_LOADED = true

local OUT_DIR = "zz_ui_bench"
local PAGE_BASE = "asset://garrysmod/html/zz_bench/"
local FRAMES = 600
local WARMUP = 120
local READY_TIMEOUT = 12
local SHOWCASE_TIMEOUT = 240
local POKE_INTERVAL = 1.0

local started = false
local originalCvars = {}
local activeCase = nil
local activePanel = nil
local activeHTML = nil
local caseReady = false
local caseStartClock = 0
local samples = {}
local sampling = false
local warmupLeft = 0
local jsStats = nil
local jsConsole = {}
local results = nil
local status = nil
local smoke = false

local CASES_ALL = {
    { id = "baseline_start", panel = false },
    { id = "blank", panel = true, page = "blank" },
    { id = "static_small", panel = true, page = "static_small" },
    { id = "static_2000", panel = true, page = "static_2000" },
    { id = "static_5000", panel = true, page = "static_5000" },
    { id = "static_10000", panel = true, page = "static_10000" },
    { id = "anim_transform", panel = true, page = "anim_transform" },
    { id = "anim_opacity", panel = true, page = "anim_opacity" },
    { id = "backdrop_small", panel = true, page = "backdrop_small" },
    { id = "backdrop_static", panel = true, page = "backdrop_static" },
    { id = "backdrop_anim_noglass", panel = true, page = "backdrop_anim_noglass" },
    { id = "backdrop_static_noglass", panel = true, page = "backdrop_static_noglass" },
    { id = "backdrop_full", panel = true, page = "backdrop_full" },
    { id = "backdrop_full_noglass", panel = true, page = "backdrop_full_noglass" },
    { id = "backdrop_full_static_glass", panel = true, page = "backdrop_full_static_glass" },
    { id = "bg_conic_transform", panel = true, page = "bg_conic_transform" },
    { id = "bg_conic_paint", panel = true, page = "bg_conic_paint" },
    { id = "filter_blur_anim", panel = true, page = "filter_blur_anim" },
    { id = "list_full_2000", panel = true, page = "list_full_2000" },
    { id = "list_virtual_2000", panel = true, page = "list_virtual_2000" },
    { id = "hidden_anim", panel = true, page = "anim_transform", hide_after_ready = true },
    { id = "baseline_end", panel = false }
}

local CASES = CASES_ALL
local caseIndex = 0

local function log(msg)
    MsgC(Color(110, 200, 255), "[zz_ui_bench] ", Color(235, 235, 235), tostring(msg), "\n")
end

local function safeWrite(path, text)
    local ok, err = pcall(function()
        file.CreateDir(OUT_DIR)
        file.Write(OUT_DIR .. "/" .. path, text)
    end)
    if not ok then log("file.Write failed: " .. tostring(err)) end
end

local function writeJson(name, tbl)
    local ok, txt = pcall(function() return util.TableToJSON(tbl, true) end)
    if ok and txt then safeWrite(name, txt) end
end

local function baseEnv()
    local env = {
        map = game.GetMap and game.GetMap() or "?",
        gamemode = engine.ActiveGamemode and engine.ActiveGamemode() or "?",
        scrw = ScrW(),
        scrh = ScrH(),
        fps_max = GetConVar("fps_max") and GetConVar("fps_max"):GetString() or "?",
        version = VERSION or "?",
        singleplayer = game.SinglePlayer and game.SinglePlayer() or false,
        os_time = os.time()
    }
    local ok, cpu = pcall(function() return system.GetCPUInfo and system.GetCPUInfo() or "?" end)
    env.cpu = ok and cpu or "?"
    return env
end

local function writeStatus(phase, extra)
    status = status or {}
    status.phase = phase
    status.time = os.time()
    if extra then
        for k, v in pairs(extra) do status[k] = v end
    end
    writeJson("status.json", status)
end

local function percentile(sorted, p)
    if #sorted == 0 then return 0 end
    local idx = math.floor((#sorted - 1) * p + 0.5) + 1
    if idx < 1 then idx = 1 end
    if idx > #sorted then idx = #sorted end
    return sorted[idx]
end

local function summarize(values)
    if #values == 0 then return nil end
    local sorted = {}
    local sum = 0
    local minv = values[1]
    local maxv = values[1]
    for i = 1, #values do
        local v = values[i]
        sorted[i] = v
        sum = sum + v
        if v < minv then minv = v end
        if v > maxv then maxv = v end
    end
    table.sort(sorted)
    local mean = sum / #values
    return {
        n = #values,
        mean = mean,
        min = minv,
        max = maxv,
        p50 = percentile(sorted, 0.50),
        p95 = percentile(sorted, 0.95),
        p99 = percentile(sorted, 0.99),
        fps = (mean > 0) and (1 / mean) or 0
    }
end

local function countOver(values, limit)
    local n = 0
    for i = 1, #values do if values[i] > limit then n = n + 1 end end
    return n
end

local function stopPoke()
    timer.Remove("zz_ui_bench_poke")
end

local function closePanel()
    stopPoke()
    if activeHTML and IsValid(activeHTML) then activeHTML:Remove() end
    if activePanel and IsValid(activePanel) then activePanel:Remove() end
    activeHTML = nil
    activePanel = nil
    jsStats = nil
    jsConsole = {}
    caseReady = false
    samples = {}
    sampling = false
    hook.Remove("Think", "zz_ui_bench_sample")
end

local caseStartWall = 0

local function finishCase(reason)
    if not activeCase then return end
    local case = activeCase
    activeCase = nil
    sampling = false
    hook.Remove("Think", "zz_ui_bench_sample")
    timer.Remove("zz_ui_bench_case")
    stopPoke()

    local rec = {
        id = case.id,
        ok = reason == "ok",
        reason = reason,
        frames = #samples,
        dtSys = summarize(samples),
        readyMs = (case.panel and caseStartClock > 0) and math.floor((SysTime() - caseStartClock) * 1000) or -1,
        wallMs = caseStartWall > 0 and (os.time() - caseStartWall) * 1000 or -1,
        panel = case.panel and { w = 960, h = 540 } or nil,
        hidden = case.hide_after_ready and true or nil
    }
    if rec.dtSys then
        rec.fpsSys = rec.dtSys.fps
        rec.over16 = countOver(samples, 1 / 60)
        rec.over33 = countOver(samples, 1 / 30)
    end
    if jsStats then rec.js = jsStats end
    if #jsConsole > 0 then rec.jsConsole = jsConsole end
    table.insert(results.cases, rec)
    results.js_console = jsConsole
    writeJson("results.json", results)
    writeStatus("case_done", { last = case.id, ok = rec.ok })

    log(string.format("case %-20s ok=%s frames=%d mean=%.3fms p95=%.3fms fps=%.1f",
        case.id, tostring(rec.ok), rec.frames,
        (rec.dtSys and rec.dtSys.mean or 0) * 1000,
        (rec.dtSys and rec.dtSys.p95 or 0) * 1000,
        rec.fpsSys or 0))

    closePanel()
    timer.Simple(0.25, runNextCase)
end

local function startSampling()
    if not activeCase then return end
    if activeCase.hide_after_ready and activePanel and IsValid(activePanel) then
        activePanel:SetVisible(false)
        log("panel hidden before sampling")
    end
    samples = {}
    sampling = true
    warmupLeft = WARMUP
    local last = SysTime()
    hook.Add("Think", "zz_ui_bench_sample", function()
        if not activeCase then hook.Remove("Think", "zz_ui_bench_sample") return end
        local t = SysTime()
        local dt = t - last
        last = t
        if dt < 0 then dt = 0 end
        if warmupLeft > 0 then
            warmupLeft = warmupLeft - 1
            return
        end
        samples[#samples + 1] = dt
        if #samples >= FRAMES then
            finishCase("ok")
        end
    end)
    log("sampling " .. activeCase.id)
end

local function bridgeCallback(op, payload)
    if not activeCase then return end
    if op == "ready" then
        if caseReady then return end
        caseReady = true
        local ok, data = pcall(util.JSONToTable, payload or "{}")
        if ok and istable(data) then
            jsStats = jsStats or {}
            jsStats.ready = data
        end
        timer.Simple(0.35, function()
            if activeCase and not sampling then startSampling() end
        end)
    elseif op == "stats" then
        local ok, data = pcall(util.JSONToTable, payload or "{}")
        if ok and istable(data) then
            jsStats = jsStats or {}
            jsStats.raf = data
        end
    elseif op == "echo" then
        return "pong:" .. tostring(payload)
    elseif op == "log" then
        jsConsole[#jsConsole + 1] = tostring(payload)
    end
end

local function createPanel(case)
    closePanel()
    local pnl = vgui.Create("EditablePanel")
    pnl:SetSize(960, 540)
    pnl:Center()
    pnl:SetVisible(true)
    pnl:MakePopup()
    pnl:SetMouseInputEnabled(false)
    pnl:SetKeyboardInputEnabled(false)

    local html = vgui.Create("DHTML", pnl)
    html:Dock(FILL)
    html:SetAllowLua(true)
    html.OnConsoleMessage = function(self, msg, source, line)
        jsConsole[#jsConsole + 1] = tostring(msg) .. " | " .. tostring(source) .. ":" .. tostring(line)
    end
    html.OnDocumentReady = function(self)
        pcall(function() self:AddFunction("zzBench", "call", bridgeCallback) end)
        pcall(function() self:QueueJavascript("window.zzBenchPage && zzBenchPage.onBridgeReady && zzBenchPage.onBridgeReady();") end)
    end

    activePanel = pnl
    activeHTML = html
    caseReady = false
    caseStartClock = SysTime()
    jsStats = nil
    jsConsole = {}

    html:OpenURL(PAGE_BASE .. "index.html#" .. case.page)

    timer.Create("zz_ui_bench_poke", POKE_INTERVAL, 0, function()
        if not activeCase or not activeHTML or not IsValid(activeHTML) then return end
        pcall(function() activeHTML:AddFunction("zzBench", "call", bridgeCallback) end)
        pcall(function() activeHTML:QueueJavascript("window.zzBenchPage && zzBenchPage.ping && zzBenchPage.ping();") end)
    end)
end

function runNextCase()
    caseIndex = caseIndex + 1
    local case = CASES[caseIndex]
    if not case then
        startShowcase()
        return
    end
    activeCase = case
    caseStartWall = os.time()
    writeStatus("case_start", { case = case.id, index = caseIndex, total = #CASES })
    log("start " .. case.id .. " page=" .. tostring(case.page))
    timer.Create("zz_ui_bench_case", 0.1, 0, function()
        if not activeCase then return end
        timer.Remove("zz_ui_bench_case")
        if not case.panel then
            timer.Simple(0.2, startSampling)
            return
        end
        createPanel(case)
        timer.Simple(READY_TIMEOUT, function()
            if activeCase == case and not caseReady and not sampling then
                finishCase("timeout")
            end
        end)
    end)
end

local function restoreCvars()
    local function set(name, value)
        if value then pcall(function() RunConsoleCommand(name, value) end) end
    end
    set("fps_max", originalCvars.fps_max)
    set("developer", originalCvars.developer)
    set("cl_showfps", originalCvars.cl_showfps)
end

function startShowcase()
    stopPoke()
    writeStatus("showcase", {})
    log("all cases done; opening showcase")
    local pnl = vgui.Create("EditablePanel")
    pnl:SetSize(960, 540)
    pnl:Center()
    pnl:MakePopup()
    local html = vgui.Create("DHTML", pnl)
    html:Dock(FILL)
    html:SetAllowLua(true)
    local demoExists = file.Exists("html/zz_bench/demo/index.html", "GAME")
    local url = PAGE_BASE .. (demoExists and "demo/index.html" or "index.html#static_small")
    log("showcase url=" .. url)
    html:OpenURL(url)
    activePanel = pnl
    activeHTML = html
    local waited = 0
    timer.Create("zz_ui_bench_showcase", 1.0, 0, function()
        waited = waited + 1
        if file.Exists(OUT_DIR .. "/continue.flag", "DATA") then
            log("continue flag found; showcase captured")
            timer.Remove("zz_ui_bench_showcase")
            results.finished = os.time()
            writeJson("results.json", results)
            writeStatus("showcase_done", {})
            restoreCvars()
        elseif waited >= SHOWCASE_TIMEOUT then
            log("showcase timeout")
            timer.Remove("zz_ui_bench_showcase")
            results.finished = os.time()
            writeJson("results.json", results)
            writeStatus("showcase_timeout", {})
            restoreCvars()
        end
    end)
end

local function start()
    if started then return end
    started = true
    results = {
        schema = 1,
        started = os.time(),
        env = baseEnv(),
        cases = {},
        js_console = {}
    }
    status = {}
    file.CreateDir(OUT_DIR)
    file.Delete(OUT_DIR .. "/continue.flag")
    local mode = file.Read(OUT_DIR .. "/mode.txt", "DATA")
    if mode and string.Trim(mode) == "smoke" then
        smoke = true
        CASES = { CASES_ALL[1], CASES_ALL[2], CASES_ALL[3] }
    end
    writeJson("results.json", results)
    writeStatus("starting", { mode = smoke and "smoke" or "full" })
    log("start: map=" .. tostring(results.env.map) .. " " .. ScrW() .. "x" .. ScrH() .. " mode=" .. (smoke and "smoke" or "full"))
    if not game.SinglePlayer() then
        log("not singleplayer; aborting")
        writeStatus("aborted", { reason = "not singleplayer" })
        return
    end
    originalCvars.fps_max = GetConVar("fps_max") and GetConVar("fps_max"):GetString() or nil
    originalCvars.developer = GetConVar("developer") and GetConVar("developer"):GetString() or nil
    originalCvars.cl_showfps = GetConVar("cl_showfps") and GetConVar("cl_showfps"):GetString() or nil
    RunConsoleCommand("fps_max", "0")
    RunConsoleCommand("developer", "0")
    RunConsoleCommand("cl_showfps", "0")
    timer.Simple(1.0, function()
        caseIndex = 0
        runNextCase()
    end)
end

hook.Add("InitPostEntity", "zz_ui_bench_start", function()
    timer.Simple(1.5, start)
end)

if game.IsInGame and game.IsInGame() and game.SinglePlayer and game.SinglePlayer() then
    timer.Simple(2.0, start)
end

concommand.Add("zz_ui_bench_start", function() start() end)