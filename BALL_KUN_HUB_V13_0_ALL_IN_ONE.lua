--[[
╔══════════════════════════════════════════════════════════════╗
║           BALL KUN HUB V13.0 ALL-IN-ONE                             ║
║           MAHANAKHON RACING Executor Script                  ║
║           PlaceId: 104549080643413                           ║
╠══════════════════════════════════════════════════════════════╣
║  ▸ ข้อมูลทั้งหมดมาจาก Game Dump จริง — ห้าม invent
║  ▸ ห้ามแก้ไขข้อมูลเกมหรือข้ามระบบตรวจสอบของเซิร์ฟเวอร์
║  ▸ ห้ามเดาชื่อ Remote หรือชื่อ Instance
║  ▸ ระบบที่ไม่มีข้อมูลจะแสดง UNKNOWN / NOT FOUND / ไม่พบข้อมูล
╠══════════════════════════════════════════════════════════════╣
║  PATCH V12.4 — 2026-12-05
║  ADD : S24 BALL KUN V13.0 SMART NAV — integrated Map panel
║        Map-Based Navigation (RoadGraph ของเกม + PathfindingService)
║        Route Calculator · Real-time Distance · START / STOP ALL / REFRESH
║        Delivery JOB CYCLE (ปิดเป็นค่าเริ่ม) · ECU 8 ตาราง (อ่านอย่างเดียว)
║  FIX : S5b ย้ายมาหลัง S6b — V12.3 อ้าง AJ/AT ก่อนประกาศ (global nil → error)
║  FIX : Auto Tune ใช้รูปแบบ S15 (ส่งตัวรถ + ระดับถัดไป) + ตรวจระดับใหม่จริง
║  FIX : Auto Job เรียก remote เฉพาะเมื่อสถานะในเกมพร้อม · CarWash auto ปิด
║  FIX : S20 ปุ่ม Done ปิด (V12.3 ส่งผลมินิเกมปลอม = 1) · แก้ป้ายปุ่ม Box
║  FIX : S20–S23 ครอบ do…end → local ระดับบนสุด 204 → 199 (≤ 200)
║  FIX : ข้อความ FarmCheck (stampFor อยู่ใน dump — ไม่ตอบแทนผู้เล่น)
║  PRESERVE: S1–S19 (V12.2) + S20–S23 (V12.3) นอกเหนือจากที่ระบุ
╠══════════════════════════════════════════════════════════════╣
║  Remotes source: remotes.json + GameDumps scripts (verified) ║
║  Delivery✅ Quest✅ CarWash✅ TuneUpgrade✅ TuneShop✅ Ecu✅  ║
╚══════════════════════════════════════════════════════════════╝
]]

-- ══════════════════════════════════════════════════════════════
-- SECTION 1: GAME DETECTION
-- ══════════════════════════════════════════════════════════════
local PLACE_ID = 104549080643413
if game.PlaceId ~= PLACE_ID then
    error(string.format("[BALL KUN] ผิดเกม! PlaceId: %d (ต้องการ: %d)", game.PlaceId, PLACE_ID))
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 2: SERVICES
-- ══════════════════════════════════════════════════════════════
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputSvc      = game:GetService("UserInputService")
local RS                = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")  -- [V12.1] สำหรับ FuelPump tag
local LocalPlayer       = Players.LocalPlayer

-- ══════════════════════════════════════════════════════════════
-- SECTION 3: LOAD GAME SHARED MODULES (ชื่อยืนยันจาก Dump)
-- ══════════════════════════════════════════════════════════════
local function tryRequire(name, t)
    local child = RS:WaitForChild(name, t or 10)
    if not child then return nil, "ไม่พบ " .. name end
    local ok, m = pcall(require, child)
    if not ok then return nil, m end
    return m, nil
end

local gameShared,   e1 = tryRequire("GameShared")
local careShared,   e2 = tryRequire("CareShared")
local pistonShared, e3 = tryRequire("PistonShared")
local jobShared,    e4 = tryRequire("JobShared")
local netSeal,      e5 = tryRequire("NetSeal")
local ecuShared,    e6 = tryRequire("EcuShared")   -- [V12.2] ยืนยันจาก EcuShared Dump

-- Remotes folder (GameRemotes — จาก GameShared.REMOTES)
local REMOTES_NAME  = gameShared and gameShared.REMOTES or "GameRemotes"
local remotesFolder = RS:WaitForChild(REMOTES_NAME, 10)

local function getRemote(name)
    if not remotesFolder then return nil end
    return remotesFolder:FindFirstChild(name)
end

-- Remote instances (ชื่อยืนยันจาก remotes.json dump)
local careRemote    = getRemote(careShared and careShared.REMOTE or "Care")
local pistonRemote  = getRemote(pistonShared and pistonShared.REMOTE or "Piston")
local jobRemote     = getRemote(jobShared and jobShared.REMOTE or "Job")
local workRemote    = getRemote(jobShared and jobShared.WORK_REMOTE or "Work")
local tuneRemote    = getRemote("TuneUpgrade")  -- RemoteFunction ✅ verified remotes.json

-- [V12.2] Additional remotes (ทุกชื่อยืนยันจาก remotes.json dump)
local tuneShopRemote = getRemote("TuneShop")    -- RemoteFunction ✅ verified
local ecuRemote      = getRemote("Ecu")          -- RemoteFunction ✅ verified

-- [V12.3] New remotes (all verified in remotes.json dump)
local deliveryRemote = getRemote("Delivery")  -- RemoteFunction ✅ ยืนยันจาก remotes.json + DeliveryClient dump
local questRemote    = getRemote("Quest")      -- RemoteFunction ✅ ยืนยันจาก remotes.json + QuestShared dump
local carWashRemote  = getRemote("CarWash")    -- RemoteFunction ✅ ยืนยันจาก remotes.json + CarWashClient dump

-- ══════════════════════════════════════════════════════════════
-- SECTION 4: CONFIG / THEME
-- ══════════════════════════════════════════════════════════════
local CFG = {
    -- NEO PREMIUM 2030 (Dark Graphite + Emerald)
    ACCENT      = Color3.fromRGB(52,  199, 123),
    BG          = Color3.fromRGB(13,  15,  19),
    RED         = Color3.fromRGB(248, 72,  72),
    ORANGE      = Color3.fromRGB(255, 160, 50),
    GOLD        = Color3.fromRGB(255, 200, 50),
    BLUE        = Color3.fromRGB(80,  155, 255),
    -- Data (verified from PistonShared Dump)
    PISTON_TIERS = {
        [0] ={accel=1.0,  top=1.0,  cap=250, tuck=250, tier="STOCK",  clr="🔘"},
        [53]={accel=1.06, top=1.04, cap=258, tuck=262, tier="STREET", clr="🔵"},
        [56]={accel=1.1,  top=1.08, cap=265, tuck=270, tier="STREET", clr="🔵"},
        [58]={accel=1.14, top=1.11, cap=272, tuck=278, tier="STREET", clr="🔵"},
        [62]={accel=1.19, top=1.15, cap=279, tuck=286, tier="STREET", clr="🔵"},
        [67]={accel=1.25, top=1.19, cap=286, tuck=294, tier="RACE",   clr="🟠"},
        [72]={accel=1.31, top=1.24, cap=293, tuck=302, tier="RACE",   clr="🟠"},
        [75]={accel=1.37, top=1.28, cap=299, tuck=309, tier="RACE",   clr="🟠"},
        [80]={accel=1.44, top=1.32, cap=305, tuck=316, tier="PRO",    clr="🏆"},
        [88]={accel=1.52, top=1.36, cap=310, tuck=319, tier="PRO",    clr="🏆"},
        [90]={accel=1.6,  top=1.4,  cap=315, tuck=340, tier="PRO",    clr="🏆"},
    },
    PISTON_PRICES = {
        [53]=3000,[56]=5000,[58]=8000,[62]=14000,[67]=25000,
        [72]=40000,[75]=60000,[80]=100000,[88]=150000,[90]=200000
    },
    PISTON_SIZES = {53,56,58,62,67,72,75,80,88,90},
    -- Care (from CareShared)
    FUEL_PRICE   = 5,
    REPAIR_PRICE = 20,
    LOW_FUEL     = 15,
    -- Auto defaults
    AUTO_FUEL_ON       = false,
    AUTO_FUEL_THRESH   = 25,
    AUTO_REPAIR_ON     = false,
    AUTO_REPAIR_THRESH = 40,
    UPDATE_RATE        = 0.5,
    -- Proximity reach (from CareShared / confirmed in DataReader)
    PUMP_REACH   = careShared and careShared.PUMP_REACH or 18,
    SHOP_REACH   = 20,
    -- [V12.2] Engine Upgrade stages (confirmed from GameShared.UPGRADES Dump)
    ENGINE_UPGRADES = {
        {th="Stock",       accel=1.00, top=1.00, price=0    },
        {th="Stage 1",     accel=1.15, top=1.05, price=5000 },
        {th="Stage 2",     accel=1.32, top=1.10, price=15000},
        {th="Stage 3",     accel=1.50, top=1.18, price=30000},
    },
    -- [V12.2] Brake Upgrade stages (confirmed from GameShared.UPGRADES Dump)
    BRAKE_UPGRADES = {
        {th="Stock",       brake=1.00, price=0   },
        {th="Sport pads",  brake=1.20, price=1000},
        {th="Big discs",   brake=1.40, price=2500},
        {th="Race brakes", brake=1.65, price=6000},
    },
    -- [V12.2] ECU Sound ranges (confirmed from EcuShared + EcuPanel Dump)
    ECU_IDLE_MIN = 0.70,
    ECU_IDLE_MAX = 1.60,
    ECU_REV_MIN  = 0.50,
    ECU_REV_MAX  = 2.00,
    ECU_STEP     = 0.05,
}

-- ══════════════════════════════════════════════════════════════
-- SECTION 5: HELPERS
-- ══════════════════════════════════════════════════════════════

-- [V12.1] ย้าย STUDS_KM ขึ้นมาที่ Helpers ให้ทุก section ใช้ได้
local STUDS_KM = gameShared and gameShared.STUDS_PER_KM or 3571.428571428571

local function fmt(n, pre)
    if n == nil then return "UNKNOWN" end
    n = math.floor(n)
    local s, r = tostring(math.abs(n)), ""
    local j = #s % 3; if j==0 then j=3 end
    r = s:sub(1,j)
    for i = j+1, #s, 3 do r = r..","..s:sub(i,i+2) end
    return (pre or "฿ ")..r
end

local function netInvoke(remote, ...)
    if not netSeal or not remote then return false, "NOT READY" end
    local ok, r1, r2 = pcall(netSeal.invoke, remote, ...)
    if not ok then return false, "SERVER ERROR" end
    return r1, r2
end

local function getMyVehicle()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.SeatPart then
            local sv = workspace:FindFirstChild("SpawnedVehicles")
            if sv then
                local part = hum.SeatPart.Parent
                while part and part ~= workspace do
                    if part.Parent == sv then return part end
                    part = part.Parent
                end
            end
        end
    end
    local sv = workspace:FindFirstChild("SpawnedVehicles")
    if not sv then return nil end
    for _, m in sv:GetChildren() do
        if m:IsA("Model") and m:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
            return m
        end
    end
    return nil
end

-- [V12.1 FIX] getFuel: return nil เมื่อไม่มี attribute (ไม่ใช่ 100)
local function getFuel(v)
    if not v then return nil end
    local f = v:GetAttribute("Fuel")
    if f == nil then return nil end        -- แสดง UNKNOWN ในจอ
    return math.clamp(f, 0, 100)
end

-- [V12.1 FIX] getHealth: return nil เมื่อไม่มี attribute (ไม่ใช่ 100)
local function getHealth(v)
    if not v then return nil end
    local h = v:GetAttribute("EngineHealth")
    if h == nil then return nil end        -- แสดง UNKNOWN ในจอ
    return math.clamp(h, 0, 100)
end

local function getBore(v)
    if not v then return nil end
    return v:GetAttribute("PistonBore")
end

local function getVehicleId(v)
    if not v then return nil end
    return v:GetAttribute("VehicleId")
end

local function getVehicleName(id)
    if not id or not gameShared then return id or "UNKNOWN" end
    local info = gameShared.vehicle and gameShared.vehicle(id)
    if info then return info.th or info.en or id end
    return id
end

local function getJobName(id)
    if not id then return "UNKNOWN" end
    if not jobShared then return id end
    local j = jobShared.job and jobShared.job(id)
    if j then return j.th or j.en or id end
    return id
end

local function pct(val, pre)
    if val == nil then return "UNKNOWN" end
    return string.format("%s%.0f%%", pre or "", val)
end

local function tierFor(bore)
    if not bore then return "STOCK",  "🔘" end
    if bore > 75 then return "PRO",    "🏆" end
    if bore > 62 then return "RACE",   "🟠" end
    return "STREET", "🔵"
end

-- [V12.1] fuelStr / healthStr: แสดง UNKNOWN เมื่อค่าเป็น nil
local function fuelStr(f)
    if f == nil then return "UNKNOWN" end
    local s = string.format("%.0f%%", f)
    if f <= CFG.LOW_FUEL then s = s .. " ⚠" end
    return s
end

local function healthStr(h)
    if h == nil then return "UNKNOWN" end
    local s = string.format("%.0f%%", h)
    if h <= 15 then s = s .. " ⚠" end
    return s
end

local function findNearbyPrompt(tagOrKeyword, maxDist)
    local char = LocalPlayer.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    maxDist = maxDist or 18
    local best, bd = nil, maxDist
    for _, pp in workspace:GetDescendants() do
        if pp:IsA("ProximityPrompt") then
            local part = pp.Parent
            if part and part:IsA("BasePart") then
                local d = (part.Position - root.Position).Magnitude
                local nm = string.lower(pp.ActionText or pp.ObjectText or "")
                local kw = string.lower(tagOrKeyword)
                if d < bd and nm:find(kw) then
                    bd = d; best = pp
                end
            end
        end
    end
    return best
end

-- [V12.1] nearFuelPump: ตรวจ CollectionService tag "FuelPump" (PUMP_REACH=18 studs)
local function nearFuelPump()
    local char = LocalPlayer.Character
    if not char then return false end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    for _, pump in CollectionService:GetTagged("FuelPump") do
        if pump and pump:IsA("BasePart") and pump:IsDescendantOf(workspace) then
            if (pump.Position - root.Position).Magnitude <= CFG.PUMP_REACH then
                return true
            end
        end
    end
    return false
end

-- [V12.1] nearRepairShop: ตรวจ ProximityPrompt ที่มีคีย์เวิร์ด repair/ซ่อม/garage
local function nearRepairShop()
    return findNearbyPrompt("repair", CFG.SHOP_REACH)
        or findNearbyPrompt("ซ่อม",   CFG.SHOP_REACH)
        or findNearbyPrompt("garage",  CFG.SHOP_REACH) ~= nil
end

-- [V12.2] attrStr: แสดงค่า Attribute (รองรับ Color3 และ string)
local function attrStr(v, name)
    if not v then return "NOT FOUND" end
    local val = v:GetAttribute(name)
    if val == nil then return "NOT FOUND" end
    if typeof(val) == "Color3" then
        return string.format("RGB(%d,%d,%d)",
            math.floor(val.R * 255 + 0.5),
            math.floor(val.G * 255 + 0.5),
            math.floor(val.B * 255 + 0.5))
    end
    return tostring(val)
end

-- [V12.2] getUpgradeLevel: อ่าน upgrade level อย่างปลอดภัย (จาก gameShared หรือ attribute โดยตรง)
local function getUpgradeLevel(v, name)
    if not v then return 0 end
    if gameShared and gameShared.upgradeOwned then
        local ok, lv = pcall(gameShared.upgradeOwned, v, name)
        if ok and type(lv) == "number" then return lv end
    end
    return math.max(v:GetAttribute(name.."Owned") or 0, v:GetAttribute(name.."Level") or 0)
end

-- [V12.2] getEngUpgrades / getBrkUpgrades: ดึงข้อมูล stage จาก gameShared (หรือ CFG fallback)
local function getEngUpgrades()
    local ups = gameShared and gameShared.UPGRADES
    return (ups and ups.Engine) or CFG.ENGINE_UPGRADES
end

local function getBrkUpgrades()
    local ups = gameShared and gameShared.UPGRADES
    return (ups and ups.Brake) or CFG.BRAKE_UPGRADES
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 6: STATE
-- ══════════════════════════════════════════════════════════════
local State = {
    -- Auto services
    autoFuel    = false,
    autoRepair  = false,
    fuelThresh  = 25,
    fuelTarget  = 100,         -- [V12.1] เติมถึงกี่ % (ค่าเริ่ม 100)
    repairThresh= 40,

    -- [V12.1] แยก cooldown ของ Fuel และ Repair อิสระต่อกัน
    autoFuelCooldown   = 0,
    autoRepairCooldown = 0,

    -- [V12.1] busy flag ป้องกัน duplicate call ระหว่าง yield
    autoFuelBusy   = false,
    autoRepairBusy = false,

    -- Recorder
    recording   = false,
    waypoints   = {},
    recStart    = nil,
    recDist     = 0,
    recLastPos  = nil,
    savedRoutes = {},

    -- Piston cache + locks
    pistonBag        = nil,
    pistonShop       = nil,
    pistonBagLoading = false,  -- [V12.1] ป้องกัน duplicate bag call
    pistonBuying     = false,  -- [V12.1] ป้องกัน duplicate buy call
    pistonFitting    = false,  -- [V12.1] ป้องกัน duplicate fit call

    -- [V12.2] Upgrade / ECU / TuneShop state
    upgradeBuying  = false,   -- lock flag ป้องกัน duplicate Engine/Brake buy
    tuneShopBusy   = false,   -- lock flag ป้องกัน duplicate TuneShop Bring
    ecuSoundBusy   = false,   -- lock flag ป้องกัน duplicate Ecu Sound invoke
    ecuIdleVal     = 1.0,     -- ค่า Idle Speed ที่เลือก (0.70–1.60)
    ecuRevVal      = 1.0,     -- ค่า Rev Speed ที่เลือก (0.50–2.00)

    -- UI references
    labels      = {},
    displayMode = "dashboard",
}

-- ══════════════════════════════════════════════════════════════
-- SECTION 6b: V12.3 NEW SYSTEM STATE
-- ══════════════════════════════════════════════════════════════

-- [V12.3] AUTO JOB state (verified remotes: Delivery, Work, CarWash, Job)
local AJ = {
    enabled  = false,         -- toggle on/off
    jobType  = "Delivery",    -- "Delivery" | "Work" | "CarWash"
    busy     = false,         -- ป้องกัน duplicate call
    status   = "⏸ หยุด",
    earned   = 0,             -- session income
    count    = 0,             -- job count
    cooldown = 0,             -- seconds until next attempt
}

-- [V12.3] AUTO TUNE state (verified remotes: TuneUpgrade)
local AT = {
    engAuto  = false,         -- auto upgrade engine
    brkAuto  = false,         -- auto upgrade brake
    busy     = false,
    status   = "⏸ หยุด",
    cooldown = 0,
}

-- [V12.3] AUTO QUEST state (display-only, Quest attribute read + questRemote exists)
local AQ = {
    enabled  = false,
    lastJson = nil,
}

-- [V12.3] MAIN CONTROLLER
local MC = {
    allRunning = false,
}

-- [V12.3] timers for auto loops (seconds)
local ajTimer = 0
local atTimer = 0
local aqTimer = 0

-- [V12.3] label references (assigned in tab sections below)
local lblAutoJobStatus, lblAutoJobType, lblAutoJobStats
local lblAutoTuneStatus
local lblQuestDJobs, lblQuestDMin, lblQuestDKm
local lblQuestWJobs, lblQuestWMin, lblQuestWKm
local lblMCFuel, lblMCRepair, lblMCJob, lblMCTune, lblMCQuest

-- ══════════════════════════════════════════════════════════════
-- SECTION 5b: V12.3 HELPER FUNCTIONS  [V12.4: ย้ายมาหลัง S6b เพื่อให้เห็น State/AJ/AT]
-- ══════════════════════════════════════════════════════════════

-- [V12.3] getQuestData: อ่าน Quests attribute แล้ว decode JSON
-- ตาม QuestShared: {"daily":{"p":{"jobs":N,"min":N,"km":N},"c":[]},"weekly":{...}}
local function getQuestData()
    local ok1, raw = pcall(function()
        return LocalPlayer:GetAttribute("Quests")
    end)
    if not ok1 or not raw then return nil end
    local httpSvc = game:GetService("HttpService")
    local ok2, data = pcall(httpSvc.JSONDecode, httpSvc, raw)
    if not ok2 or type(data) ~= "table" then return nil end
    return data
end

-- [V12.3] questBar: สร้าง progress bar string
local function questBar(cur, goal)
    cur = tonumber(cur) or 0
    goal = tonumber(goal) or 1
    local pct = math.min(100, math.floor(cur/goal*100))
    local filled = math.floor(pct/10)
    local bar = string.rep("█", filled) .. string.rep("░", 10 - filled)
    return string.format("[%s] %d/%d (%d%%)", bar, math.floor(cur), goal, pct)
end

-- [V12.3] AUTO JOB: runAutoJob
-- [V12.4 FIX] V12.3 ประกาศฟังก์ชันนี้ก่อน local AJ → AJ ในฟังก์ชันเป็น global nil → error ทุกรอบ
--   แก้: ย้าย S5b มาหลัง S6b + เรียก remote เฉพาะเมื่อสถานะในเกมพร้อม + นับเมื่อสถานะเปลี่ยนจริง
--   Delivery: "Start", nil — ปุ่มเปิดรับงานของ DeliveryClient · เรียกเมื่อ DeliveryState == "Off" เท่านั้น
--   Work:     "Take",  nil — WorkClient · เรียกเมื่อไม่มี WorkTask และพ้น WorkNextAt
--   CarWash:  ไม่เรียกอัตโนมัติ — อาร์กิวเมนต์ "Start" มาจาก openTablet(p1) ที่ยังยืนยันไม่ได้ว่าเป็น VehicleId
--   ตัด "Plan" ที่ V12.3 เรียกทุกรอบ: ปุ่ม Start ใน DeliveryClient ไม่ได้เรียก Plan ก่อน
local function runAutoJob()
    if AJ.busy or AJ.cooldown > 0 then return end
    local generation = AJ.generation or 0
    AJ.busy = true
    AJ.cooldown = 10
    local ok, err = pcall(function()
        if AJ.jobType == "Delivery" then
            local ds = LocalPlayer:GetAttribute("DeliveryState") or "Off"
            if ds ~= "Off" then
                AJ.status = "✅ Delivery ออนไลน์อยู่แล้ว (" .. tostring(ds) .. ") — ไม่เรียกซ้ำ"
                return
            end
            if (LocalPlayer:GetAttribute("DeliveryCooldownEnd") or 0) - workspace:GetServerTimeNow() > 0 then
                AJ.status = "⏳ Delivery คูลดาวน์รับงาน"
                return
            end
            AJ.status = "🛵 Start Delivery..."
            local r1, r2 = netInvoke(deliveryRemote, "Start", nil)
            local changed = false
            for _ = 1, 20 do
                task.wait(0.2)
                if generation ~= (AJ.generation or 0) then
                    AJ.status = "⏹ ยกเลิกโดย STOP ALL"
                    return
                end
                if (LocalPlayer:GetAttribute("DeliveryState") or "Off") ~= "Off" then changed = true break end
            end
            if r1 and changed then
                AJ.count = AJ.count + 1
                AJ.status = "✅ Delivery ออนไลน์แล้ว (ยืนยันจาก DeliveryState)"
            else
                AJ.status = "⚠ Delivery: " .. tostring(r2 or "สถานะยังไม่เปลี่ยน")
                AJ.cooldown = 30
            end
        elseif AJ.jobType == "Work" then
            local wt = LocalPlayer:GetAttribute("WorkTask")
            if type(wt) == "string" and wt ~= "" then
                AJ.status = "📋 มีงาน Work ค้างอยู่ — ทำมินิเกมเอง"
                return
            end
            if (LocalPlayer:GetAttribute("WorkNextAt") or 0) - workspace:GetServerTimeNow() > 0 then
                AJ.status = "⏳ Work คูลดาวน์"
                return
            end
            AJ.status = "🔨 Take Work Task..."
            local r1, r2 = netInvoke(workRemote, "Take", nil)
            local got = false
            for _ = 1, 20 do
                task.wait(0.2)
                if generation ~= (AJ.generation or 0) then
                    AJ.status = "⏹ ยกเลิกโดย STOP ALL"
                    return
                end
                local w = LocalPlayer:GetAttribute("WorkTask")
                if type(w) == "string" and w ~= "" then got = true break end
            end
            if r1 and got then
                AJ.count = AJ.count + 1
                AJ.status = "✅ รับงาน Work แล้ว (ยืนยันจาก WorkTask)"
            else
                AJ.status = "⚠ Work: " .. tostring(r2 or "ต้องอยู่ที่บอร์ดรับงาน")
                AJ.cooldown = 30
            end
        elseif AJ.jobType == "CarWash" then
            AJ.status = "⛔ CarWash อัตโนมัติปิดไว้ — อาร์กิวเมนต์ Start ยังไม่ยืนยัน (ปุ่ม manual เดิมยังใช้ได้)"
        end
    end)
    if not ok then AJ.status = "⚠ Auto Job error: " .. tostring(err):sub(1, 60) end
    AJ.busy = false
end

-- [V12.3] AUTO TUNE
-- [V12.4 FIX] V12.3: getUpgradeLevel("EngineLevel") ไม่ได้ส่งตัวรถ → error + AT.busy ค้าง
--   และส่ง VehicleId แทนตัวรถ — S15 (ยืนยันแล้ว) ส่ง (tuneRemote, "Engine"/"Brake", vehicle, nextLevel)
--   AT.upgradeOnce ใช้รูปแบบ S15 ทุกจุด: ตรวจเงิน (Cash) ก่อน · ใช้ล็อก State.upgradeBuying ร่วมกับ S15
--   แสดง ✅ เมื่อเซิร์ฟเวอร์ตอบรับ "และ" อ่านระดับใหม่ได้สูงขึ้นจริงเท่านั้น
function AT.upgradeOnce(kind)
    local v = getMyVehicle()
    if not v then return false, "⚠ ไม่พบรถ / ยังไม่ได้ขึ้นรถ" end
    if not tuneRemote then return false, "❌ TuneUpgrade Remote ไม่พบ" end
    if not netSeal then return false, "❌ NetSeal ไม่พร้อม" end
    if State.upgradeBuying then return false, "⏳ มีการอัปเกรดอื่นกำลังทำงาน" end
    local ups = (kind == "Engine") and getEngUpgrades() or getBrkUpgrades()
    local currLevel = getUpgradeLevel(v, kind)
    if currLevel >= #ups - 1 then return nil, "✅ " .. kind .. " อยู่ระดับสูงสุดแล้ว" end
    local nextLevel = currLevel + 1
    local nextData  = ups[nextLevel + 1]
    local nextName  = nextData and nextData.th or ("Stage " .. nextLevel)
    local nextPrice = nextData and nextData.price or 0
    local cash = LocalPlayer:GetAttribute("Cash") or 0
    if cash < nextPrice then
        return false, string.format("💰 %s: เงินไม่พอ ต้องการ %s มี %s", kind, fmt(nextPrice), fmt(cash))
    end
    State.upgradeBuying = true
    local r1, r2 = netInvoke(tuneRemote, kind, v, nextLevel)
    State.upgradeBuying = false
    if not r1 then return false, "⚠ " .. kind .. ": " .. tostring(r2 or "เซิร์ฟเวอร์ไม่ยืนยัน") end
    for _ = 1, 10 do
        task.wait(0.3)
        if getUpgradeLevel(v, kind) >= nextLevel then
            return true, "✅ " .. kind .. " → " .. nextName .. " (ยืนยันระดับใหม่แล้ว)"
        end
    end
    return false, "⏳ " .. kind .. ": เซิร์ฟเวอร์ตอบรับแต่ยังอ่านระดับใหม่ไม่ได้ — ยังไม่นับว่าสำเร็จ"
end

local function runAutoTune()
    if AT.busy or AT.cooldown > 0 then return end
    local generation = AT.generation or 0
    AT.busy = true
    AT.cooldown = 15
    local ok, err = pcall(function()
        if not AT.engAuto and not AT.brkAuto then
            AT.status = "⏸ เปิด Engine Auto / Brake Auto ก่อน"
            return
        end
        local msgs = {}
        for _, kind in ipairs({ "Engine", "Brake" }) do
            if generation ~= (AT.generation or 0) then
                table.insert(msgs, "⏹ ยกเลิกโดย STOP ALL")
                break
            end
            if (kind == "Engine" and AT.engAuto) or (kind == "Brake" and AT.brkAuto) then
                local res, msg = AT.upgradeOnce(kind)
                table.insert(msgs, msg)
                if res == true then task.wait(1) end
            end
        end
        AT.status = table.concat(msgs, " | ")
    end)
    if not ok then AT.status = "⚠ Auto Tune error: " .. tostring(err):sub(1, 60) end
    AT.busy = false
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 7: LOAD UI LIBRARY (Rayfield; pinned release)
-- The old x2Swiftz/Scoot/Source.lua endpoint no longer resolves.
-- Disable optional library analytics/network requests before loading.
-- ══════════════════════════════════════════════════════════════
local ScootURL = "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/de3d86ad723d4b268c707e18c88350269bcaebe9/source.lua"
local Scoot
local uiOk, uiErr = pcall(function()
    if type(loadstring) ~= "function" then
        error("Executor ไม่มี loadstring")
    end
    if type(getgenv) == "function" then
        local env = getgenv()
        env.DISABLE_RAYFIELD_REQUESTS = true
        env.RAYFIELD_ANALYTICS = false
    end
    local source = game:HttpGet(ScootURL)
    if type(source) ~= "string" or #source < 1000 then
        error("ได้รับไฟล์ UI ว่างหรือไม่สมบูรณ์จาก URL")
    end
    local chunk, compileErr = loadstring(source)
    if not chunk then error("แปลไฟล์ UI ไม่สำเร็จ: " .. tostring(compileErr)) end
    Scoot = chunk()
    if type(Scoot) ~= "table" or type(Scoot.CreateWindow) ~= "function" then
        error("UI library ไม่มี CreateWindow ที่ต้องใช้")
    end
end)
if not uiOk then
    local pg = LocalPlayer:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("BALLKUN_ERR")
    if old then old:Destroy() end
    local sg = Instance.new("ScreenGui")
    sg.Name = "BALLKUN_ERR"
    sg.ResetOnSpawn = false
    sg.Parent = pg
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0, 520, 0, 90)
    lbl.Position = UDim2.new(0.5, -260, 0.1, 0)
    lbl.BackgroundColor3 = Color3.fromRGB(190, 45, 55)
    lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 14
    lbl.TextWrapped = true
    lbl.Text = "BALL KUN V13.0: โหลด UI ไม่สำเร็จ\n" .. tostring(uiErr):sub(1, 220)
    lbl.Parent = sg
    error("UI load failed: " .. tostring(uiErr))
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 8: CREATE WINDOW
-- ══════════════════════════════════════════════════════════════
local BKNavPanelRef = nil
local Window = Scoot:CreateWindow({
    Name        = "BALL KUN HUB V13.0 ALL-IN-ONE",
    DisableRayfieldPrompts = true,
    LoadingTitle= "MAHANAKHON RACING",
    LoadingSubtitle = "กำลังโหลดระบบ...",
    ConfigurationSaving = {Enabled = false},
})

-- V13: รวม 17 หน้าจอเดิมให้เหลือ 4 หมวดหลัก และใช้ Tab object เดียวต่อหมวด
-- ทุก control เดิมยังถูกสร้าง แต่จัดกลุ่มใหม่เพื่อลดจำนวนเมนู
local BK_TAB_GROUPS = {
    ["📊 Dashboard"] = "🏠 หน้าหลัก",
    ["👤 Player Profile"] = "🏠 หน้าหลัก",
    ["📈 Statistics"] = "🏠 หน้าหลัก",
    ["⚙ Settings"] = "🏠 หน้าหลัก",
    ["🎮 ควบคุมหลัก"] = "🏠 หน้าหลัก",
    ["💼 Jobs"] = "💼 งาน",
    ["🌾 Farm"] = "💼 งาน",
    ["🤖 Auto Job"] = "💼 งาน",
    ["📋 Quests"] = "💼 งาน",
    ["🚗 Vehicle"] = "🚗 รถ",
    ["🔩 Piston Shop"] = "🚗 รถ",
    ["🔧 Engine & Brake"] = "🚗 รถ",
    ["🔬 ECU Tuning"] = "🚗 รถ",
    ["🏪 Tune Shop"] = "🚗 รถ",
    ["🎨 Vehicle Look"] = "🚗 รถ",
    ["⚙ Auto Tune"] = "🚗 รถ",
    ["📍 Route Recorder"] = "🗺 แผนที่",
}
do
    local originalCreateTab = Window.CreateTab
    local groupedTabs = {}
    Window.CreateTab = function(self, name, ...)
        local displayName = BK_TAB_GROUPS[name] or name
        local tab = groupedTabs[displayName]
        if not tab then
            tab = originalCreateTab(self, displayName, ...)
            groupedTabs[displayName] = tab
            if tab and type(tab.CreateDropdown) == "function" then
                local originalCreateDropdown = tab.CreateDropdown
                tab.CreateDropdown = function(tabSelf, settings)
                    local callback = settings and settings.Callback
                    if type(callback) == "function" then
                        settings.Callback = function(value)
                            if type(value) == "table" then value = value[1] end
                            return callback(value)
                        end
                    end
                    return originalCreateDropdown(tabSelf, settings)
                end
            end
        end
        return tab
    end
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 9: PAGE — DASHBOARD (หน้าหลัก)
-- ══════════════════════════════════════════════════════════════
local DashTab = Window:CreateTab("📊 Dashboard", nil)

DashTab:CreateLabel("══ ข้อมูลรวด ══")
local lblPlayer = DashTab:CreateLabel("👤 ผู้เล่น: " .. LocalPlayer.DisplayName)
local lblCash   = DashTab:CreateLabel("💰 เงิน: กำลังโหลด...")
local lblJob    = DashTab:CreateLabel("💼 งาน: กำลังโหลด...")
DashTab:CreateLabel("──────────────────")
local lblVeh    = DashTab:CreateLabel("🚗 รถ: ยังไม่ได้ขึ้นรถ")
local lblFuelD  = DashTab:CreateLabel("⛽ น้ำมัน: —")
local lblHealthD= DashTab:CreateLabel("🔧 เครื่อง: —")
local lblBoreD  = DashTab:CreateLabel("🔩 ลูกสูบ: —")
DashTab:CreateLabel("──────────────────")
local lblServerMsg = DashTab:CreateLabel("✅ ระบบพร้อม")
DashTab:CreateLabel("🛡 ความปลอดภัยบัญชี: ไม่มีระบบใดรับประกันการไม่ถูกแบน")
DashTab:CreateLabel("⚠ ใช้เฉพาะฟังก์ชันที่เกมอนุญาต และหยุดระบบอัตโนมัติเมื่อพบความผิดปกติ")

DashTab:CreateButton({
    Name     = "🔄 รีเฟรชข้อมูล",
    Callback = function()
        lblServerMsg:Set("⏳ กำลังรีเฟรช...")
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 10: PAGE — PLAYER PROFILE PREMIUM  [V12.1 EXPANDED]
-- ══════════════════════════════════════════════════════════════
local ProfileTab = Window:CreateTab("👤 Player Profile", nil)

ProfileTab:CreateLabel("══ โปรไฟล์ผู้เล่น PREMIUM ══")

-- Identity
local lblPUsername    = ProfileTab:CreateLabel("👤 Username: "    .. LocalPlayer.Name)
local lblPDisplayName = ProfileTab:CreateLabel("💬 DisplayName: " .. LocalPlayer.DisplayName)
local lblPUserId      = ProfileTab:CreateLabel("🆔 UserId: "      .. tostring(LocalPlayer.UserId))
local lblPAccountAge  = ProfileTab:CreateLabel("📅 Account Age: " .. LocalPlayer.AccountAge .. " วัน ("
    .. math.floor(LocalPlayer.AccountAge / 365) .. " ปี)")

ProfileTab:CreateLabel("──────────────────")

-- Game attributes (realtime)
local lblPCash  = ProfileTab:CreateLabel("💰 เงิน: กำลังโหลด...")
local lblPLevel = ProfileTab:CreateLabel("⭐ Level: กำลังโหลด...")
local lblPJob   = ProfileTab:CreateLabel("💼 งาน: กำลังโหลด...")
local lblPOdo   = ProfileTab:CreateLabel("🛣️ Odometer: กำลังโหลด...")

ProfileTab:CreateLabel("──────────────────")

-- Character status (realtime)
local lblPCharHP  = ProfileTab:CreateLabel("❤️ Character HP: —")
local lblPPos     = ProfileTab:CreateLabel("📍 Position: —")

ProfileTab:CreateLabel("──────────────────")

-- Vehicle status (realtime)
local lblPVehicle  = ProfileTab:CreateLabel("🚗 Vehicle: —")
local lblPVFuel    = ProfileTab:CreateLabel("⛽ Fuel: —")
local lblPVHealth  = ProfileTab:CreateLabel("🔧 Engine Health: —")

ProfileTab:CreateLabel("──────────────────")

-- Session
local lblPSession = ProfileTab:CreateLabel("⏱ Session: 0:00")

-- Thumbnail note (Scoot labels ไม่รองรับ Image — แสดง URL แทน)
local thumbUrl = string.format("https://www.roblox.com/headshot-thumbnail/image?userId=%d&width=150&height=150&format=png", LocalPlayer.UserId)
ProfileTab:CreateLabel("🖼 Thumbnail URL:")
ProfileTab:CreateLabel(thumbUrl:sub(1,70))

ProfileTab:CreateLabel("──────────────────")

ProfileTab:CreateButton({
    Name     = "🔄 Refresh Profile",
    Callback = function()
        -- อัปเดต character health + position ทันที
        local char = LocalPlayer.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                lblPCharHP:Set(string.format("❤️ Character HP: %.0f / %.0f", hum.Health, hum.MaxHealth))
            else
                lblPCharHP:Set("❤️ Character HP: UNKNOWN")
            end
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                local p = root.Position
                lblPPos:Set(string.format("📍 X=%.0f  Y=%.0f  Z=%.0f", p.X, p.Y, p.Z))
            else
                lblPPos:Set("📍 Position: UNKNOWN")
            end
        else
            lblPCharHP:Set("❤️ Character HP: ไม่มี Character")
            lblPPos:Set("📍 Position: ไม่มี Character")
        end
        lblServerMsg:Set("🔄 Profile รีเฟรชแล้ว")
    end,
})

ProfileTab:CreateButton({
    Name     = "📋 Copy Profile Info",
    Callback = function()
        local cash  = LocalPlayer:GetAttribute("Cash")
        local jobId = LocalPlayer:GetAttribute("Job")
        local level = LocalPlayer:GetAttribute("Level")
        local odo   = LocalPlayer:GetAttribute("Odometer")
        local char  = LocalPlayer.Character
        local hum   = char and char:FindFirstChildOfClass("Humanoid")
        local root  = char and char:FindFirstChild("HumanoidRootPart")

        local text = string.format(
            "=== BALL KUN Player Profile ===\n"
            .. "Username: %s\nDisplayName: %s\nUserId: %d\n"
            .. "Account Age: %d วัน (%d ปี)\n"
            .. "Cash: %s\nLevel: %s\nJob: %s\n"
            .. "Odometer: %s\n"
            .. "Char HP: %s\n"
            .. "Position: %s",
            LocalPlayer.Name,
            LocalPlayer.DisplayName,
            LocalPlayer.UserId,
            LocalPlayer.AccountAge,
            math.floor(LocalPlayer.AccountAge / 365),
            cash  and fmt(cash)  or "UNKNOWN",
            level and tostring(level) or "UNKNOWN",
            jobId and getJobName(jobId) or "UNKNOWN",
            odo   and string.format("%.2f กม.", odo / STUDS_KM) or "UNKNOWN",
            hum   and string.format("%.0f / %.0f", hum.Health, hum.MaxHealth) or "UNKNOWN",
            root  and string.format("X=%.0f Y=%.0f Z=%.0f", root.Position.X, root.Position.Y, root.Position.Z) or "UNKNOWN"
        )

        local ok = pcall(setclipboard, text)
        lblServerMsg:Set(ok and "📋 คัดลอกแล้ว!" or "⚠ setclipboard ไม่รองรับใน executor นี้")
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 11: PAGE — VEHICLE MONITOR
-- ══════════════════════════════════════════════════════════════
local VehTab = Window:CreateTab("🚗 Vehicle", nil)

VehTab:CreateLabel("══ ยานพาหนะ ══")
local lblVName   = VehTab:CreateLabel("รถ: —")
local lblVId     = VehTab:CreateLabel("ID: —")
local lblVCat    = VehTab:CreateLabel("ประเภท: —")
VehTab:CreateLabel("──────────────────")
VehTab:CreateLabel("── เครื่องยนต์ ──")
local lblVFuel   = VehTab:CreateLabel("⛽ น้ำมัน: —")
local lblVHealth = VehTab:CreateLabel("❤️ สุขภาพ: —")
local lblVPower  = VehTab:CreateLabel("⚡ กำลัง: —")
VehTab:CreateLabel("──────────────────")
VehTab:CreateLabel("── อัตโนมัติ ──")

local toggleAutoFuel = VehTab:CreateToggle({
    Name         = "⛽ Auto Fuel (เข้าใกล้ปั๊มอัตโนมัติ)",
    CurrentValue = false,
    Callback     = function(v)
        State.autoFuel = v
        if not v then
            State.autoFuelBusy = false
            lblServerMsg:Set("⛽ Auto Fuel ปิดแล้ว")
        end
    end,
})

-- [V12.1] สถานะ Auto Fuel realtime
local lblAutoFuelState = VehTab:CreateLabel("⛽ Auto Fuel: OFF")

VehTab:CreateSlider({
    Name         = "เติมที่ % (Fuel Threshold)",
    Range        = {5, 60},
    Increment    = 5,
    CurrentValue = 25,
    Callback     = function(v) State.fuelThresh = v end,
})

-- [V12.1] Target Fuel: เติมถึงกี่ %
VehTab:CreateSlider({
    Name         = "เติมถึง % (Target Fuel)",
    Range        = {30, 100},
    Increment    = 5,
    CurrentValue = 100,
    Callback     = function(v) State.fuelTarget = v end,
})

local toggleAutoRepair = VehTab:CreateToggle({
    Name         = "🔧 Auto Repair (เข้าใกล้ร้านซ่อมอัตโนมัติ)",
    CurrentValue = false,
    Callback     = function(v)
        State.autoRepair = v
        if not v then
            State.autoRepairBusy = false
            lblServerMsg:Set("🔧 Auto Repair ปิดแล้ว")
        end
    end,
})

-- [V12.1] สถานะ Auto Repair realtime
local lblAutoRepairState = VehTab:CreateLabel("🔧 Auto Repair: OFF")

VehTab:CreateSlider({
    Name         = "ซ่อมที่ % (Repair Threshold)",
    Range        = {5, 80},
    Increment    = 5,
    CurrentValue = 40,
    Callback     = function(v) State.repairThresh = v end,
})

VehTab:CreateLabel("──────────────────")

VehTab:CreateButton({
    Name     = "⛽ เติมน้ำมันตอนนี้",
    Callback = function()
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ") return end
        local fuel = getFuel(v)
        -- [V12.1 FIX] guard nil — ไม่สามารถคำนวณ amount ได้ถ้า fuel = nil
        if fuel == nil then
            lblServerMsg:Set("❌ Fuel: UNKNOWN — ไม่ทราบระดับน้ำมันปัจจุบัน")
            return
        end
        local amount = State.fuelTarget - fuel
        if amount <= 0 then lblServerMsg:Set("✅ น้ำมันถึงเป้าหมายแล้ว") return end
        local cost = math.ceil(amount * CFG.FUEL_PRICE)
        lblServerMsg:Set(string.format("⏳ เติม %.0f หน่วย (฿%d)...", amount, cost))
        local ok, msg = netInvoke(careRemote, "Fuel", v, amount)
        lblServerMsg:Set(ok and ("✅ " .. (msg or "เติมน้ำมันแล้ว")) or ("❌ " .. (msg or "เติมไม่ได้")))
    end,
})

VehTab:CreateButton({
    Name     = "🔧 ซ่อมเครื่องตอนนี้",
    Callback = function()
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ") return end
        local hp = getHealth(v)
        -- [V12.1 FIX] guard nil — ไม่สามารถคำนวณ cost ได้ถ้า hp = nil
        if hp == nil then
            lblServerMsg:Set("❌ EngineHealth: UNKNOWN — ไม่สามารถซ่อมได้")
            return
        end
        local damage = 100 - hp
        if damage <= 0 then lblServerMsg:Set("✅ เครื่องสมบูรณ์อยู่แล้ว") return end
        local cost = math.ceil(damage * CFG.REPAIR_PRICE)
        -- [V12.1] ตรวจเงินก่อนซ่อม
        local cash = LocalPlayer:GetAttribute("Cash") or 0
        if cash < cost then
            lblServerMsg:Set(string.format("❌ เงินไม่พอ — ต้องการ %s มีแค่ %s", fmt(cost), fmt(cash)))
            return
        end
        lblServerMsg:Set(string.format("⏳ ซ่อม %.0f HP (฿%d)...", damage, cost))
        local ok, msg = netInvoke(careRemote, "Repair", v)
        lblServerMsg:Set(ok and ("✅ " .. (msg or "ซ่อมเสร็จแล้ว")) or ("❌ " .. (msg or "ซ่อมไม่ได้")))
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 12: PAGE — PISTON SHOP
-- ══════════════════════════════════════════════════════════════
local PistonTab = Window:CreateTab("🔩 Piston Shop", nil)

PistonTab:CreateLabel("══ ร้านลูกสูบ ══")
local lblBoreCurr = PistonTab:CreateLabel("🔩 ลูกสูบปัจจุบัน: —")
local lblBoreTier = PistonTab:CreateLabel("🏷️ Tier: —")
local lblBoreAccel= PistonTab:CreateLabel("⚡ Accel ×: —")
local lblBoreTop  = PistonTab:CreateLabel("🏎️ Top Speed ×: —")
PistonTab:CreateLabel("──────────────────")

-- Bag
PistonTab:CreateLabel("🎒 กระเป๋าลูกสูบ:")
local lblBag = PistonTab:CreateLabel("กำลังโหลด...")

-- [V12.1 FIX] Single bag call เท่านั้น (ก่อนหน้า bug 3 calls)
PistonTab:CreateButton({
    Name     = "🔄 รีเฟรชกระเป๋า",
    Callback = function()
        if State.pistonBagLoading then
            lblBag:Set("⏳ กำลังโหลดอยู่ กรุณารอ...")
            return
        end
        State.pistonBagLoading = true
        lblBag:Set("⏳ กำลังโหลด...")

        -- SINGLE CALL (V12.1 fix: เดิมเรียก 3 ครั้ง)
        local ok2, data = netInvoke(pistonRemote, "Bag")

        State.pistonBagLoading = false
        if not ok2 or type(data) ~= "table" then
            State.pistonBag = nil
            lblBag:Set(type(data)=="string" and ("NOT FOUND — "..data) or "UNKNOWN")
            return
        end
        State.pistonBag = data
        local parts = {}
        for sz, cnt in pairs(data) do
            if cnt and cnt > 0 then
                local t, ic = tierFor(sz)
                table.insert(parts, string.format("%s %dmm×%d (%s)", ic, sz, cnt, t))
            end
        end
        lblBag:Set(#parts > 0 and table.concat(parts, "  |  ") or "กระเป๋าว่าง")
    end,
})

PistonTab:CreateLabel("──────────────────")
PistonTab:CreateLabel("── ซื้อลูกสูบ ──")

-- Dropdown ขนาด
local sizeOptions = {}
for _, sz in CFG.PISTON_SIZES do
    local tier, ic = tierFor(sz)
    local price = CFG.PISTON_PRICES[sz]
    table.insert(sizeOptions, string.format("%s %dmm — %s", ic, sz, fmt(price)))
end

local selectedBuySize = CFG.PISTON_SIZES[1]
local lblBuySizeInfo  = PistonTab:CreateLabel(string.format("เลือก: %dmm — %s", selectedBuySize, fmt(CFG.PISTON_PRICES[selectedBuySize])))

PistonTab:CreateDropdown({
    Name           = "เลือกขนาดลูกสูบ",
    Options        = sizeOptions,
    CurrentOption  = {sizeOptions[1]},
    Callback       = function(opt)
        local sz = tonumber(opt:match("(%d+)mm"))
        if sz then
            selectedBuySize = sz
            local tier, ic = tierFor(sz)
            local price = CFG.PISTON_PRICES[sz] or 0
            lblBuySizeInfo:Set(string.format("เลือก: %s%dmm — %s [%s]", ic, sz, fmt(price), tier))
        end
    end,
})

PistonTab:CreateButton({
    Name     = "🛒 ซื้อลูกสูบ",
    Callback = function()
        -- [V12.1] ป้องกัน duplicate buy
        if State.pistonBuying then
            lblServerMsg:Set("⏳ กำลังซื้ออยู่ กรุณารอ...")
            return
        end
        if not selectedBuySize then lblServerMsg:Set("❌ ยังไม่ได้เลือกขนาด") return end

        -- [V12.1] Big Bore Rule check
        local v = getMyVehicle()
        if v and pistonShared and pistonShared.stockBore then
            local vid = getVehicleId(v)
            if vid then
                local stockBore = pistonShared.stockBore(vid)
                if stockBore and stockBore >= 65 and selectedBuySize <= stockBore then
                    lblServerMsg:Set(string.format(
                        "❌ Big Bore Rule: รถนี้ stock bore %dmm — ต้องซื้อ > %dmm เท่านั้น",
                        stockBore, stockBore))
                    return
                end
            end
        end

        -- เช็คเงิน
        local price = CFG.PISTON_PRICES[selectedBuySize] or 0
        local cash = LocalPlayer:GetAttribute("Cash") or 0
        if cash < price then
            lblServerMsg:Set(string.format("❌ เงินไม่พอ — ต้องการ %s มีแค่ %s", fmt(price), fmt(cash)))
            return
        end

        State.pistonBuying = true
        lblServerMsg:Set(string.format("⏳ ซื้อลูกสูบ %dmm...", selectedBuySize))
        local ok, msg = netInvoke(pistonRemote, "Buy", selectedBuySize)
        State.pistonBuying = false
        lblServerMsg:Set(ok and ("✅ " .. (msg or "ซื้อสำเร็จ")) or ("❌ " .. (msg or "ซื้อไม่ได้")))
    end,
})

PistonTab:CreateLabel("── ใส่ลูกสูบ ──")

local selectedFitSize = CFG.PISTON_SIZES[1]
local lblFitSizeInfo  = PistonTab:CreateLabel(string.format("จะใส่: %dmm", selectedFitSize))

PistonTab:CreateDropdown({
    Name           = "เลือกขนาดที่จะใส่",
    Options        = sizeOptions,
    CurrentOption  = {sizeOptions[1]},
    Callback       = function(opt)
        local sz = tonumber(opt:match("(%d+)mm"))
        if sz then
            selectedFitSize = sz
            local tier, ic = tierFor(sz)
            lblFitSizeInfo:Set(string.format("จะใส่: %s%dmm [%s]", ic, sz, tier))
        end
    end,
})

PistonTab:CreateButton({
    Name     = "🔩 ใส่ลูกสูบ (Fit)",
    Callback = function()
        -- [V12.1] ป้องกัน duplicate fit
        if State.pistonFitting then
            lblServerMsg:Set("⏳ กำลัง install อยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ") return end

        -- ตรวจ PistonFitting attribute (server กำลัง install)
        if v:GetAttribute("PistonFitting") ~= nil then
            lblServerMsg:Set("⏳ Server กำลัง install อยู่ กรุณารอ")
            return
        end

        local vid = getVehicleId(v)
        -- [V12.1] ตรวจ pistonShared.fits ถ้ามี
        if pistonShared and pistonShared.fits then
            local canFit, fitErr = pistonShared.fits(vid, selectedFitSize)
            if not canFit then
                lblServerMsg:Set("❌ " .. (fitErr or "รถคันนี้ใส่ลูกขนาดนี้ไม่ได้"))
                return
            end
        end

        -- ตรวจ bag ว่ามีลูกสูบขนาดนี้ไหม
        if State.pistonBag then
            local cnt = State.pistonBag[selectedFitSize]
            if not cnt or cnt <= 0 then
                lblServerMsg:Set(string.format("❌ ไม่มีลูกสูบ %dmm ในกระเป๋า — กรอง Bag ก่อน", selectedFitSize))
                return
            end
        end

        State.pistonFitting = true
        lblServerMsg:Set(string.format("⏳ กำลังใส่ลูกสูบ %dmm...", selectedFitSize))
        local ok, msg = netInvoke(pistonRemote, "Fit", v, selectedFitSize)
        State.pistonFitting = false
        lblServerMsg:Set(ok and ("✅ " .. (msg or "ใส่ลูกสูบแล้ว")) or ("❌ " .. (msg or "ใส่ไม่ได้")))
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 13: PAGE — JOBS
-- ══════════════════════════════════════════════════════════════
local JobsTab = Window:CreateTab("💼 Jobs", nil)

JobsTab:CreateLabel("══ ระบบงาน ══")
local lblCurrJob = JobsTab:CreateLabel("💼 งานปัจจุบัน: กำลังโหลด...")
JobsTab:CreateLabel("──────────────────")
JobsTab:CreateLabel("── รายการงาน (จาก JobShared Dump) ──")

if jobShared and jobShared.JOBS then
    for _, job in jobShared.JOBS do
        if not job.closed then
            JobsTab:CreateLabel(string.format("  • %s (%s)", job.th or job.id, job.en or job.id))
        end
    end
else
    JobsTab:CreateLabel("  ⚠ โหลดรายการงานไม่ได้ — " .. tostring(e4))
end

JobsTab:CreateLabel("──────────────────")
JobsTab:CreateLabel("ℹ เปลี่ยนงานผ่าน NPC ในเกมตามปกติ")

-- ══════════════════════════════════════════════════════════════
-- SECTION 14: PAGE — FARM SYSTEM  [V12.1: Auto Answer DISABLED]
-- ══════════════════════════════════════════════════════════════
local FarmTab = Window:CreateTab("🌾 Farm", nil)

FarmTab:CreateLabel("══ Farm System ══")
FarmTab:CreateLabel("ℹ FarmCheck RemoteEvent ยืนยันจาก remotes.json")

-- [V12.1] คำเตือน payload structure ไม่รู้จัก
FarmTab:CreateLabel("──────────────────")
FarmTab:CreateLabel("⚠ SYSTEM LOCKED BY SERVER")
FarmTab:CreateLabel("เหตุผล: Cryptographic Stamp ไม่สามารถตรวจสอบได้")
FarmTab:CreateLabel("Farm Auto Answer: DISABLED — ไม่มีการเรียก FarmCheckAnswer")
FarmTab:CreateLabel("ไม่มีการสร้าง/ส่ง Fake Stamp และไม่รายงานว่าสำเร็จโดยไม่มี Server Confirmation")
FarmTab:CreateLabel("──────────────────")

local lblFarmStatus = FarmTab:CreateLabel("สถานะ: SYSTEM LOCKED BY SERVER")
local lblFarmRaw    = FarmTab:CreateLabel("Raw event: —")
local lblFarmCount  = FarmTab:CreateLabel("รับ event: 0 ครั้ง")
local farmEventCount = 0

-- [V12.1] Toggle แสดงไว้แต่ force disabled เสมอ
FarmTab:CreateToggle({
    Name         = "🌾 Auto Farm Answer  [⚠ PAYLOAD UNKNOWN]",
    CurrentValue = false,
    Callback     = function(_v)
        -- Force ไม่ทำงาน — payload structure ยังไม่ยืนยัน
        lblFarmStatus:Set("🔒 SYSTEM LOCKED BY SERVER — Cryptographic Stamp ตรวจสอบไม่ได้")
        lblServerMsg:Set("🔒 Farm: SYSTEM LOCKED BY SERVER")
    end,
})

-- Remote references
local farmCheckRemote = remotesFolder and remotesFolder:FindFirstChild("FarmCheck")

FarmTab:CreateLabel("──────────────────")
FarmTab:CreateLabel("FarmCheck Event: " .. (farmCheckRemote and "✅ FOUND (LISTEN ONLY)" or "❌ NOT FOUND"))
FarmTab:CreateLabel("FarmCheckAnswer: NOT VERIFIED — ไม่เรียกใช้งาน")

FarmTab:CreateButton({
    Name = "▶ START",
    Callback = function()
        lblFarmStatus:Set("🔒 SYSTEM LOCKED BY SERVER")
        lblFarmRaw:Set("เหตุผล: Cryptographic Stamp ไม่สามารถตรวจสอบได้")
        lblServerMsg:Set("🔒 Farm: SYSTEM LOCKED BY SERVER")
    end,
})
FarmTab:CreateButton({
    Name = "⏹ STOP",
    Callback = function()
        lblFarmStatus:Set("⏹ STOPPED")
        lblServerMsg:Set("Farm: STOPPED")
    end,
})

if farmCheckRemote then
    -- [V12.1 FIX] รับ event แต่ไม่ auto-answer เด็ดขาด
    farmCheckRemote.OnClientEvent:Connect(function(...)
        farmEventCount = farmEventCount + 1
        local args = {...}
        local preview = ""
        for _, val in args do
            preview = preview .. "[" .. tostring(val) .. "]"
            if #preview > 60 then preview = preview .. "..." break end
        end
        lblFarmStatus:Set("📡 FarmCheck Event #" .. farmEventCount)
        lblFarmRaw:Set("Raw: " .. (preview ~= "" and preview or "(no args)"))
        lblFarmCount:Set("รับ event: " .. farmEventCount .. " ครั้ง")
        -- ห้ามส่ง auto-answer — payload structure ไม่รู้จัก
    end)
else
    FarmTab:CreateLabel("⚠ FarmCheck Event ไม่พบ — ไม่สามารถรับ event ได้")
end

-- ══════════════════════════════════════════════════════════════
-- SECTION 15: TUNING SYSTEM RECOVERY  [V12.2 — FULLY VERIFIED]
-- ══════════════════════════════════════════════════════════════
-- Sources:
--   TuneUpgrade: verified จาก TuneHubClient.LocalScript + GameShared.UPGRADES
--   TuneShop:    verified จาก TuneShopClient.LocalScript
--   Ecu Sound:   verified จาก EcuPanel.LocalScript + EcuShared
--   Attributes:  verified จาก Vehicle model attributes ใน Dump
-- ══════════════════════════════════════════════════════════════

-- ── Label declarations (ใช้ใน updateAll S19 ด้วย) ──
local lblEngLevel, lblEngInfo, lblEngNext, lblEngCost
local lblBrkLevel, lblBrkInfo, lblBrkNext, lblBrkCost
local lblEcuGain, lblEcuIdleA, lblEcuRevA
local lblEcuIdleSel, lblEcuRevSel
local lblTuneShopVeh, lblTuneShopStatus
local lblCustWheel, lblCustShock, lblCustSeat, lblCustRadiator, lblCustEngine, lblCustCarbon
local lblExhaust, lblExhSound, lblExhType
local lblDRLStyle, lblDRLMode, lblDRLSpeed, lblDRLSplit
local lblPaintColor, lblPaintFinish

-- ══════════════════════════════════════════
-- S15a: Tab — Engine & Brake Upgrade
-- ══════════════════════════════════════════
local EngBrakeTab = Window:CreateTab("🔧 Engine & Brake", nil)

EngBrakeTab:CreateLabel("══ ระบบ Upgrade Engine & Brake ══")
EngBrakeTab:CreateLabel("✅ Verified: TuneHubClient.LocalScript + GameShared.UPGRADES")
EngBrakeTab:CreateLabel("TuneUpgrade Remote: " .. (tuneRemote and "✅ FOUND" or "❌ NOT FOUND"))
EngBrakeTab:CreateLabel("──────────────────")
EngBrakeTab:CreateLabel("── Engine Upgrade ──")

lblEngLevel = EngBrakeTab:CreateLabel("⚙ Engine: กำลังโหลด...")
lblEngInfo  = EngBrakeTab:CreateLabel("⚡ Accel: — | 🏎 Top: —")
lblEngNext  = EngBrakeTab:CreateLabel("⬆ Next: —")
lblEngCost  = EngBrakeTab:CreateLabel("💰 Cost: —")

EngBrakeTab:CreateButton({
    Name = "⬆ อัปเกรด Engine ขั้นถัดไป",
    Callback = function()
        if State.upgradeBuying then
            lblServerMsg:Set("⏳ กำลัง upgrade อยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ") return end
        if not tuneRemote then lblServerMsg:Set("❌ TuneUpgrade Remote ไม่พบ") return end
        if not netSeal then lblServerMsg:Set("❌ NetSeal ไม่พร้อม") return end

        local engUps    = getEngUpgrades()
        local currLevel = getUpgradeLevel(v, "Engine")

        if currLevel >= 3 then
            lblServerMsg:Set("✅ Engine อยู่ที่ Max Level (Stage 3) แล้ว")
            return
        end

        local nextLevel = currLevel + 1
        local nextData  = engUps[nextLevel + 1]  -- Lua 1-indexed: level 0=idx1, level 1=idx2 ...
        local nextName  = nextData and nextData.th or ("Stage " .. nextLevel)
        local nextPrice = nextData and nextData.price or 0

        local cash = LocalPlayer:GetAttribute("Cash") or 0
        if cash < nextPrice then
            lblServerMsg:Set(string.format("❌ เงินไม่พอ — ต้องการ %s มีแค่ %s", fmt(nextPrice), fmt(cash)))
            return
        end

        State.upgradeBuying = true
        lblServerMsg:Set(string.format("⏳ Upgrade Engine → %s (%s)...", nextName, fmt(nextPrice)))
        -- Verified invoke: (tuneRemote, "Engine", vehicle, targetLevel)
        local ok2, r2 = netInvoke(tuneRemote, "Engine", v, nextLevel)
        State.upgradeBuying = false

        if ok2 then
            lblServerMsg:Set(string.format("✅ Engine Upgrade → %s สำเร็จ!", nextName))
        else
            lblServerMsg:Set("❌ Engine Upgrade ล้มเหลว: " .. tostring(r2 or ""):sub(1,40))
        end
    end,
})

EngBrakeTab:CreateLabel("──────────────────")
EngBrakeTab:CreateLabel("── Brake Upgrade ──")

lblBrkLevel = EngBrakeTab:CreateLabel("🛑 Brake: กำลังโหลด...")
lblBrkInfo  = EngBrakeTab:CreateLabel("🛑 Brake Multiplier: —")
lblBrkNext  = EngBrakeTab:CreateLabel("⬆ Next: —")
lblBrkCost  = EngBrakeTab:CreateLabel("💰 Cost: —")

EngBrakeTab:CreateButton({
    Name = "⬆ อัปเกรด Brake ขั้นถัดไป",
    Callback = function()
        if State.upgradeBuying then
            lblServerMsg:Set("⏳ กำลัง upgrade อยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ") return end
        if not tuneRemote then lblServerMsg:Set("❌ TuneUpgrade Remote ไม่พบ") return end
        if not netSeal then lblServerMsg:Set("❌ NetSeal ไม่พร้อม") return end

        local brkUps    = getBrkUpgrades()
        local currLevel = getUpgradeLevel(v, "Brake")

        if currLevel >= 3 then
            lblServerMsg:Set("✅ Brake อยู่ที่ Max Level (Stage 3) แล้ว")
            return
        end

        local nextLevel = currLevel + 1
        local nextData  = brkUps[nextLevel + 1]
        local nextName  = nextData and nextData.th or ("Stage " .. nextLevel)
        local nextPrice = nextData and nextData.price or 0

        local cash = LocalPlayer:GetAttribute("Cash") or 0
        if cash < nextPrice then
            lblServerMsg:Set(string.format("❌ เงินไม่พอ — ต้องการ %s มีแค่ %s", fmt(nextPrice), fmt(cash)))
            return
        end

        State.upgradeBuying = true
        lblServerMsg:Set(string.format("⏳ Upgrade Brake → %s (%s)...", nextName, fmt(nextPrice)))
        -- Verified invoke: (tuneRemote, "Brake", vehicle, targetLevel)
        local ok2, r2 = netInvoke(tuneRemote, "Brake", v, nextLevel)
        State.upgradeBuying = false

        if ok2 then
            lblServerMsg:Set(string.format("✅ Brake Upgrade → %s สำเร็จ!", nextName))
        else
            lblServerMsg:Set("❌ Brake Upgrade ล้มเหลว: " .. tostring(r2 or ""):sub(1,40))
        end
    end,
})

EngBrakeTab:CreateLabel("──────────────────")
EngBrakeTab:CreateLabel("ℹ ข้อมูล: GameShared.UPGRADES Dump (Engine 4 stages, Brake 4 stages)")
EngBrakeTab:CreateLabel("ℹ invoke: netSeal.invoke(TuneUpgrade, tile, model, level)")
EngBrakeTab:CreateLabel("ℹ ต้องขึ้นรถก่อน และอยู่ในระยะที่เซิร์ฟเวอร์กำหนด")

-- ══════════════════════════════════════════
-- S15b: Tab — ECU Tuning
-- ══════════════════════════════════════════
local EcuTab = Window:CreateTab("🔬 ECU Tuning", nil)

EcuTab:CreateLabel("══ ระบบ ECU Tuning ══")
EcuTab:CreateLabel("✅ Verified: EcuShared + EcuPanel.LocalScript Dump")
EcuTab:CreateLabel("Ecu Remote: " .. (ecuRemote and "✅ FOUND" or "❌ NOT FOUND"))
EcuTab:CreateLabel("EcuShared:  " .. (ecuShared  and "✅ LOADED" or "⚠ NOT LOADED (ใช้ CFG fallback)"))
EcuTab:CreateLabel("──────────────────")
EcuTab:CreateLabel("── ค่า ECU ปัจจุบัน (อ่านจาก Attribute) ──")

lblEcuGain  = EcuTab:CreateLabel("🔧 ECU Gain: กำลังโหลด...")
lblEcuIdleA = EcuTab:CreateLabel("🔊 Idle Speed (attr): กำลังโหลด...")
lblEcuRevA  = EcuTab:CreateLabel("🔊 Rev Speed (attr): กำลังโหลด...")

EcuTab:CreateLabel("──────────────────")
EcuTab:CreateLabel("── Sound Adjust — Ecu 'Sound' ──")
EcuTab:CreateLabel("ℹ Sound = ปรับเสียงเครื่องยนต์เท่านั้น")
EcuTab:CreateLabel("ℹ ไม่กระทบ performance / ค่าจริงของรถ")
EcuTab:CreateLabel("ℹ Verified: EcuPanel.LocalScript → Ecu 'Sound', {k=.., v=..}")
EcuTab:CreateLabel("──────────────────")

-- Idle Speed slider: 0.70–1.60 step 0.05 → Range {70,160} Increment 5
lblEcuIdleSel = EcuTab:CreateLabel("🎚 Idle ที่เลือก: 1.00")

EcuTab:CreateSlider({
    Name         = "Idle Speed (0.70 – 1.60)",
    Range        = {70, 160},
    Increment    = 5,
    CurrentValue = 100,
    Callback     = function(val)
        State.ecuIdleVal = val / 100
        lblEcuIdleSel:Set(string.format("🎚 Idle ที่เลือก: %.2f", State.ecuIdleVal))
    end,
})

EcuTab:CreateButton({
    Name = "🔊 ส่ง Idle Speed",
    Callback = function()
        if State.ecuSoundBusy then
            lblServerMsg:Set("⏳ กำลังส่งอยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ") return end
        if not ecuRemote then lblServerMsg:Set("❌ Ecu Remote ไม่พบ") return end
        if not netSeal then lblServerMsg:Set("❌ NetSeal ไม่พร้อม") return end

        State.ecuSoundBusy = true
        lblServerMsg:Set(string.format("⏳ ส่ง Idle Speed = %.2f...", State.ecuIdleVal))
        -- Verified: Ecu "Sound", model, {k="Idle", v=value}
        local ok2, r2 = netInvoke(ecuRemote, "Sound", v, {k="Idle", v=State.ecuIdleVal})
        State.ecuSoundBusy = false

        if ok2 then
            lblServerMsg:Set(string.format("✅ Idle Speed = %.2f สำเร็จ", State.ecuIdleVal))
        else
            lblServerMsg:Set("❌ Idle Speed ล้มเหลว: " .. tostring(r2 or ""):sub(1,40))
        end
    end,
})

EcuTab:CreateLabel("──────────────────")

-- Rev Speed slider: 0.50–2.00 step 0.05 → Range {50,200} Increment 5
lblEcuRevSel = EcuTab:CreateLabel("🎚 Rev ที่เลือก: 1.00")

EcuTab:CreateSlider({
    Name         = "Rev Speed (0.50 – 2.00)",
    Range        = {50, 200},
    Increment    = 5,
    CurrentValue = 100,
    Callback     = function(val)
        State.ecuRevVal = val / 100
        lblEcuRevSel:Set(string.format("🎚 Rev ที่เลือก: %.2f", State.ecuRevVal))
    end,
})

EcuTab:CreateButton({
    Name = "🔊 ส่ง Rev Speed",
    Callback = function()
        if State.ecuSoundBusy then
            lblServerMsg:Set("⏳ กำลังส่งอยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ") return end
        if not ecuRemote then lblServerMsg:Set("❌ Ecu Remote ไม่พบ") return end
        if not netSeal then lblServerMsg:Set("❌ NetSeal ไม่พร้อม") return end

        State.ecuSoundBusy = true
        lblServerMsg:Set(string.format("⏳ ส่ง Rev Speed = %.2f...", State.ecuRevVal))
        -- Verified: Ecu "Sound", model, {k="Rev", v=value}
        local ok2, r2 = netInvoke(ecuRemote, "Sound", v, {k="Rev", v=State.ecuRevVal})
        State.ecuSoundBusy = false

        if ok2 then
            lblServerMsg:Set(string.format("✅ Rev Speed = %.2f สำเร็จ", State.ecuRevVal))
        else
            lblServerMsg:Set("❌ Rev Speed ล้มเหลว: " .. tostring(r2 or ""):sub(1,40))
        end
    end,
})

EcuTab:CreateLabel("──────────────────")
EcuTab:CreateLabel("── Full ECU Tune (88 ค่า) ──")
EcuTab:CreateLabel("⚠ ไม่รองรับใน HUB — NOT AVAILABLE")
EcuTab:CreateLabel("ℹ Ecu 'Send' ต้องใช้ file 88 ค่า (11 RPM × 8 tables)")
EcuTab:CreateLabel("ℹ HUB ไม่สามารถอ่านค่า ECU ปัจจุบัน 88 จุดจากเซิร์ฟเวอร์ได้")
EcuTab:CreateLabel("ℹ ใช้ ProximityPrompt ที่ Tune Hub ในเกมแทน")
EcuTab:CreateLabel("ℹ (ส่ง 'Send' โดยไม่มีค่าปัจจุบันจะทำให้ tune file เสียหาย)")

-- ══════════════════════════════════════════
-- S15c: Tab — Tune Shop
-- ══════════════════════════════════════════
local TuneShopTab = Window:CreateTab("🏪 Tune Shop", nil)

TuneShopTab:CreateLabel("══ Tune Shop ══")
TuneShopTab:CreateLabel("✅ Verified: TuneShopClient.LocalScript Dump")
TuneShopTab:CreateLabel("TuneShop Remote: " .. (tuneShopRemote and "✅ FOUND" or "❌ NOT FOUND"))
TuneShopTab:CreateLabel("──────────────────")
TuneShopTab:CreateLabel("ℹ 'Bring' = ส่งรถไปที่ Tune Hub Seat")
TuneShopTab:CreateLabel("ℹ เมื่อ Bring สำเร็จ → TuneHubClient เปิด Tune UI ในเกมอัตโนมัติ")
TuneShopTab:CreateLabel("ℹ 'Cancel' = ยกเลิก (ส่งรถกลับ)")
TuneShopTab:CreateLabel("──────────────────")

lblTuneShopVeh    = TuneShopTab:CreateLabel("🚗 รถที่จะ Bring: ไม่ได้ขึ้นรถ")
lblTuneShopStatus = TuneShopTab:CreateLabel("สถานะ: รอ")

TuneShopTab:CreateButton({
    Name = "🚗 Bring รถมาที่ Tune Shop",
    Callback = function()
        if State.tuneShopBusy then
            lblServerMsg:Set("⏳ กำลัง Bring อยู่ กรุณารอ...")
            return
        end
        local v = getMyVehicle()
        if not v then
            lblServerMsg:Set("❌ ไม่พบรถ / ยังไม่ได้ขึ้นรถ")
            lblTuneShopStatus:Set("สถานะ: ❌ ไม่พบรถ")
            return
        end
        if not tuneShopRemote then
            lblServerMsg:Set("❌ TuneShop Remote ไม่พบ")
            return
        end
        if not netSeal then
            lblServerMsg:Set("❌ NetSeal ไม่พร้อม")
            return
        end

        State.tuneShopBusy = true
        lblTuneShopStatus:Set("สถานะ: ⏳ กำลัง Bring...")
        lblServerMsg:Set("⏳ กำลัง Bring รถไปที่ Tune Shop...")

        -- Direct pcall เพื่อดัก 3 return values: (success, msg, vehicleType)
        -- Verified: TuneShopClient → pcall(netSeal.invoke, tuneShop, "Bring", vehicleModel)
        local callOk, v3, v4, v5 = pcall(netSeal.invoke, tuneShopRemote, "Bring", v)
        State.tuneShopBusy = false

        if not callOk then
            lblTuneShopStatus:Set("สถานะ: ❌ SERVER ERROR")
            lblServerMsg:Set("❌ TuneShop Bring: SERVER ERROR")
            return
        end

        if v3 then
            -- v3=success, v4=message, v5=vehicleType ("bike"/"car")
            local vtype = v5 and (" [" .. tostring(v5) .. "]") or ""
            lblTuneShopStatus:Set("สถานะ: ✅ Bring สำเร็จ" .. vtype)
            lblServerMsg:Set("✅ TuneShop Bring สำเร็จ" .. vtype
                .. (v4 and (" — " .. tostring(v4):sub(1,30)) or ""))
        else
            local errMsg = tostring(v4 or "ล้มเหลว"):sub(1,40)
            lblTuneShopStatus:Set("สถานะ: ❌ " .. errMsg)
            lblServerMsg:Set("❌ TuneShop Bring ล้มเหลว: " .. errMsg)
        end
    end,
})

TuneShopTab:CreateButton({
    Name = "❌ Cancel (ยกเลิก Bring)",
    Callback = function()
        if State.tuneShopBusy then
            lblServerMsg:Set("⏳ รอ Bring เสร็จก่อน...")
            return
        end
        local v = getMyVehicle()
        if not v then lblServerMsg:Set("❌ ไม่พบรถ") return end
        if not tuneShopRemote then lblServerMsg:Set("❌ TuneShop Remote ไม่พบ") return end

        lblServerMsg:Set("⏳ กำลัง Cancel...")
        -- Verified: TuneShopClient → "Cancel", vehicleModel
        local ok2, r2 = netInvoke(tuneShopRemote, "Cancel", v)
        local statusTxt = ok2 and "✅ Cancel สำเร็จ" or ("❌ " .. tostring(r2 or ""):sub(1,30))
        lblTuneShopStatus:Set("สถานะ: " .. statusTxt)
        lblServerMsg:Set(ok2 and "✅ TuneShop Cancel สำเร็จ"
                              or ("❌ Cancel ล้มเหลว: " .. tostring(r2 or ""):sub(1,40)))
    end,
})

TuneShopTab:CreateLabel("──────────────────")
TuneShopTab:CreateLabel("ℹ ต้องขึ้นรถก่อน และอยู่ใกล้ Tune Shop")
TuneShopTab:CreateLabel("ℹ Bring สำเร็จ → เกมเปิด Tune UI อัตโนมัติ (ไม่ต้องกดเพิ่ม)")

-- ══════════════════════════════════════════
-- S15d: Tab — Vehicle Look (READ-ONLY)
-- ══════════════════════════════════════════
local VehicleLookTab = Window:CreateTab("🎨 Vehicle Look", nil)

VehicleLookTab:CreateLabel("══ ข้อมูลตกแต่งรถ (READ-ONLY) ══")
VehicleLookTab:CreateLabel("ℹ แสดงค่า Attribute จากรถโดยตรง — ไม่ส่ง Remote")
VehicleLookTab:CreateLabel("ℹ เปลี่ยนค่าผ่าน Tune Hub ProximityPrompt ในเกม")
VehicleLookTab:CreateLabel("──────────────────")
VehicleLookTab:CreateLabel("── Customization ──")

lblCustWheel    = VehicleLookTab:CreateLabel("🔧 PartWheel: —")
lblCustShock    = VehicleLookTab:CreateLabel("🔧 PartShock: —")
lblCustSeat     = VehicleLookTab:CreateLabel("💺 PartSeat: —")
lblCustRadiator = VehicleLookTab:CreateLabel("🔧 PartRadiator: —")
lblCustEngine   = VehicleLookTab:CreateLabel("🔧 PartEngineCover: —")
lblCustCarbon   = VehicleLookTab:CreateLabel("⚫ Carbon: —")

VehicleLookTab:CreateLabel("──────────────────")
VehicleLookTab:CreateLabel("── Exhaust ──")

lblExhaust  = VehicleLookTab:CreateLabel("💨 PartExhaust: —")
lblExhSound = VehicleLookTab:CreateLabel("🔊 PartExhaustSound: —")
lblExhType  = VehicleLookTab:CreateLabel("💨 Exhaust: —")

VehicleLookTab:CreateLabel("──────────────────")
VehicleLookTab:CreateLabel("── Lighting (DRL) ──")

lblDRLStyle = VehicleLookTab:CreateLabel("💡 DRLStyle: —")
lblDRLMode  = VehicleLookTab:CreateLabel("💡 DRLMode: —")
lblDRLSpeed = VehicleLookTab:CreateLabel("💡 DRLSpeed: —")
lblDRLSplit = VehicleLookTab:CreateLabel("💡 DRLSplit: —")

VehicleLookTab:CreateLabel("──────────────────")
VehicleLookTab:CreateLabel("── Paint & Finish ──")

lblPaintColor  = VehicleLookTab:CreateLabel("🎨 Paint: —")
lblPaintFinish = VehicleLookTab:CreateLabel("✨ Finish: —")

VehicleLookTab:CreateLabel("──────────────────")

VehicleLookTab:CreateButton({
    Name = "🔄 รีเฟรชข้อมูลตกแต่ง",
    Callback = function()
        lblServerMsg:Set("🔄 รีเฟรช Vehicle Look — อัปเดตรอบถัดไปใน 0.5 วิ")
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 16: PAGE — ROUTE RECORDER
-- ══════════════════════════════════════════════════════════════
local RecTab = Window:CreateTab("📍 Route Recorder", nil)
RecTab:CreateLabel("══ แผนที่และนำทาง ══")
RecTab:CreateButton({
    Name = "🗺 เปิดแผงนำทางใน BALL KUN HUB",
    Callback = function()
        if BKNavPanelRef then
            BKNavPanelRef.Visible = true
        else
            warn("[BALL KUN] แผงนำทางยังเริ่มต้นไม่เสร็จ ลองอีกครั้ง")
        end
    end,
})

RecTab:CreateLabel("══ บันทึกเส้นทาง ══")
local lblRecStatus = RecTab:CreateLabel("สถานะ: ไม่ได้บันทึก")
local lblRecStats  = RecTab:CreateLabel("จุด: 0 | ระยะ: 0.00 กม.")

local recConn, recStart, recDist, recLast = nil, nil, 0, nil
local savedRoutes = {}

RecTab:CreateButton({
    Name     = "▶ เริ่มบันทึก",
    Callback = function()
        if State.recording then lblRecStatus:Set("⚠ กำลังบันทึกอยู่แล้ว") return end
        State.recording = true
        State.waypoints = {}
        recStart = tick(); recDist = 0; recLast = nil
        lblRecStatus:Set("🔴 กำลังบันทึก...")
        local t = 0
        recConn = RunService.Heartbeat:Connect(function(dt)
            t = t + dt
            if t < 1 then return end; t = 0
            local char = LocalPlayer.Character
            if not char then return end
            local root = char:FindFirstChild("HumanoidRootPart")
            if not root then return end
            local pos = root.Position
            if recLast then recDist = recDist + (pos - recLast).Magnitude end
            recLast = pos
            table.insert(State.waypoints, {p=pos, t=tick()-recStart})
            lblRecStats:Set(string.format("จุด: %d | ระยะ: %.2f กม.", #State.waypoints, recDist/STUDS_KM))
        end)
    end,
})

RecTab:CreateButton({
    Name     = "⏹ หยุดและบันทึก",
    Callback = function()
        if not State.recording then lblRecStatus:Set("⚠ ยังไม่ได้บันทึก") return end
        if recConn then recConn:Disconnect(); recConn = nil end
        State.recording = false
        local dur = recStart and (tick() - recStart) or 0
        local n = #State.waypoints
        local km = recDist / STUDS_KM
        table.insert(savedRoutes, {
            name = string.format("Route #%d (%.2fกม.)", #savedRoutes+1, km),
            pts  = n, km = km, dur = dur,
        })
        lblRecStatus:Set(string.format("💾 บันทึกแล้ว: %d จุด | %.2f กม. | %.0f วิ", n, km, dur))
    end,
})

RecTab:CreateButton({
    Name     = "✖ ยกเลิก",
    Callback = function()
        if recConn then recConn:Disconnect(); recConn = nil end
        State.recording = false
        State.waypoints = {}
        lblRecStatus:Set("⏸ ยกเลิกแล้ว")
    end,
})

RecTab:CreateLabel("── Routes ที่บันทึกแล้ว ──")
local lblSavedRoutes = RecTab:CreateLabel("ยังไม่มี route ที่บันทึก")

local function refreshRoutes()
    if #savedRoutes == 0 then
        lblSavedRoutes:Set("ยังไม่มี route ที่บันทึก")
        return
    end
    local lines = {}
    for i, r in savedRoutes do
        table.insert(lines, string.format("%d. %s", i, r.name))
    end
    lblSavedRoutes:Set(table.concat(lines, "\n"))
end

RecTab:CreateButton({ Name="🔄 รีเฟรชรายการ", Callback=refreshRoutes })

-- ══════════════════════════════════════════════════════════════
-- SECTION 17: PAGE — STATISTICS
-- ══════════════════════════════════════════════════════════════
local StatsTab = Window:CreateTab("📈 Statistics", nil)

StatsTab:CreateLabel("══ สถิติ ══")
local lblStatSession = StatsTab:CreateLabel("⏱ Session: 0:00")
local lblStatFuel    = StatsTab:CreateLabel("⛽ เติมน้ำมัน: 0 ครั้ง")
local lblStatRepair  = StatsTab:CreateLabel("🔧 ซ่อมเครื่อง: 0 ครั้ง")
local lblStatDist    = StatsTab:CreateLabel("🛣️ Odometer: กำลังโหลด...")

local statStart = tick()
local statFuel, statRepair = 0, 0

-- ══════════════════════════════════════════════════════════════
-- SECTION 18: PAGE — SETTINGS
-- ══════════════════════════════════════════════════════════════
local SettingsTab = Window:CreateTab("⚙ Settings", nil)

SettingsTab:CreateLabel("══ การตั้งค่า ══")
SettingsTab:CreateLabel("── Auto Service ──")

SettingsTab:CreateSlider({
    Name         = "Fuel Threshold (%)",
    Range        = {5, 60},
    Increment    = 5,
    CurrentValue = State.fuelThresh,
    Callback     = function(v)
        State.fuelThresh = v
        CFG.AUTO_FUEL_THRESH = v
    end,
})

SettingsTab:CreateSlider({
    Name         = "Fuel Target (%)",
    Range        = {30, 100},
    Increment    = 5,
    CurrentValue = State.fuelTarget,
    Callback     = function(v)
        State.fuelTarget = v
    end,
})

SettingsTab:CreateSlider({
    Name         = "Repair Threshold (%)",
    Range        = {5, 80},
    Increment    = 5,
    CurrentValue = State.repairThresh,
    Callback     = function(v)
        State.repairThresh = v
        CFG.AUTO_REPAIR_THRESH = v
    end,
})

SettingsTab:CreateLabel("──────────────────")
SettingsTab:CreateLabel("── ข้อมูลระบบ ──")
SettingsTab:CreateLabel("Version: V13.0 | Build: 2026-12-05")
SettingsTab:CreateLabel("PlaceId: " .. tostring(PLACE_ID))
SettingsTab:CreateLabel("── Shared Modules ──")
SettingsTab:CreateLabel("GameShared: "   .. (gameShared   and "✅" or ("❌ " .. tostring(e1))))
SettingsTab:CreateLabel("CareShared: "   .. (careShared   and "✅" or ("❌ " .. tostring(e2))))
SettingsTab:CreateLabel("PistonShared: " .. (pistonShared and "✅" or ("❌ " .. tostring(e3))))
SettingsTab:CreateLabel("JobShared: "    .. (jobShared    and "✅" or ("❌ " .. tostring(e4))))
SettingsTab:CreateLabel("NetSeal: "      .. (netSeal      and "✅" or ("❌ " .. tostring(e5))))
SettingsTab:CreateLabel("EcuShared: "    .. (ecuShared    and "✅" or ("❌ " .. tostring(e6))))
SettingsTab:CreateLabel("── Remotes (จาก GameRemotes) ──")
SettingsTab:CreateLabel("Care: "         .. (careRemote     and "✅" or "❌ NOT FOUND"))
SettingsTab:CreateLabel("Piston: "       .. (pistonRemote   and "✅" or "❌ NOT FOUND"))
SettingsTab:CreateLabel("TuneUpgrade: "  .. (tuneRemote     and "✅ VERIFIED" or "❌ NOT FOUND"))
SettingsTab:CreateLabel("TuneShop: "     .. (tuneShopRemote and "✅ VERIFIED" or "❌ NOT FOUND"))
SettingsTab:CreateLabel("Ecu: "          .. (ecuRemote      and "✅ VERIFIED" or "❌ NOT FOUND"))
SettingsTab:CreateLabel("PUMP_REACH: " .. tostring(CFG.PUMP_REACH) .. " studs")

SettingsTab:CreateButton({
    Name     = "🗑 Destroy UI (ปิด)",
    Callback = function()
        Window:Destroy()
    end,
})

-- ══════════════════════════════════════════════════════════════
-- SECTION 20: PAGE — AUTO JOB  [V12.3 NEW — Delivery/Work/CarWash]
-- ══════════════════════════════════════════════════════════════
-- Remote verified: Delivery ✅ (DeliveryClient L1533), Work ✅ (WorkClient L75)
--                 CarWash ✅ (CarWashClient L1099), Job "Plan" ✅ (WorkClient L219)
do -- [V12.4] scope: local ของแท็บนี้ไม่นับเป็น local ระดับบนสุด
local AutoJobTab = Window:CreateTab("🤖 Auto Job", nil)

AutoJobTab:CreateLabel("══ AUTO JOB CONTROLLER ══")
AutoJobTab:CreateLabel("ระบบควบคุมงาน Delivery / Work / Car Wash")
AutoJobTab:CreateLabel("⚠ ต้องขึ้นรถและอยู่ใกล้จุดรับงานก่อนกด Start")

lblAutoJobStatus = AutoJobTab:CreateLabel("สถานะ: ⏸ หยุด")
lblAutoJobType   = AutoJobTab:CreateLabel("งาน: Delivery")
lblAutoJobStats  = AutoJobTab:CreateLabel("ครั้ง: 0 | Cooldown: 0s")

AutoJobTab:CreateLabel("──────────────────")

AutoJobTab:CreateDropdown({
    Name   = "เลือกประเภทงาน",
    Options = {"Delivery", "Work (Mechanic/Builder)", "Car Wash"},
    CurrentOption = "Delivery",
    Callback = function(opt)
        if opt == "Delivery" then
            AJ.jobType = "Delivery"
        elseif opt == "Work (Mechanic/Builder)" then
            AJ.jobType = "Work"
        elseif opt == "Car Wash" then
            AJ.jobType = "CarWash"
        end
        if lblAutoJobType then
            lblAutoJobType:Set("งาน: " .. AJ.jobType)
        end
    end,
})

AutoJobTab:CreateToggle({
    Name         = "🤖 Auto Job (เปิด/ปิดอัตโนมัติ)",
    CurrentValue = false,
    Callback     = function(v)
        AJ.enabled = v
        AJ.status  = v and "⏳ รอ Trigger..." or "⏸ หยุด"
        if lblAutoJobStatus then
            lblAutoJobStatus:Set("สถานะ: " .. AJ.status)
        end
    end,
})

AutoJobTab:CreateLabel("──────────────────")
AutoJobTab:CreateLabel("── Manual Trigger ──")

AutoJobTab:CreateButton({
    Name     = "▶ เริ่มงานทันที (Manual)",
    Callback = function()
        if not AJ.busy then
            AJ.cooldown = 0
            task.spawn(runAutoJob)
        end
    end,
})

AutoJobTab:CreateButton({
    Name     = "⏹ Quit งานปัจจุบัน (Work remote)",
    Callback = function()
        task.spawn(function()
            local ok, r1, r2 = netInvoke(workRemote, "Quit", nil)
            AJ.status = ok and ("✅ Quit: " .. tostring(r2 or "ออกงานแล้ว"))
                            or ("⚠ Quit: " .. tostring(r2 or "ไม่สำเร็จ"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateButton({
    Name     = "⏹ Stop Delivery (Delivery remote)",
    Callback = function()
        task.spawn(function()
            local ok, r1, r2 = netInvoke(deliveryRemote, "Stop", nil)
            AJ.status = ok and ("✅ Stop: " .. tostring(r2 or "หยุด Delivery แล้ว"))
                            or ("⚠ Stop: " .. tostring(r2 or "ไม่สำเร็จ"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateLabel("── Delivery Actions (Manual) ──")
AutoJobTab:CreateLabel("ใช้ได้เมื่ออยู่ในตำแหน่งที่ถูกต้อง")

AutoJobTab:CreateButton({
    Name     = "📦 Box — ติด/ถอดกล่องบนรถ (สลับ)",
    Callback = function()
        task.spawn(function()
            -- [V12.4] แก้ป้าย: DeliveryClient ใช้ "Box" สลับ Add/Remove กล่องอาหาร/พัสดุบนรถ (ไม่ใช่การรับของ)
            local ok, r1, r2 = netInvoke(deliveryRemote, "Box", nil)
            AJ.status = ok and ("✅ Box: " .. tostring(r2 or "สลับกล่องแล้ว"))
                            or ("⚠ Box: " .. tostring(r2 or "ไม่สำเร็จ"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateButton({
    Name     = "✅ Confirm — ยืนยันส่งของ",
    Callback = function()
        task.spawn(function()
            local ok, r1, r2 = netInvoke(deliveryRemote, "Confirm", nil)
            AJ.status = ok and ("✅ Confirm: " .. tostring(r2 or "ส่งของสำเร็จ"))
                            or ("⚠ Confirm: " .. tostring(r2 or "ไม่สำเร็จ"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateButton({
    Name     = "⏭ Skip — ข้ามออเดอร์",
    Callback = function()
        task.spawn(function()
            local ok, r1, r2 = netInvoke(deliveryRemote, "Skip", nil)
            AJ.status = ok and ("✅ Skip: " .. tostring(r2 or "ข้ามแล้ว"))
                            or ("⚠ Skip: " .. tostring(r2 or "ไม่สำเร็จ"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateLabel("── Work Actions (Manual) ──")

AutoJobTab:CreateButton({
    Name     = "📋 Take — รับงานที่ Board",
    Callback = function()
        task.spawn(function()
            local ok, r1, r2 = netInvoke(workRemote, "Take", nil)
            AJ.status = ok and ("✅ Take: " .. tostring(r2 or "รับงานแล้ว"))
                            or ("⚠ Take: " .. tostring(r2 or "ต้องอยู่ใกล้ Job Board"))
            if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        end)
    end,
})

AutoJobTab:CreateButton({
    Name     = "⛔ Done — ปิดใน V12.4 (ต้องทำมินิเกมเอง)",
    Callback = function()
        -- [V12.4] ปิด: WorkClient ส่ง "Done" พร้อมผลที่มินิเกมคืนมา (minigames.play → p1)
        -- V12.3 ส่งค่า 1 เอง = ปลอมผลงาน/ข้ามมินิเกม → ผิดกฎโปรเจกต์ จึงไม่เรียก remote
        AJ.status = "⛔ Done ต้องมาจากมินิเกมของเกมเท่านั้น — ไม่ส่งค่าแทน"
        if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
    end,
})

end -- [V12.4] scope S20

-- ══════════════════════════════════════════════════════════════
-- SECTION 21: PAGE — AUTO TUNE  [V12.3 NEW]
-- ══════════════════════════════════════════════════════════════
-- Remote verified: TuneUpgrade "Engine"/"Brake" ✅ (V12.2 S15a + TuneHubClient dump)
do -- [V12.4] scope: local ของแท็บนี้ไม่นับเป็น local ระดับบนสุด
local AutoTuneTab = Window:CreateTab("⚙ Auto Tune", nil)

AutoTuneTab:CreateLabel("══ AUTO TUNE SYSTEM ══")
AutoTuneTab:CreateLabel("อัปเกรด Engine / Brake อัตโนมัติเมื่อเงินพอ")
AutoTuneTab:CreateLabel("ใช้ TuneUpgrade remote (ยืนยันแล้ว)")

lblAutoTuneStatus = AutoTuneTab:CreateLabel("สถานะ: ⏸ หยุด")

AutoTuneTab:CreateLabel("──────────────────")

AutoTuneTab:CreateToggle({
    Name         = "⚙ Auto Engine Upgrade",
    CurrentValue = false,
    Callback     = function(v)
        AT.engAuto = v
        AT.status  = v and "⏳ รอ Trigger Engine..." or (AT.brkAuto and "⏳ รอ Brake..." or "⏸ หยุด")
        if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end
    end,
})

AutoTuneTab:CreateToggle({
    Name         = "🛑 Auto Brake Upgrade",
    CurrentValue = false,
    Callback     = function(v)
        AT.brkAuto = v
        AT.status  = v and "⏳ รอ Trigger Brake..." or (AT.engAuto and "⏳ รอ Engine..." or "⏸ หยุด")
        if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end
    end,
})

AutoTuneTab:CreateLabel("──────────────────")

AutoTuneTab:CreateButton({
    Name     = "⬆ Upgrade Now (Manual)",
    Callback = function()
        AT.cooldown = 0
        task.spawn(runAutoTune)
    end,
})

AutoTuneTab:CreateButton({
    Name     = "⬆ Engine +1 Level (Manual)",
    Callback = function()
        task.spawn(function()
            -- [V12.4 FIX] รูปแบบเดียวกับ S15 (ตัวรถ + ระดับถัดไป) + ตรวจระดับใหม่จริง
            local _, msg = AT.upgradeOnce("Engine")
            AT.status = msg
            if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end
        end)
    end,
})

AutoTuneTab:CreateButton({
    Name     = "⬆ Brake +1 Level (Manual)",
    Callback = function()
        task.spawn(function()
            -- [V12.4 FIX] รูปแบบเดียวกับ S15 (ตัวรถ + ระดับถัดไป) + ตรวจระดับใหม่จริง
            local _, msg = AT.upgradeOnce("Brake")
            AT.status = msg
            if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end
        end)
    end,
})

AutoTuneTab:CreateLabel("── ข้อมูล Upgrade Stages ──")
AutoTuneTab:CreateLabel("Engine: Stock → Stage1(฿5k) → Stage2(฿15k) → Stage3(฿30k)")
AutoTuneTab:CreateLabel("Brake:  Stock → Sport(฿1k) → Disc(฿2.5k) → Race(฿6k)")

end -- [V12.4] scope S21

-- ══════════════════════════════════════════════════════════════
-- SECTION 22: PAGE — AUTO QUEST  [V12.3 NEW]
-- ══════════════════════════════════════════════════════════════
-- Quest data: LocalPlayer:GetAttribute("Quests") → JSON
-- QuestShared (verified): DAILY/WEEKLY quest goals และ reward amounts
-- Quest remote verified (remotes.json) แต่ invoke pattern ยังไม่ verify → display-only
do -- [V12.4] scope: local ของแท็บนี้ไม่นับเป็น local ระดับบนสุด
local AutoQuestTab = Window:CreateTab("📋 Quests", nil)

AutoQuestTab:CreateLabel("══ AUTO QUEST DISPLAY ══")
AutoQuestTab:CreateLabel("Quest Remote: ✅ ยืนยัน | Invoke pattern: ยังไม่ verify")
AutoQuestTab:CreateLabel("ระบบนี้อ่านข้อมูล Quest จาก Player Attribute และแสดงผล")

AutoQuestTab:CreateLabel("──────────────────")
AutoQuestTab:CreateLabel("── Daily Quest ──")

lblQuestDJobs = AutoQuestTab:CreateLabel("📦 Jobs:  อ่าน...")
lblQuestDMin  = AutoQuestTab:CreateLabel("⏱ Min:   อ่าน...")
lblQuestDKm   = AutoQuestTab:CreateLabel("🛣 Km:    อ่าน...")

AutoQuestTab:CreateLabel("──────────────────")
AutoQuestTab:CreateLabel("── Weekly Quest ──")

lblQuestWJobs = AutoQuestTab:CreateLabel("📦 Jobs:  อ่าน...")
lblQuestWMin  = AutoQuestTab:CreateLabel("⏱ Min:   อ่าน...")
lblQuestWKm   = AutoQuestTab:CreateLabel("🛣 Km:    อ่าน...")

AutoQuestTab:CreateLabel("──────────────────")
AutoQuestTab:CreateLabel("── Quest Goals (จาก QuestShared Dump) ──")
AutoQuestTab:CreateLabel("Daily Jobs: 3 (฿1k) | 10 (฿3.5k)")
AutoQuestTab:CreateLabel("Daily Min:  15 (฿800) | 60 (฿2.5k)")
AutoQuestTab:CreateLabel("Daily Km:   5 (฿1k) | 20 (฿3k)")
AutoQuestTab:CreateLabel("Weekly Jobs: 40 (฿15k) | 100 (฿40k)")
AutoQuestTab:CreateLabel("Weekly Min:  300 (฿12k) | 900 (฿35k)")
AutoQuestTab:CreateLabel("Weekly Km:   100 (฿15k) | 300 (฿40k)")

AutoQuestTab:CreateLabel("──────────────────")

AutoQuestTab:CreateToggle({
    Name         = "🔄 Auto Refresh Quest Display",
    CurrentValue = false,
    Callback     = function(v)
        AQ.enabled = v
    end,
})

AutoQuestTab:CreateButton({
    Name     = "🔄 Refresh Quest Now",
    Callback = function()
        local qd = getQuestData()
        if not qd then
            lblQuestDJobs:Set("📦 Jobs: ไม่พบข้อมูล")
            lblQuestDMin:Set("⏱ Min:  ไม่พบข้อมูล")
            lblQuestDKm:Set("🛣 Km:   ไม่พบข้อมูล")
            lblQuestWJobs:Set("📦 Jobs: ไม่พบข้อมูล")
            lblQuestWMin:Set("⏱ Min:  ไม่พบข้อมูล")
            lblQuestWKm:Set("🛣 Km:   ไม่พบข้อมูล")
            return
        end
        local dp = (qd.daily  and qd.daily.p)  or {}
        local wp = (qd.weekly and qd.weekly.p) or {}
        local dc = (qd.daily  and qd.daily.c)  or {}
        local wc = (qd.weekly and qd.weekly.c) or {}
        local dnJobs = #dc .. " done"
        local wnJobs = #wc .. " done"
        lblQuestDJobs:Set("📦 D-Jobs: " .. questBar(dp.jobs or 0, 10) .. " | " .. dnJobs)
        lblQuestDMin:Set( "⏱ D-Min:  " .. questBar(dp.min  or 0, 60))
        lblQuestDKm:Set(  "🛣 D-Km:   " .. questBar(dp.km   or 0, 20))
        lblQuestWJobs:Set("📦 W-Jobs: " .. questBar(wp.jobs or 0, 100) .. " | " .. wnJobs)
        lblQuestWMin:Set( "⏱ W-Min:  " .. questBar(wp.min  or 0, 900))
        lblQuestWKm:Set(  "🛣 W-Km:   " .. questBar(wp.km   or 0, 300))
    end,
})

end -- [V12.4] scope S22

-- ══════════════════════════════════════════════════════════════
-- SECTION 23: PAGE — MAIN CONTROLLER  [V12.3 NEW]
-- ══════════════════════════════════════════════════════════════
do -- [V12.4] scope: local ของแท็บนี้ไม่นับเป็น local ระดับบนสุด
local MainCtrlTab = Window:CreateTab("🎮 ควบคุมหลัก", nil)

MainCtrlTab:CreateLabel("══ MAIN CONTROLLER V12.3 ══")
MainCtrlTab:CreateLabel("ควบคุมระบบอัตโนมัติทั้งหมดในที่เดียว")

MainCtrlTab:CreateLabel("──────────────────")
MainCtrlTab:CreateLabel("── System Dashboard ──")

lblMCFuel   = MainCtrlTab:CreateLabel("⛽ Auto Fuel:   OFF")
lblMCRepair = MainCtrlTab:CreateLabel("🔧 Auto Repair: OFF")
lblMCJob    = MainCtrlTab:CreateLabel("🤖 Auto Job:    OFF")
lblMCTune   = MainCtrlTab:CreateLabel("⚙ Auto Tune:   OFF")
lblMCQuest  = MainCtrlTab:CreateLabel("📋 Quest:       OFF")

MainCtrlTab:CreateLabel("──────────────────")
MainCtrlTab:CreateLabel("── Global Controls ──")

MainCtrlTab:CreateButton({
    Name     = "▶▶ START ALL SYSTEMS",
    Callback = function()
        State.autoFuel   = true
        State.autoRepair = true
        AJ.enabled       = true
        AT.engAuto       = true
        AT.brkAuto       = true
        AQ.enabled       = true
        MC.allRunning    = true
        if lblAutoFuelState   then lblAutoFuelState:Set("⛽ Auto Fuel: ON")     end
        if lblAutoRepairState then lblAutoRepairState:Set("🔧 Auto Repair: ON") end
        if lblAutoJobStatus   then lblAutoJobStatus:Set("สถานะ: ⏳ รอ Trigger...") end
        if lblAutoTuneStatus  then lblAutoTuneStatus:Set("สถานะ: ⏳ รอ Trigger...") end
    end,
})

MainCtrlTab:CreateButton({
    Name     = "⏹⏹ STOP ALL SYSTEMS",
    Callback = function()
        State.autoFuel   = false
        State.autoRepair = false
        AJ.generation    = (AJ.generation or 0) + 1
        AT.generation    = (AT.generation or 0) + 1
        AJ.enabled       = false
        AT.engAuto       = false
        AT.brkAuto       = false
        AQ.enabled       = false
        MC.allRunning    = false
        if MC.stopNavigation then pcall(MC.stopNavigation) end
        AJ.status        = "⏸ หยุด (STOP ALL)"
        AT.status        = "⏸ หยุด (STOP ALL)"
        if lblAutoFuelState   then lblAutoFuelState:Set("⛽ Auto Fuel: OFF")     end
        if lblAutoRepairState then lblAutoRepairState:Set("🔧 Auto Repair: OFF") end
        if lblAutoJobStatus   then lblAutoJobStatus:Set("สถานะ: ⏸ หยุด (STOP ALL)") end
        if lblAutoTuneStatus  then lblAutoTuneStatus:Set("สถานะ: ⏸ หยุด (STOP ALL)") end
    end,
})

MainCtrlTab:CreateLabel("──────────────────")
MainCtrlTab:CreateLabel("── Fuel/Repair Quick Toggle ──")

MainCtrlTab:CreateToggle({
    Name         = "⛽ Auto Fuel",
    CurrentValue = State.autoFuel,
    Callback     = function(v) State.autoFuel = v end,
})

MainCtrlTab:CreateToggle({
    Name         = "🔧 Auto Repair",
    CurrentValue = State.autoRepair,
    Callback     = function(v) State.autoRepair = v end,
})

MainCtrlTab:CreateLabel("──────────────────")
MainCtrlTab:CreateLabel("── Job Type Quick Select ──")

MainCtrlTab:CreateButton({
    Name     = "🛵 Select: Delivery",
    Callback = function()
        AJ.jobType = "Delivery"
        if lblAutoJobType then lblAutoJobType:Set("งาน: Delivery") end
    end,
})

MainCtrlTab:CreateButton({
    Name     = "🔨 Select: Work (Mechanic/Builder)",
    Callback = function()
        AJ.jobType = "Work"
        if lblAutoJobType then lblAutoJobType:Set("งาน: Work") end
    end,
})

MainCtrlTab:CreateButton({
    Name     = "🚗 Select: Car Wash",
    Callback = function()
        AJ.jobType = "CarWash"
        if lblAutoJobType then lblAutoJobType:Set("งาน: CarWash") end
    end,
})

MainCtrlTab:CreateLabel("──────────────────")
MainCtrlTab:CreateLabel("── ข้อมูล Remotes V12.3 ──")
MainCtrlTab:CreateLabel("Delivery: " .. (deliveryRemote and "✅" or "❌ NOT FOUND"))
MainCtrlTab:CreateLabel("Quest:    " .. (questRemote    and "✅" or "❌ NOT FOUND"))
MainCtrlTab:CreateLabel("CarWash:  " .. (carWashRemote  and "✅" or "❌ NOT FOUND"))
MainCtrlTab:CreateLabel("AUTO FARM: ⛔ ไม่ตอบ FarmCheck แทนผู้เล่น (ระบบยืนยันว่าเป็นคน)")
MainCtrlTab:CreateLabel("   [V12.4] stampFor อยู่ใน dump แต่การตอบแทน = ข้ามระบบตรวจของเกม")

end -- [V12.4] scope S23

-- ══════════════════════════════════════════════════════════════
-- SECTION 19: MAIN UPDATE LOOP  [V12.2 PATCHED]
-- ══════════════════════════════════════════════════════════════
local updateInterval = 0.5
local lastUpdate     = 0

local function updateAll()
    -- ── Player data ──
    local cash  = LocalPlayer:GetAttribute("Cash")
    local jobId = LocalPlayer:GetAttribute("Job") or "UNKNOWN"
    local level = LocalPlayer:GetAttribute("Level")
    local odo   = LocalPlayer:GetAttribute("Odometer")

    local cashStr  = cash  and fmt(cash)                                   or "UNKNOWN"
    local jobStr   = getJobName(jobId)
    local levelStr = level and tostring(level)                             or "UNKNOWN"
    local odoStr   = odo   and string.format("%.2f กม.", odo / STUDS_KM)  or "UNKNOWN"

    -- Dashboard
    lblCash:Set("💰 เงิน: " .. cashStr)
    lblJob:Set("💼 งาน: " .. jobStr)

    -- Profile
    lblPCash:Set("💰 เงิน: " .. cashStr)
    lblPLevel:Set("⭐ Level: " .. levelStr)
    lblPJob:Set("💼 งาน: " .. jobStr)
    lblPOdo:Set("🛣️ Odometer: " .. odoStr)

    -- Profile: char health + position (realtime)
    local char = LocalPlayer.Character
    if char then
        local hum  = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if hum then
            lblPCharHP:Set(string.format("❤️ Character HP: %.0f / %.0f", hum.Health, hum.MaxHealth))
        else
            lblPCharHP:Set("❤️ Character HP: UNKNOWN")
        end
        if root then
            local p = root.Position
            lblPPos:Set(string.format("📍 X=%.0f  Y=%.0f  Z=%.0f", p.X, p.Y, p.Z))
        else
            lblPPos:Set("📍 Position: UNKNOWN")
        end
    else
        lblPCharHP:Set("❤️ Character HP: ไม่มี Character")
        lblPPos:Set("📍 Position: —")
    end

    -- Stats
    lblStatDist:Set("🛣️ Odometer: " .. odoStr)
    local elapsed = tick() - statStart
    local mm, ss = math.floor(elapsed/60), math.floor(elapsed%60)
    local sessionStr = string.format("%d:%02d", mm, ss)
    lblStatSession:Set("⏱ Session: " .. sessionStr)
    lblPSession:Set("⏱ Session: " .. sessionStr)

    -- Jobs page
    lblCurrJob:Set("💼 งานปัจจุบัน: " .. jobStr)

    -- ── Vehicle data ──
    local v = getMyVehicle()
    if v then
        local vid      = getVehicleId(v)
        local vname    = getVehicleName(vid)
        -- [V12.1 FIX] getFuel/getHealth return nil เมื่อไม่มี attribute
        local fuel     = getFuel(v)
        local health   = getHealth(v)
        local bore     = getBore(v)
        local tier, ic = tierFor(bore)

        -- Dashboard (V12.1: ใช้ fuelStr/healthStr แทน "or 0")
        lblVeh:Set("🚗 รถ: " .. (vname or "UNKNOWN"))
        lblFuelD:Set("⛽ น้ำมัน: "  .. fuelStr(fuel))
        lblHealthD:Set("🔧 เครื่อง: " .. healthStr(health))
        lblBoreD:Set(bore and string.format("🔩 ลูกสูบ: %gmm [%s]", bore, tier) or "🔩 ลูกสูบ: Stock")

        -- Vehicle tab
        lblVName:Set("รถ: " .. (vname or "UNKNOWN"))
        lblVId:Set("ID: " .. (vid or "UNKNOWN"))
        local cat = "UNKNOWN"
        if gameShared and vid then
            local info = gameShared.vehicle and gameShared.vehicle(vid)
            cat = info and (info.category or info.categoryTh or "UNKNOWN") or "UNKNOWN"
        end
        lblVCat:Set("ประเภท: " .. cat)
        lblVFuel:Set("⛽ น้ำมัน: "  .. fuelStr(fuel))
        lblVHealth:Set("❤️ สุขภาพ: " .. healthStr(health))

        -- Power effect (CareShared.HALF_POWER_BELOW=50)
        -- [V12.1 FIX] health nil → power UNKNOWN
        if health ~= nil then
            local power = health >= 50 and 100 or (50 + (health / 50 * 50))
            lblVPower:Set(string.format("⚡ กำลัง: %.0f%%", power))
        else
            lblVPower:Set("⚡ กำลัง: UNKNOWN")
        end

        -- Piston tab
        local tierData = bore and CFG.PISTON_TIERS[bore]
        if bore then
            lblBoreCurr:Set(string.format("🔩 ลูกสูบ: %gmm", bore))
            lblBoreTier:Set(string.format("🏷️ Tier: %s %s", ic, tier))
            if tierData then
                lblBoreAccel:Set(string.format("⚡ Accel ×: %.2f", tierData.accel))
                lblBoreTop:Set(string.format("🏎️ Top Speed ×: %.2f", tierData.top))
            else
                lblBoreAccel:Set("⚡ Accel ×: UNKNOWN")
                lblBoreTop:Set("🏎️ Top Speed ×: UNKNOWN")
            end
        else
            local stockBore = pistonShared and pistonShared.stockBore and vid and pistonShared.stockBore(vid)
            lblBoreCurr:Set(stockBore and string.format("🔩 ลูกสูบ: Stock (%.0fmm)", stockBore) or "🔩 ลูกสูบ: Stock")
            lblBoreTier:Set("🏷️ Tier: STOCK 🔘")
            lblBoreAccel:Set("⚡ Accel ×: 1.00")
            lblBoreTop:Set("🏎️ Top Speed ×: 1.00")
        end

        -- Profile vehicle status
        lblPVehicle:Set("🚗 Vehicle: " .. (vname or "UNKNOWN"))
        lblPVFuel:Set("⛽ Fuel: "          .. fuelStr(fuel))
        lblPVHealth:Set("🔧 Engine Health: " .. healthStr(health))

        -- ══════════════════════════
        -- [V12.2] ENGINE & BRAKE UPGRADE LABELS
        -- ══════════════════════════
        local engUps    = getEngUpgrades()
        local brkUps    = getBrkUpgrades()
        local engLevel  = getUpgradeLevel(v, "Engine")
        local brkLevel  = getUpgradeLevel(v, "Brake")

        -- Engine display
        local engCurr  = engUps[engLevel + 1]
        local engName  = engCurr and engCurr.th    or ("Level " .. engLevel)
        local engAccel = engCurr and engCurr.accel or 1.0
        local engTop   = engCurr and engCurr.top   or 1.0
        lblEngLevel:Set(string.format("⚙ Engine: %s  (Level %d/3)", engName, engLevel))
        lblEngInfo:Set(string.format("⚡ Accel ×%.2f | 🏎 Top ×%.2f", engAccel, engTop))
        if engLevel < 3 then
            local engNext      = engUps[engLevel + 2]
            local engNextName  = engNext and engNext.th    or ("Stage " .. (engLevel+1))
            local engNextAccel = engNext and engNext.accel or 0
            local engNextTop   = engNext and engNext.top   or 0
            local engNextPrice = engNext and engNext.price or 0
            lblEngNext:Set(string.format("⬆ Next: %s  (×%.2f accel, ×%.2f top)", engNextName, engNextAccel, engNextTop))
            lblEngCost:Set("💰 Cost: " .. fmt(engNextPrice))
        else
            lblEngNext:Set("✅ Engine MAX Level (Stage 3)")
            lblEngCost:Set("💰 Cost: —")
        end

        -- Brake display
        local brkCurr  = brkUps[brkLevel + 1]
        local brkName  = brkCurr and brkCurr.th    or ("Level " .. brkLevel)
        local brkBrk   = brkCurr and brkCurr.brake or 1.0
        lblBrkLevel:Set(string.format("🛑 Brake: %s  (Level %d/3)", brkName, brkLevel))
        lblBrkInfo:Set(string.format("🛑 Brake ×%.2f", brkBrk))
        if brkLevel < 3 then
            local brkNext      = brkUps[brkLevel + 2]
            local brkNextName  = brkNext and brkNext.th    or ("Stage " .. (brkLevel+1))
            local brkNextBrk   = brkNext and brkNext.brake or 0
            local brkNextPrice = brkNext and brkNext.price or 0
            lblBrkNext:Set(string.format("⬆ Next: %s  (×%.2f brake)", brkNextName, brkNextBrk))
            lblBrkCost:Set("💰 Cost: " .. fmt(brkNextPrice))
        else
            lblBrkNext:Set("✅ Brake MAX Level (Stage 3)")
            lblBrkCost:Set("💰 Cost: —")
        end

        -- ══════════════════════════
        -- [V12.2] ECU ATTRIBUTE LABELS
        -- ══════════════════════════
        local ecuGainAttr = v:GetAttribute("EcuGain")
        local ecuIdleAttr = v:GetAttribute("EcuIdleSpeed")
        local ecuRevAttr  = v:GetAttribute("EcuRevSpeed")
        lblEcuGain:Set("🔧 ECU Gain: "
            .. (ecuGainAttr ~= nil and string.format("%.2f", ecuGainAttr) or "NOT FOUND"))
        lblEcuIdleA:Set("🔊 Idle Speed (attr): "
            .. (ecuIdleAttr ~= nil and string.format("%.2f", ecuIdleAttr) or "NOT FOUND"))
        lblEcuRevA:Set("🔊 Rev Speed (attr): "
            .. (ecuRevAttr  ~= nil and string.format("%.2f", ecuRevAttr)  or "NOT FOUND"))

        -- ══════════════════════════
        -- [V12.2] TUNE SHOP VEHICLE LABEL
        -- ══════════════════════════
        local vname2 = getVehicleName(vid)
        lblTuneShopVeh:Set("🚗 รถที่จะ Bring: " .. (vname2 or "UNKNOWN"))

        -- ══════════════════════════
        -- [V12.2] VEHICLE LOOK LABELS (read-only attribute display)
        -- ══════════════════════════
        lblCustWheel:Set("🔧 PartWheel: "        .. attrStr(v, "PartWheel"))
        lblCustShock:Set("🔧 PartShock: "        .. attrStr(v, "PartShock"))
        lblCustSeat:Set("💺 PartSeat: "          .. attrStr(v, "PartSeat"))
        lblCustRadiator:Set("🔧 PartRadiator: "  .. attrStr(v, "PartRadiator"))
        lblCustEngine:Set("🔧 PartEngineCover: " .. attrStr(v, "PartEngineCover"))
        lblCustCarbon:Set("⚫ Carbon: "          .. attrStr(v, "Carbon"))
        lblExhaust:Set("💨 PartExhaust: "        .. attrStr(v, "PartExhaust"))
        lblExhSound:Set("🔊 PartExhaustSound: "  .. attrStr(v, "PartExhaustSound"))
        lblExhType:Set("💨 Exhaust: "            .. attrStr(v, "Exhaust"))
        lblDRLStyle:Set("💡 DRLStyle: "          .. attrStr(v, "DRLStyle"))
        lblDRLMode:Set("💡 DRLMode: "            .. attrStr(v, "DRLMode"))
        lblDRLSpeed:Set("💡 DRLSpeed: "          .. attrStr(v, "DRLSpeed"))
        lblDRLSplit:Set("💡 DRLSplit: "          .. attrStr(v, "DRLSplit"))
        lblPaintColor:Set("🎨 Paint: "           .. attrStr(v, "Paint"))
        lblPaintFinish:Set("✨ Finish: "         .. attrStr(v, "Finish"))

        -- ══════════════════════════
        -- [V12.1] AUTO FUEL STATE MACHINE
        -- ══════════════════════════
        if State.autoFuel and not State.autoFuelBusy then
            if fuel == nil then
                lblAutoFuelState:Set("⛽ WAITING — Fuel UNKNOWN")
            elseif State.autoFuelCooldown > 0 then
                -- อยู่ใน cooldown หลัง success/fail
                lblAutoFuelState:Set(string.format("⛽ AUTO FUEL: cooldown %.0fs", State.autoFuelCooldown))
            elseif fuel >= State.fuelTarget then
                -- เต็มแล้ว
                lblAutoFuelState:Set(string.format("⛽ IDLE (%.0f%% ≥ target %.0f%%)", fuel, State.fuelTarget))
            elseif fuel <= State.fuelThresh then
                -- ต้องเติม — เช็คปั๊ม
                if not nearFuelPump() then
                    lblAutoFuelState:Set(string.format("⛽ WAITING — เข้าใกล้ปั๊มก่อน (%.0f%%)", fuel))
                else
                    local amount = math.max(0, State.fuelTarget - fuel)
                    if amount <= 0 then
                        lblAutoFuelState:Set("⛽ IDLE — ถึงเป้าหมายแล้ว")
                    else
                        State.autoFuelBusy = true
                        lblAutoFuelState:Set(string.format("⛽ REFUELING... (%.0f→%.0f%%)", fuel, State.fuelTarget))
                        local ok2, msg2 = netInvoke(careRemote, "Fuel", v, amount)
                        State.autoFuelBusy = false
                        if ok2 then
                            statFuel = statFuel + 1
                            lblStatFuel:Set("⛽ เติมน้ำมัน: " .. statFuel .. " ครั้ง")
                            lblAutoFuelState:Set("⛽ SUCCESS ✅")
                            State.autoFuelCooldown = 5
                        else
                            lblAutoFuelState:Set("⛽ FAILED ❌ — " .. tostring(msg2):sub(1,30))
                            State.autoFuelCooldown = 5
                        end
                    end
                end
            else
                lblAutoFuelState:Set(string.format("⛽ IDLE (%.0f%% > thresh %.0f%%)", fuel, State.fuelThresh))
            end
        elseif not State.autoFuel then
            lblAutoFuelState:Set("⛽ Auto Fuel: OFF")
        end

        -- ══════════════════════════
        -- [V12.1] AUTO REPAIR STATE MACHINE
        -- ══════════════════════════
        if State.autoRepair and not State.autoRepairBusy then
            if health == nil then
                lblAutoRepairState:Set("🔧 WAITING — EngineHealth UNKNOWN")
            elseif State.autoRepairCooldown > 0 then
                lblAutoRepairState:Set(string.format("🔧 AUTO REPAIR: cooldown %.0fs", State.autoRepairCooldown))
            elseif health <= State.repairThresh then
                local damage = 100 - health
                if damage <= 0 then
                    lblAutoRepairState:Set("🔧 IDLE — เครื่องสมบูรณ์")
                else
                    local cost = math.ceil(damage * CFG.REPAIR_PRICE)
                    local cashNow = LocalPlayer:GetAttribute("Cash") or 0
                    if cashNow < cost then
                        lblAutoRepairState:Set(string.format("🔧 WAITING — เงินไม่พอ ต้องการ %s", fmt(cost)))
                    elseif not nearRepairShop() then
                        lblAutoRepairState:Set(string.format("🔧 WAITING — เข้าใกล้ร้านซ่อม (%.0f%%)", health))
                    else
                        State.autoRepairBusy = true
                        lblAutoRepairState:Set(string.format("🔧 REPAIRING... (%.0f%%→100%%)", health))
                        local ok2, msg2 = netInvoke(careRemote, "Repair", v)
                        State.autoRepairBusy = false
                        if ok2 then
                            statRepair = statRepair + 1
                            lblStatRepair:Set("🔧 ซ่อมเครื่อง: " .. statRepair .. " ครั้ง")
                            lblAutoRepairState:Set("🔧 SUCCESS ✅")
                            State.autoRepairCooldown = 8
                        else
                            lblAutoRepairState:Set("🔧 FAILED ❌ — " .. tostring(msg2):sub(1,30))
                            State.autoRepairCooldown = 5
                        end
                    end
                end
            else
                lblAutoRepairState:Set(string.format("🔧 IDLE (%.0f%% > thresh %.0f%%)", health, State.repairThresh))
            end
        elseif not State.autoRepair then
            lblAutoRepairState:Set("🔧 Auto Repair: OFF")
        end

        -- [V12.3] Auto Job status update
        if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        if lblAutoJobStats  then
            lblAutoJobStats:Set(string.format("ครั้ง: %d | Cooldown: %.0fs", AJ.count, math.max(0, AJ.cooldown)))
        end
        -- [V12.3] Auto Tune status update
        if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end

    else
        -- ── ไม่มีรถ ──
        lblVeh:Set("🚗 รถ: ยังไม่ได้ขึ้นรถ")
        lblFuelD:Set("⛽ น้ำมัน: —")
        lblHealthD:Set("🔧 เครื่อง: —")
        lblBoreD:Set("🔩 ลูกสูบ: —")
        lblVName:Set("รถ: NOT FOUND")
        lblVId:Set("ID: —")
        lblVCat:Set("ประเภท: —")
        lblVFuel:Set("⛽ น้ำมัน: —")
        lblVHealth:Set("❤️ สุขภาพ: —")
        lblVPower:Set("⚡ กำลัง: —")
        lblBoreCurr:Set("🔩 ลูกสูบ: —")
        lblBoreTier:Set("🏷️ Tier: —")
        lblBoreAccel:Set("⚡ Accel ×: —")
        lblBoreTop:Set("🏎️ Top Speed ×: —")
        lblPVehicle:Set("🚗 Vehicle: ไม่ได้ขึ้นรถ")
        lblPVFuel:Set("⛽ Fuel: —")
        lblPVHealth:Set("🔧 Engine Health: —")

        -- [V12.2] reset upgrade labels
        lblEngLevel:Set("⚙ Engine: — (ไม่ได้ขึ้นรถ)")
        lblEngInfo:Set("⚡ — | 🏎 —")
        lblEngNext:Set("⬆ Next: —")
        lblEngCost:Set("💰 Cost: —")
        lblBrkLevel:Set("🛑 Brake: — (ไม่ได้ขึ้นรถ)")
        lblBrkInfo:Set("🛑 Brake ×: —")
        lblBrkNext:Set("⬆ Next: —")
        lblBrkCost:Set("💰 Cost: —")

        -- [V12.2] reset ECU labels
        lblEcuGain:Set("🔧 ECU Gain: —")
        lblEcuIdleA:Set("🔊 Idle Speed (attr): —")
        lblEcuRevA:Set("🔊 Rev Speed (attr): —")

        -- [V12.2] reset TuneShop label
        lblTuneShopVeh:Set("🚗 รถที่จะ Bring: ไม่ได้ขึ้นรถ")

        -- [V12.2] reset Vehicle Look labels
        lblCustWheel:Set("🔧 PartWheel: —")
        lblCustShock:Set("🔧 PartShock: —")
        lblCustSeat:Set("💺 PartSeat: —")
        lblCustRadiator:Set("🔧 PartRadiator: —")
        lblCustEngine:Set("🔧 PartEngineCover: —")
        lblCustCarbon:Set("⚫ Carbon: —")
        lblExhaust:Set("💨 PartExhaust: —")
        lblExhSound:Set("🔊 PartExhaustSound: —")
        lblExhType:Set("💨 Exhaust: —")
        lblDRLStyle:Set("💡 DRLStyle: —")
        lblDRLMode:Set("💡 DRLMode: —")
        lblDRLSpeed:Set("💡 DRLSpeed: —")
        lblDRLSplit:Set("💡 DRLSplit: —")
        lblPaintColor:Set("🎨 Paint: —")
        lblPaintFinish:Set("✨ Finish: —")

        if State.autoFuel   then lblAutoFuelState:Set("⛽ WAITING — ไม่พบรถ")   end
        if State.autoRepair then lblAutoRepairState:Set("🔧 WAITING — ไม่พบรถ") end
        -- [V12.3] no-vehicle status for new systems
        if lblAutoJobStatus then lblAutoJobStatus:Set("สถานะ: " .. AJ.status) end
        if lblAutoTuneStatus then lblAutoTuneStatus:Set("สถานะ: " .. AT.status) end
    end

    -- [V12.3] Main Controller Dashboard labels
    if lblMCFuel   then lblMCFuel:Set("⛽ Auto Fuel:   " .. (State.autoFuel   and "🟢 ON" or "⭕ OFF")) end
    if lblMCRepair then lblMCRepair:Set("🔧 Auto Repair: " .. (State.autoRepair and "🟢 ON" or "⭕ OFF")) end
    if lblMCJob    then lblMCJob:Set("🤖 Auto Job:    " .. (AJ.enabled and "🟢 ON ["..AJ.jobType.."]" or "⭕ OFF")) end
    if lblMCTune   then lblMCTune:Set("⚙ Auto Tune:   " .. ((AT.engAuto or AT.brkAuto) and "🟢 ON" or "⭕ OFF")) end
    if lblMCQuest  then lblMCQuest:Set("📋 Quest Refresh: " .. (AQ.enabled and "🟢 ON" or "⭕ OFF")) end
end

-- ── Heartbeat Loop ──
RunService.Heartbeat:Connect(function(dt)
    lastUpdate = lastUpdate + dt

    -- [V12.1] แยก cooldown อิสระ
    if State.autoFuelCooldown   > 0 then State.autoFuelCooldown   = State.autoFuelCooldown   - dt end
    if State.autoRepairCooldown > 0 then State.autoRepairCooldown = State.autoRepairCooldown - dt end

    -- [V12.3] New system cooldown timers
    if AJ.cooldown > 0 then AJ.cooldown = AJ.cooldown - dt end
    if AT.cooldown > 0 then AT.cooldown = AT.cooldown - dt end

    -- [V12.3] Auto Job loop — trigger every 10s when enabled
    ajTimer = ajTimer + dt
    if AJ.enabled and ajTimer >= 10 and not AJ.busy then
        ajTimer = 0
        task.spawn(runAutoJob)
    end

    -- [V12.3] Auto Tune loop — trigger every 15s when engAuto or brkAuto enabled
    atTimer = atTimer + dt
    if (AT.engAuto or AT.brkAuto) and atTimer >= 15 and not AT.busy then
        atTimer = 0
        task.spawn(runAutoTune)
    end

    -- [V12.3] Auto Quest refresh — every 5s when enabled
    aqTimer = aqTimer + dt
    if AQ.enabled and aqTimer >= 5 then
        aqTimer = 0
        local qd = getQuestData()
        if qd and lblQuestDJobs then
            local dp = (qd.daily  and qd.daily.p)  or {}
            local wp = (qd.weekly and qd.weekly.p) or {}
            local dc = (qd.daily  and qd.daily.c)  or {}
            local wc = (qd.weekly and qd.weekly.c) or {}
            lblQuestDJobs:Set("📦 D-Jobs: " .. questBar(dp.jobs or 0, 10))
            lblQuestDMin:Set( "⏱ D-Min:  " .. questBar(dp.min  or 0, 60))
            lblQuestDKm:Set(  "🛣 D-Km:   " .. questBar(dp.km   or 0, 20))
            lblQuestWJobs:Set("📦 W-Jobs: " .. questBar(wp.jobs or 0, 100))
            lblQuestWMin:Set( "⏱ W-Min:  " .. questBar(wp.min  or 0, 900))
            lblQuestWKm:Set(  "🛣 W-Km:   " .. questBar(wp.km   or 0, 300))
        end
    end

    if lastUpdate < updateInterval then return end
    lastUpdate = 0
    local ok, err = pcall(updateAll)
    if not ok then
        pcall(function() lblServerMsg:Set("⚠ Update error: " .. tostring(err):sub(1,60)) end)
    end
end)

-- ── แจ้งโหลดสำเร็จ ──
do -- [V12.4] scope loadMsg
local loadMsg = string.format(
    "✅ BALL KUN HUB V13.0 ALL-IN-ONE | GS=%s CS=%s PS=%s JS=%s NS=%s ES=%s | TuneUp=%s Shop=%s Ecu=%s",
    gameShared    and "✓" or "✗",
    careShared    and "✓" or "✗",
    pistonShared  and "✓" or "✗",
    jobShared     and "✓" or "✗",
    netSeal       and "✓" or "✗",
    ecuShared     and "✓" or "✗",
    tuneRemote    and "✓" or "✗",
    tuneShopRemote and "✓" or "✗",
    ecuRemote     and "✓" or "✗"
)
warn(loadMsg)
lblServerMsg:Set(("✅ V13.0 | Delivery=" .. (deliveryRemote and "✓" or "✗")
    .. " Quest=" .. (questRemote and "✓" or "✗")
    .. " CW=" .. (carWashRemote and "✓" or "✗")
    .. " | NAV: RightAlt / ◈ BK NAV"):sub(1, 80))
end -- [V12.4] scope loadMsg

-- ══════════════════════════════════════════════════════════════
-- SECTION 24: BALL KUN V13.0 — NAVIGATION MODULE (SAFE ROUTING)  [V12.4 NEW]
-- ══════════════════════════════════════════════════════════════
-- • แยกจาก Hub: ทั้งโมดูลอยู่ในฟังก์ชันเดียว รันด้วย task.spawn + pcall
--   ถ้า NAV ล้ม Hub (S1–S23) ยังทำงานเหมือนเดิม และไม่เพิ่ม top-level local
-- • แหล่งข้อมูล (ยืนยันจาก GameDumps 2026-11-29 ทั้งหมด):
--   RoadGraph.route/nodes/edges (A* บนถนน = ตัวเดียวกับ GPS ในเกม) · MapPlaces · MapConfig.TELEPORTS
--   DeliveryShared.target/decode/ARRIVE_RADIUS/ARRIVE_HEIGHT/STOP_SPEED/distanceText/timeText
--   CollectionService: JobLocker · WorkStation · TuneKiosk · CareShared.PUMP_TAG · CarWashShared.SITE_TAG
--   Player attrs: DeliveryState · DeliveryJob · DeliveryArrived · DeliveryJobs · DeliveryEarned ·
--                 DeliveryCooldownEnd · Job · WorkTask · WorkSite · Tuning
--   รถ: VehicleSeat.ThrottleFloat/SteerFloat (ช่องทางเดียวกับ TouchPedals/Driver ของเกม) ·
--       Chassis (CFrame.LookVector = หน้ารถ) · attr EngineOn
--   Remotes ที่ Hub มีอยู่แล้ว: Delivery {Start, Accept, Confirm, Cancel, Stop} · Ecu {Get}
--   FarmCheck (RemoteEvent) — ฟัง "Show"/"Hide" อย่างเดียว ไม่ตอบแทนผู้เล่น
-- • ไม่มี Teleport · ไม่สร้าง Remote/Buffer · ไม่ซื้อ/อัปเกรด/ซื้อลูกสูบ · ไม่ตอบ FarmCheck
-- • ไม่พบข้อมูลจุดหมาย → แจ้ง "ไม่พบข้อมูล" (ไม่เดาพิกัด)
-- ══════════════════════════════════════════════════════════════
local function NavigationModule(HUB)
local navOk, navErr = pcall(function()

    -- ═══ 24.1 SERVICES ═══
    local LP      = HUB.LocalPlayer
    local RS      = HUB.RS
    local RunSvc  = HUB.RunService
    local UIS     = HUB.UserInputSvc
    local CS      = HUB.CollectionService
    local PFS     = game:GetService("PathfindingService")
    local HttpSvc = game:GetService("HttpService")

    -- ═══ 24.2 GAME MODULES (ชื่อยืนยันจาก dump) ═══
    local function req(name)
        local inst = RS:FindFirstChild(name) or RS:WaitForChild(name, 6)
        if not inst then return nil end
        local ok, m = pcall(require, inst)
        if ok and type(m) == "table" then return m end
        return nil
    end
    local MOD = {
        RoadGraph      = req("RoadGraph"),
        MapPlaces      = req("MapPlaces"),
        MapConfig      = req("MapConfig"),
        DeliveryShared = req("DeliveryShared"),
        CarWashShared  = req("CarWashShared"),
        CarShared      = req("CarShared"),       -- maxSteer/MAX_STEER (โมเดลเลี้ยวเดียวกับ Driver)
        EcuShared      = HUB.ecuShared,
        CareShared     = HUB.careShared,
        JobShared      = HUB.jobShared,
    }
    local DS = MOD.DeliveryShared
    local M_PER_STUD = (DS and DS.METERS_PER_STUD) or (HUB.STUDS_KM and 1000 / HUB.STUDS_KM) or nil
    local KMH = (MOD.EcuShared and MOD.EcuShared.KMH_PER_STUD) or (M_PER_STUD and M_PER_STUD * 3.6) or nil
    local SPEED_UNIT = KMH and "km/h" or "studs/s"
    KMH = KMH or 1

    -- ═══ 24.3 CONFIG (ค่าตั้งของ NAV เอง — ไม่ใช่ข้อมูลเกม) ═══
    local CFGN = {
        maxKmh      = 60,      -- ความเร็วสูงสุดของ AUTO DRIVE
        autoDrive   = true,    -- false = นำทางอย่างเดียว (ผู้เล่นขับเอง)
        jobCycle    = false,   -- รอบงาน Delivery อัตโนมัติ (ปิดเป็นค่าเริ่ม)
        show3D      = true,    -- เส้นทาง 3 มิติ
        stopCancels = true,    -- STOP ALL ยกเลิกงาน Delivery ในเกมด้วย
        modeIdx     = 1,
        MODES = {              -- โหมดจาก DeliveryClient: mode = "food"/"ride"/"parcel"/"grab"
            { id = nil,      th = "ตามเกม" },
            { id = "food",   th = "อาหาร" },
            { id = "parcel", th = "พัสดุ" },
            { id = "ride",   th = "รับส่งคน" },
            { id = "grab",   th = "Grab" },
        },
        MAX_RETRY  = 4,
        GENERIC_R  = 14,       -- รัศมีถึงเป้าหมายที่ไม่มีค่าจากเกม (studs)
        DRIVE_R_FOOT = 24,     -- เป้าหมายที่ต้องเดินไปกดปุ่ม: ขับไปถึงรัศมีนี้แล้วให้เดินต่อ
        PF_MAX     = 380,      -- เดินเท้า: ระยะที่ใช้ PathfindingService ตรงถึงเป้า
        LEG        = 180,      -- เดินเท้าระยะไกล: ระยะต่อช่วงตามเส้นถนน
        TOGGLE_KEY = Enum.KeyCode.RightAlt,
    }

    -- ═══ 24.4 STATE ═══
    local NAV = {
        token = 0, running = false, mode = "IDLE", status = "พร้อม", sub = "",
        target = nil, route = nil, seg = 1, s = 0, remain = nil, straight = nil, lat = 0,
        retries = 0, speed = 0, walking = false, farmCheck = false, lastWhy = "",
        targets = {}, cat = "job", scanMsg = "", modifiers = nil,
        avoid = {}, blockedEdges = {},
        stats = { jobs = 0, earned = 0 },
        ecu = nil, ecuMsg = "ยังไม่อ่าน", ecuBusy = false, ecuAt = -100,
        log = {}, actBusy = false, startBusy = false,
    }
    local DRV = { on = false, t = 0, s = 0, lastT = nil, lastS = nil, overwrites = 0, userAt = -100 }
    local UI = {}

    -- ═══ 24.5 HELPERS ═══
    local function log(msg)
        local line = os.date("%H:%M:%S") .. "  " .. tostring(msg)
        table.insert(NAV.log, 1, line)
        if #NAV.log > 40 then table.remove(NAV.log) end
        warn("[BK NAV] " .. tostring(msg))
        if UI.refreshLog then pcall(UI.refreshLog) end
    end
    local function xz(v) return Vector2.new(v.X, v.Z) end
    local function hum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
    local function root() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
    local function seat()
        local h = hum()
        local s = h and h.SeatPart
        if s and s:IsA("VehicleSeat") then return s end
        return nil
    end
    -- รถที่นั่งอยู่: model ใต้ SpawnedVehicles (HUB.getMyVehicle จาก V12.2) + Chassis (Driver.start ใช้ชื่อนี้)
    local function vehicle()
        local st = seat()
        if not st then return nil end
        local model = HUB.getMyVehicle()
        if not (model and st:IsDescendantOf(model)) then
            local sv = workspace:FindFirstChild("SpawnedVehicles")
            local p = st.Parent
            model = nil
            while p and p ~= workspace do
                if p.Parent == sv then model = p break end
                p = p.Parent
            end
        end
        local chassis = model and model:FindFirstChild("Chassis")
        if not (chassis and chassis:IsA("BasePart")) then chassis = st end
        return model, chassis, st
    end
    local function myPos()
        local _, chassis = vehicle()
        if chassis then return chassis.Position end
        local r = root()
        return r and r.Position or nil
    end
    local function jobName(id)
        if not id then return "?" end
        local J = MOD.JobShared
        local j = J and J.job and J.job(id)
        return (j and (j.th or j.en)) or tostring(id)
    end
    local function distText(studs)
        if not studs then return "—" end
        if DS and DS.distanceText then
            local ok, s = pcall(DS.distanceText, studs)
            if ok and type(s) == "string" then return s end
        end
        if M_PER_STUD then
            local m = studs * M_PER_STUD
            if m < 950 then return string.format("%d m", math.floor(m + 0.5)) end
            return string.format("%.1f km", m / 1000)
        end
        return string.format("%d studs", math.floor(studs))
    end
    local function timeText(sec)
        if not sec or sec ~= sec or sec == math.huge then return "—" end
        if DS and DS.timeText then
            local ok, s = pcall(DS.timeText, sec)
            if ok and type(s) == "string" then return s end
        end
        local v = math.max(0, math.floor(sec))
        return string.format("%d:%02d", v // 60, v % 60)
    end
    local function money(n) return HUB.fmt and HUB.fmt(n) or tostring(n) end

    -- ═══ 24.6 WORLD VISUALS / RAYCAST ═══
    local VIS = { atts = {}, dest = nil }
    local function visFolder()
        local f = workspace:FindFirstChild("BK_NAV_V1241")
        if not f then
            f = Instance.new("Folder")
            f.Name = "BK_NAV_V1241"
            f.Parent = workspace
        end
        return f
    end
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local function setRayFilter(extra)
        local list = {}
        if LP.Character then table.insert(list, LP.Character) end
        if extra then table.insert(list, extra) end
        local f = workspace:FindFirstChild("BK_NAV_V1241")
        if f then table.insert(list, f) end
        rayParams.FilterDescendantsInstances = list
    end
    -- ความสูงพื้นจริงที่ (x,z): ยิงลงหลายชั้น เลือกพื้นที่เดินได้ (normal.Y > 0.6) ที่ใกล้ระดับอ้างอิงที่สุด
    -- คืน nil ถ้าไม่พบพื้น (ไม่เดาความสูง)
    local function groundY(x, z, nearY)
        setRayFilter(nil)
        local ref = nearY or 0
        local y = ref + 120
        local best, bestD = nil, math.huge
        for _ = 1, 8 do
            local len = y - (ref - 160)
            if len <= 0 then break end
            local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -len, 0), rayParams)
            if not hit then break end
            if hit.Normal.Y > 0.6 then
                local d = math.abs(hit.Position.Y - ref)
                if d < bestD then best, bestD = hit.Position.Y, d end
            end
            y = hit.Position.Y - 0.05
        end
        return best
    end
    local function visClear()
        for _, a in ipairs(VIS.atts) do pcall(function() a:Destroy() end) end
        VIS.atts = {}
    end
    local function attAt(pos)
        local a = Instance.new("Attachment")
        a.Name = "BK_NAV_PT"
        a.Position = pos
        a.Parent = workspace.Terrain
        table.insert(VIS.atts, a)
        return a
    end
    local function beam(a0, a1, w, c0, c1, trans)
        local b = Instance.new("Beam")
        b.Attachment0, b.Attachment1 = a0, a1
        b.Width0, b.Width1 = w, w
        b.FaceCamera = true
        b.LightEmission = 1
        b.LightInfluence = 0
        b.Segments = 1
        b.Color = ColorSequence.new(c0, c1)
        b.Transparency = NumberSequence.new(trans or 0.15)
        b.Parent = a0
        return b
    end

    -- ═══ 24.7 ROUTE MATH ═══
    local function makeRoute(pts, method)
        if type(pts) ~= "table" then return nil end
        local clean = {}
        for _, p in ipairs(pts) do
            local v
            if typeof(p) == "Vector2" then
                v = p
            elseif typeof(p) == "Vector3" then
                v = Vector2.new(p.X, p.Z)
            elseif type(p) == "table" and type(p.X) == "number" and type(p.Z) == "number" then
                v = Vector2.new(p.X, p.Z)
            end
            if v and v.X == v.X and v.Y == v.Y and math.abs(v.X) < 1e7 and math.abs(v.Y) < 1e7 then
                if #clean == 0 or (v - clean[#clean]).Magnitude > 0.5 then
                    table.insert(clean, v)
                end
            end
        end
        if #clean < 2 then return nil end
        local cum = { 0 }
        for i = 2, #clean do
            local segLen = (clean[i] - clean[i - 1]).Magnitude
            if segLen ~= segLen or segLen <= 0 then return nil end
            cum[i] = cum[i - 1] + segLen
        end
        if not cum[#clean] or cum[#clean] <= 1 then return nil end
        return { pts = clean, cum = cum, total = cum[#clean], method = method, at = os.clock() }
    end
    -- ฉายตำแหน่งลงบนเส้นทาง (ค้นหาเฉพาะช่วงใกล้ index เดิม → ความคืบหน้าเดินหน้าเสมอ)
    local function project(route, p, fromIdx)
        local pts = route.pts
        local bi, bt, bd = fromIdx or 1, 0, math.huge
        local lo = math.max(1, (fromIdx or 1) - 1)
        local hi = math.min(#pts - 1, (fromIdx or 1) + 8)
        for i = lo, hi do
            local a, b = pts[i], pts[i + 1]
            local ab = b - a
            local L2 = ab:Dot(ab)
            local t = (L2 > 1e-6) and math.clamp((p - a):Dot(ab) / L2, 0, 1) or 0
            local d = (p - (a + ab * t)).Magnitude
            if d < bd then bi, bt, bd = i, t, d end
        end
        local s = route.cum[bi] + (route.cum[bi + 1] - route.cum[bi]) * bt
        return bi, s, bd
    end
    local function pointAt(route, s)
        local pts, cum = route.pts, route.cum
        if s <= 0 then return pts[1], 1 end
        if s >= route.total then return pts[#pts], #pts - 1 end
        local lo, hi = 1, #pts - 1
        while lo < hi do
            local mid = (lo + hi + 1) // 2
            if cum[mid] <= s then lo = mid else hi = mid - 1 end
        end
        local segL = cum[lo + 1] - cum[lo]
        local t = (segL > 0) and (s - cum[lo]) / segL or 0
        return pts[lo] + (pts[lo + 1] - pts[lo]) * t, lo
    end
    local function turnAt(route, i)
        local pts = route.pts
        if i <= 1 or i >= #pts then return 0, 0 end
        local a = pts[i] - pts[i - 1]
        local b = pts[i + 1] - pts[i]
        if a.Magnitude < 1e-3 or b.Magnitude < 1e-3 then return 0, 0 end
        a, b = a.Unit, b.Unit
        local right = Vector2.new(-a.Y, a.X)
        local ang = math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
        return ang, b:Dot(right)   -- side > 0 = เลี้ยวขวา
    end
    local function maxTurnAhead(route, s, window)
        local mx = 0
        for i = 2, #route.pts - 1 do
            local c = route.cum[i]
            if c > s + window then break end
            if c > s then
                local ang = turnAt(route, i)
                if ang > mx then mx = ang end
            end
        end
        return mx
    end
    -- ── PURE PURSUIT (ฟังก์ชันบริสุทธิ์: ทดสอบนอกเกมได้) ──
    -- มุมล้อ = steer × maxAng (ตาม Driver: steer × min(MaxSteer, maxSteer(v)·MaxSteer/MAX_STEER))
    -- เบรกของเกมแรงคงที่ (CarShared.BRAKE_DECEL) ทุกครั้งที่ throttle < 0 → เบรกเฉพาะเมื่อเร็วเกินชัดเจน นอกนั้นปล่อยไหล
    local function pursuit(route, s, p2, f, vf, remain, arriveR, obst, vmax, wb, maxAng)
        local Ld = math.clamp(10 + 0.55 * math.max(vf, 0), 12, 42)
        local L = pointAt(route, s + Ld)
        local d = L - p2
        local right = Vector2.new(-f.Y, f.X)
        local ang = math.atan2(d:Dot(right), d:Dot(f))
        local kappa = 2 * math.sin(ang) / math.max(d.Magnitude, 1)
        local steer = math.clamp(math.atan(kappa * wb) / math.max(maxAng, 0.02), -1, 1)
        if math.abs(ang) > math.pi / 2 then steer = (ang > 0) and 1 or -1 end -- เป้าอยู่ด้านหลัง → หักสุด
        local turn = maxTurnAhead(route, s, math.max(25, vf * 2.2))
        local vt = vmax * math.clamp(1 - math.max(0, turn - 18) / 110, 0.2, 1)
        vt = math.min(vt, math.sqrt(2 * 12 * math.max(0, remain - arriveR * 0.5)) + 2)
        if math.abs(ang) > 1.2 then vt = math.min(vt, 8) end
        if obst then vt = math.min(vt, math.max(0, (obst - 7) * 0.7)) end
        local thr
        if vt < 0.6 then
            thr = (vf > 1) and -1 or 0
        else
            local e = vt - vf
            if e > 0.5 then thr = math.clamp(e * 0.15, 0.35, 1)
            elseif e < -4 then thr = (vf > 1) and -1 or 0
            else thr = 0 end
        end
        return thr, steer, vt, ang
    end
    local function nextTurn(route, s)
        for i = 2, #route.pts - 1 do
            local c = route.cum[i]
            if c > s then
                local ang, side = turnAt(route, i)
                if ang >= 25 then return (side > 0) and "↱ เลี้ยวขวา" or "↰ เลี้ยวซ้าย", c - s end
            end
        end
        return "⬆ ตรงไปถึงจุดหมาย", route.total - s
    end

    -- ═══ 24.8 ROUTE CALCULATOR ═══
    -- ใช้เฉพาะ RoadGraph.route ที่คืนเส้นทางถนนจริง ห้าม fallback เป็นเส้นตรง
    local function buildRoute(fromV3, goalXZ)
        local RG = MOD.RoadGraph
        if not (RG and type(RG.route) == "function") then
            NAV.status = "ROUTE NOT FOUND — RoadGraph.route ไม่พร้อมใช้งาน"
            return nil
        end
        if typeof(fromV3) ~= "Vector3" or typeof(goalXZ) ~= "Vector2" then
            NAV.status = "ROUTE NOT FOUND — ตำแหน่งต้นทาง/ปลายทางไม่ถูกต้อง"
            return nil
        end
        local ok, pts = pcall(RG.route, fromV3, Vector3.new(goalXZ.X, fromV3.Y, goalXZ.Y))
        if not ok or type(pts) ~= "table" then
            NAV.status = "ROUTE NOT FOUND — RoadGraph คำนวณเส้นทางไม่สำเร็จ"
            return nil
        end
        local route = makeRoute(pts, "ROAD GRAPH")
        if not route then
            NAV.status = "ROUTE NOT FOUND — ผลลัพธ์ RoadGraph ว่าง/ไม่ผ่านการตรวจสอบ"
            return nil
        end
        return route
    end
    -- (ข) เส้นทางสำรองเมื่อถนนถูกขวาง: A* ของ NAV บน RoadGraph.nodes/edges เดียวกัน โดยตัดเส้นที่ติดออก
    local ADJ = nil
    local function rerouteAvoid(fromV3, goalXZ)
        local RG = MOD.RoadGraph
        if not (RG and type(RG.nodes) == "table" and type(RG.edges) == "table") then return nil end
        local nodes, edges = RG.nodes, RG.edges
        if not ADJ then
            ADJ = {}
            for ei, e in ipairs(edges) do
                ADJ[e.a] = ADJ[e.a] or {}
                ADJ[e.b] = ADJ[e.b] or {}
                table.insert(ADJ[e.a], { e.b, e.len, ei })
                table.insert(ADJ[e.b], { e.a, e.len, ei })
            end
        end
        local now = os.clock()
        local function blocked(ei)
            local t = NAV.blockedEdges[ei]
            return t ~= nil and now - t < 120
        end
        local function snap(p)
            local be, bt, bq, bd = nil, 0, nil, math.huge
            for ei, e in ipairs(edges) do
                if not blocked(ei) then
                    local a, b = nodes[e.a], nodes[e.b]
                    local ab = b - a
                    local L2 = ab:Dot(ab)
                    local t = (L2 > 1e-6) and math.clamp((p - a):Dot(ab) / L2, 0, 1) or 0
                    local q = a + ab * t
                    local d = (q - p).Magnitude
                    if d < bd then be, bt, bq, bd = ei, t, q, d end
                end
            end
            return be, bt, bq
        end
        local p0 = xz(fromV3)
        local e0, t0, q0 = snap(p0)
        local e1, t1, q1 = snap(goalXZ)
        if not (e0 and e1) then return nil end
        if e0 == e1 then
            local directOnRoad = makeRoute({ p0, q0, q1, goalXZ }, "ROAD GRAPH REROUTE")
            return directOnRoad
        end
        local E0, E1 = edges[e0], edges[e1]
        local goalCost = { [E1.a] = E1.len * t1, [E1.b] = E1.len * (1 - t1) }
        local g, prev, heap = {}, {}, {}
        local function push(item)
            table.insert(heap, item)
            local i = #heap
            while i > 1 do
                local pi = i // 2
                if heap[pi][1] <= heap[i][1] then break end
                heap[pi], heap[i] = heap[i], heap[pi]
                i = pi
            end
        end
        local function pop()
            local top = heap[1]
            local last = table.remove(heap)
            if #heap > 0 then
                heap[1] = last
                local i = 1
                while true do
                    local l, r, m = i * 2, i * 2 + 1, i
                    if heap[l] and heap[l][1] < heap[m][1] then m = l end
                    if heap[r] and heap[r][1] < heap[m][1] then m = r end
                    if m == i then break end
                    heap[m], heap[i] = heap[i], heap[m]
                    i = m
                end
            end
            return top
        end
        for _, st in ipairs({ { E0.a, E0.len * t0 }, { E0.b, E0.len * (1 - t0) } }) do
            if not g[st[1]] or st[2] < g[st[1]] then
                g[st[1]] = st[2]
                prev[st[1]] = 0
                push({ st[2] + (nodes[st[1]] - q1).Magnitude, st[1] })
            end
        end
        local bestTotal, bestNode = math.huge, nil
        local guard = 0
        while #heap > 0 and guard < 200000 do
            guard += 1
            local it = pop()
            local n = it[2]
            local gn = g[n]
            if gn and it[1] - (nodes[n] - q1).Magnitude <= gn + 1e-6 then
                if it[1] >= bestTotal then break end
                if goalCost[n] and gn + goalCost[n] < bestTotal then bestTotal, bestNode = gn + goalCost[n], n end
                for _, nb in ipairs(ADJ[n] or {}) do
                    if not blocked(nb[3]) then
                        local ng = gn + nb[2]
                        if not g[nb[1]] or ng < g[nb[1]] then
                            g[nb[1]] = ng
                            prev[nb[1]] = n
                            push({ ng + (nodes[nb[1]] - q1).Magnitude, nb[1] })
                        end
                    end
                end
            end
        end
        if not bestNode then return nil end
        local chain = {}
        local cur = bestNode
        while cur and cur ~= 0 do
            table.insert(chain, 1, nodes[cur])
            cur = prev[cur]
        end
        local pts = { p0, q0 }
        for _, v in ipairs(chain) do table.insert(pts, v) end
        table.insert(pts, q1)
        table.insert(pts, goalXZ)
        return makeRoute(pts, "REROUTE (เลี่ยงถนนที่ติด)")
    end
    local function markBlockedEdge(pos)
        local RG = MOD.RoadGraph
        if not (RG and type(RG.nodes) == "table" and type(RG.edges) == "table") then return end
        local p = xz(pos)
        local be, bd = nil, math.huge
        for ei, e in ipairs(RG.edges) do
            local a, b = RG.nodes[e.a], RG.nodes[e.b]
            local ab = b - a
            local L2 = ab:Dot(ab)
            local t = (L2 > 1e-6) and math.clamp((p - a):Dot(ab) / L2, 0, 1) or 0
            local d = (p - (a + ab * t)).Magnitude
            if d < bd then be, bd = ei, d end
        end
        if be and bd < 80 then NAV.blockedEdges[be] = os.clock() end
    end

    -- ═══ 24.9 TARGET SCANNER (อ่านจากแมพ/เกมจริงเท่านั้น) ═══
    local function promptPos(pp)
        local p = pp and pp.Parent
        if not p then return nil end
        if p:IsA("BasePart") then return p.Position end
        if p:IsA("Attachment") then return p.WorldPosition end
        if p:IsA("Model") then return p:GetPivot().Position end
        return nil
    end
    local function instPos(inst)
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Model") then return inst:GetPivot().Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("ProximityPrompt") then return promptPos(inst) end
        return nil
    end
    local function deliveryState()
        if not DS then return "Off", nil end
        local st = LP:GetAttribute("DeliveryState") or "Off"
        local job = DS.decode and DS.decode(LP:GetAttribute("DeliveryJob")) or nil
        return st, job
    end
    local function deliveryTarget()
        local st, job = deliveryState()
        if not ((st == "ToShop" or st == "ToHome") and type(job) == "table") then return nil end
        local okT, pos = pcall(DS.target, st, job)
        if not okT or typeof(pos) ~= "Vector3" then return nil end
        local nm
        if st == "ToShop" then
            if job.kind == "ride" then nm = "🧍 รับผู้โดยสาร " .. tostring(job.customer or "")
            else nm = "📦 รับที่ " .. tostring((type(job.shop) == "table" and job.shop.name) or "ร้าน") end
        else
            local h = type(job.home) == "table" and job.home or {}
            nm = "🏠 ส่งที่ " .. tostring(h.name or h.area or job.customer or "ลูกค้า")
        end
        return { key = "dlv:" .. st, name = nm, cat = "job", src = "DeliveryJob (attr)", pos = pos, xz = xz(pos),
                 yKnown = true, radius = DS.ARRIVE_RADIUS, kind = "delivery", state = st }
    end
    local function workTarget()
        local job = LP:GetAttribute("Job")
        if type(job) ~= "string" or job == "" then return nil, nil end
        local J = MOD.JobShared
        if J and type(J.TASKS) == "table" and J.TASKS[job] == nil then return nil, nil end -- งานนี้ไม่มีสถานี (WorkClient: TASKS[job])
        local okJ, task0 = pcall(HttpSvc.JSONDecode, HttpSvc, LP:GetAttribute("WorkTask") or "")
        local wtask = (okJ and type(task0) == "table") and task0 or nil
        local station = (wtask and wtask.station) or "Board"
        local site = LP:GetAttribute("WorkSite")
        local r = root()
        local ref = (typeof(site) == "Vector3" and site) or (r and r.Position)
        local best, bd = nil, math.huge
        for _, inst in ipairs(CS:GetTagged("WorkStation")) do
            if inst:IsA("BasePart") and inst:IsDescendantOf(workspace)
               and inst:GetAttribute("Job") == job and inst:GetAttribute("StationId") == station then
                local d = ref and (inst.Position - ref).Magnitude or 0
                if d < bd then best, bd = inst, d end
            end
        end
        if not best then
            return nil, string.format("ไม่พบสถานี '%s' ของงาน %s ในพื้นที่ที่โหลดอยู่", tostring(station), jobName(job))
        end
        local pp = best:FindFirstChild("WorkPrompt")
        local rad = (pp and pp:IsA("ProximityPrompt")) and pp.MaxActivationDistance or 8
        return { key = "work:" .. tostring(station), name = "🛠 " .. jobName(job) .. " · " .. (station == "Board" and "บอร์ดรับงาน" or tostring(station)),
                 cat = "job", src = "TAG:WorkStation", pos = best.Position, xz = xz(best.Position), yKnown = true,
                 radius = rad, approachPart = best, footOnly = true, kind = "work" }, nil
    end
    local function scanTargets()
        local list, notes = {}, {}
        local function add(t)
            if not t.xz and t.pos then t.xz = xz(t.pos) end
            if not t.xz then return end
            for _, o in ipairs(list) do
                if o.cat == t.cat and (o.xz - t.xz).Magnitude < 60 then return end -- ซ้ำ: เก็บแหล่งที่ละเอียดกว่า (เพิ่มก่อน)
            end
            table.insert(list, t)
        end
        -- 🎯 งานปัจจุบัน
        local dt = deliveryTarget()
        if dt then add(dt) end
        local wt, wmsg = workTarget()
        if wt then add(wt) elseif wmsg and not dt then table.insert(notes, wmsg) end
        -- 🔑 จุดรับงาน: tag JobLocker (attr Job, child LockerPrompt — WorkClient)
        for _, inst in ipairs(CS:GetTagged("JobLocker")) do
            if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
                local pp = inst:FindFirstChild("LockerPrompt")
                add({ key = "lock:" .. inst:GetFullName(), name = "🔑 ล็อกเกอร์ " .. jobName(inst:GetAttribute("Job")),
                      cat = "locker", src = "TAG:JobLocker", pos = inst.Position, yKnown = true,
                      radius = (pp and pp:IsA("ProximityPrompt")) and pp.MaxActivationDistance or 8,
                      approachPart = inst, footOnly = true })
            end
        end
        -- 🔧 ร้านจูน: tag TuneKiosk (ติดที่ ProximityPrompt — TuneShopClient)
        local mapF = workspace:FindFirstChild("Map")
        local tuneF = mapF and mapF:FindFirstChild("TuneShops")
        for _, pp in ipairs(CS:GetTagged("TuneKiosk")) do
            if pp:IsA("ProximityPrompt") and pp:IsDescendantOf(workspace) then
                local pos = promptPos(pp)
                if pos then
                    local label = "Kiosk"
                    if tuneF then
                        local a = pp
                        while a and a.Parent and a.Parent ~= tuneF do a = a.Parent end
                        if a and a.Parent == tuneF then label = a.Name end
                    end
                    add({ key = "kiosk:" .. pp:GetFullName(), name = "🔧 TuneKiosk · " .. label, cat = "tune",
                          src = "TAG:TuneKiosk", pos = pos, yKnown = true, radius = pp.MaxActivationDistance,
                          approachPart = pp.Parent:IsA("BasePart") and pp.Parent or nil, footOnly = true })
                end
            end
        end
        -- ⛽ ปั๊ม: tag CareShared.PUMP_TAG · 💧 ล้างรถ: tag CarWashShared.SITE_TAG
        local pumpTag = MOD.CareShared and MOD.CareShared.PUMP_TAG
        if pumpTag then
            for _, inst in ipairs(CS:GetTagged(pumpTag)) do
                if inst:IsDescendantOf(workspace) then
                    local pos = instPos(inst)
                    if pos then
                        add({ key = "pump:" .. inst:GetFullName(), name = "⛽ ปั๊มน้ำมัน (tag)", cat = "service", src = "TAG:" .. pumpTag,
                              pos = pos, yKnown = true, radius = MOD.CareShared.PUMP_REACH or CFGN.GENERIC_R })
                    end
                end
            end
        end
        local washTag = MOD.CarWashShared and MOD.CarWashShared.SITE_TAG
        if washTag then
            for _, inst in ipairs(CS:GetTagged(washTag)) do
                if inst:IsDescendantOf(workspace) then
                    local pos = instPos(inst)
                    if pos then
                        add({ key = "wash:" .. inst:GetFullName(), name = "💧 ล้างรถ (tag)", cat = "service", src = "TAG:" .. washTag,
                              pos = pos, yKnown = true, radius = CFGN.GENERIC_R })
                    end
                end
            end
        end
        -- MapConfig.TELEPORTS: ใช้ "ตำแหน่ง" foot/car เป็นจุดหมายเท่านั้น (ไม่ Teleport)
        local cfg = MOD.MapConfig
        if cfg and type(cfg.TELEPORTS) == "table" then
            for _, tp in ipairs(cfg.TELEPORTS) do
                local foot = (typeof(tp.foot) == "CFrame") and tp.foot.Position or nil
                local car = (typeof(tp.car) == "CFrame") and tp.car.Position or nil
                if foot or car then
                    local cat, icon = "all", "📍"
                    if tp.group == "Tuning Shops" then cat, icon = "tune", "🔧"
                    elseif tp.group == "Gas Station" then cat, icon = "service", "⛽" end
                    add({ key = "cfg:" .. tostring(tp.id), name = icon .. " " .. tostring(tp.th or tp.id), cat = cat,
                          src = "MapConfig." .. tostring(tp.id), pos = foot or car, carPos = car, yKnown = true, radius = CFGN.GENERIC_R })
                end
            end
        end
        -- MapPlaces: มีแค่ x,z → ความสูงอ่านจาก raycast ตอนต้องใช้ (ถ้าไม่พบพื้น = แจ้งไม่พบข้อมูล)
        local places = MOD.MapPlaces
        if type(places) == "table" then
            for i, p in ipairs(places) do
                if type(p) == "table" and type(p.x) == "number" and type(p.z) == "number" then
                    local cat = "all"
                    if p.go == "work" then cat = "locker"
                    elseif p.icon == "🔧" or p.icon == "🔊" then cat = "tune"
                    elseif p.go == "gas" or p.icon == "💧" then cat = "service" end
                    add({ key = "mp:" .. i, name = tostring(p.icon or "📍") .. " " .. tostring(p.th or ("จุด " .. i)), cat = cat,
                          src = "MapPlaces[" .. i .. "]", xz = Vector2.new(p.x, p.z), yKnown = false, radius = CFGN.GENERIC_R })
                end
            end
        end
        local here = myPos()
        for _, t in ipairs(list) do t.dist = here and (t.xz - xz(here)).Magnitude or nil end
        table.sort(list, function(a, b) return (a.dist or math.huge) < (b.dist or math.huge) end)
        NAV.targets = list
        NAV.scanMsg = (#notes > 0) and table.concat(notes, " · ") or ""
        return list
    end
    local function targetsIn(cat)
        local out = {}
        for _, t in ipairs(NAV.targets) do
            if cat == "all" or t.cat == cat then table.insert(out, t) end
        end
        return out
    end

    -- ═══ 24.10 VEHICLE INPUT (VehicleSeat.ThrottleFloat/SteerFloat เหมือน TouchPedals ของเกม) ═══
    local function writeSeat()
        if not DRV.on then return end
        local st = seat()
        if not st then return end
        if DRV.lastT ~= nil and (math.abs(st.ThrottleFloat - DRV.lastT) > 0.01 or math.abs(st.SteerFloat - DRV.lastS) > 0.01) then
            DRV.overwrites += 1
            if st.ThrottleFloat ~= 0 or st.SteerFloat ~= 0 then DRV.userAt = os.clock() end -- อินพุตจริงจากผู้เล่น
        end
        st.ThrottleFloat = DRV.t
        st.SteerFloat = DRV.s
        DRV.lastT, DRV.lastS = DRV.t, DRV.s
    end
    RunSvc.Stepped:Connect(writeSeat)
    RunSvc.Heartbeat:Connect(writeSeat)
    local function cmd(t, s) DRV.t = math.clamp(t, -1, 1) DRV.s = math.clamp(s, -1, 1) end
    -- เปิด/ปิดการเขียนอินพุต: ตอนปิดเขียน 0 ครั้งเดียวแล้วเลิกเขียน (ไม่แย่งผู้เล่น)
    local function setDriving(on)
        if on and not DRV.on then
            DRV.on = true
            DRV.t, DRV.s, DRV.lastT, DRV.lastS = 0, 0, nil, nil
        elseif not on and DRV.on then
            DRV.on = false
            local st = seat()
            if st then st.ThrottleFloat = 0 st.SteerFloat = 0 end
            DRV.t, DRV.s, DRV.lastT, DRV.lastS = 0, 0, nil, nil
        end
    end
    local function release()
        setDriving(false)
        if NAV.walking then
            local h, r = hum(), root()
            if h and r then h:MoveTo(r.Position) end
            NAV.walking = false
        end
    end
    local function userKeysDown()
        for _, k in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
                             Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right }) do
            if UIS:IsKeyDown(k) then return true end
        end
        return false
    end

    -- ═══ 24.11 PATHFINDING (เดินเท้า) + PathfindingModifier ═══
    -- แมพไม่มี PathfindingModifier (dump = 0) → NAV ใช้ Costs: Water = math.huge (ไม่เดินลุยน้ำ)
    -- และสร้าง PathfindingModifier แบบ local ป้าย "BK_AVOID" ที่จุดที่เคยติด เพื่อให้คำนวณเส้นทางใหม่อ้อมจุดนั้น
    local function costTable()
        local c = { Water = math.huge, BK_AVOID = 60 }
        if NAV.modifiers then
            for label in pairs(NAV.modifiers) do if c[label] == nil then c[label] = 1 end end
        end
        return c
    end
    local function clearAvoid(all)
        local keep = {}
        for _, a in ipairs(NAV.avoid) do
            if all or os.clock() - a.t > 90 then pcall(function() a.part:Destroy() end) else table.insert(keep, a) end
        end
        NAV.avoid = keep
    end
    local function addAvoid(pos)
        clearAvoid(false)
        local p = Instance.new("Part")
        p.Name = "BK_AVOID"
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.Transparency = 1
        p.Size = Vector3.new(9, 9, 9)
        p.CFrame = CFrame.new(pos)
        local m = Instance.new("PathfindingModifier")
        m.Label = "BK_AVOID"
        m.Parent = p
        p.Parent = visFolder()
        table.insert(NAV.avoid, { part = p, t = os.clock() })
    end
    local function computePF(fromV3, toV3)
        local path = PFS:CreatePath({
            AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = false,
            WaypointSpacing = 4, Costs = costTable(),
        })
        local ok, err = pcall(function() path:ComputeAsync(fromV3, toV3) end)
        if not ok then return nil, "ComputeAsync error: " .. tostring(err) end
        if path.Status ~= Enum.PathStatus.Success then return nil, "PathStatus." .. path.Status.Name end
        return path, nil
    end
    -- จุดยืนกดปุ่ม: ถอยออกจากชิ้นงาน (ตู้/คีออสก์) มาทางผู้เล่น แต่ยังอยู่ในระยะกดของ ProximityPrompt
    local function approachPoint(t, goal, fromPos)
        local part = t.approachPart
        if not (part and part:IsA("BasePart") and fromPos) then return goal end
        local d = xz(fromPos) - xz(part.Position)
        if d.Magnitude < 1e-3 then return goal end
        local ext = math.max(part.Size.X, part.Size.Z) * 0.5
        local off = math.min(ext + 2.5, math.max(2, (t.radius or 8) - 1.5))
        local p2 = xz(part.Position) + d.Unit * off
        local gy = groundY(p2.X, p2.Y, part.Position.Y)
        if not gy then return goal end
        return Vector3.new(p2.X, gy + 3, p2.Y)
    end
    -- รอเดินถึง waypoint · ถ้าผู้เล่นดันจอยสติ๊ก/กดปุ่มเดินสวนทิศ (> 0.6 วิ) = ผู้เล่นคุมเอง
    local function waitMoveTo(h, wpPos, tmax, token)
        local done, res = false, false
        local c = h.MoveToFinished:Connect(function(r) done, res = true, r end)
        local t0, againstT = os.clock(), 0
        while not done and os.clock() - t0 < tmax do
            if NAV.token ~= token or userKeysDown() then break end
            local dt = task.wait(0.05)
            local r = root()
            local md = h.MoveDirection
            if r and md.Magnitude > 0.5 then
                local want = xz(wpPos) - xz(r.Position)
                if want.Magnitude > 1 and Vector2.new(md.X, md.Z).Unit:Dot(want.Unit) < 0.2 then againstT += dt else againstT = 0 end
                if againstT > 0.6 then NAV.userWalk = true break end
            end
        end
        c:Disconnect()
        return done and res
    end
    local function walkLeg(goal, token)
        local tries = 0
        while NAV.token == token do
            local h, r = hum(), root()
            if not (h and r) then return false, "ไม่พบตัวละคร" end
            if h.Sit then return false, "นั่งอยู่ (ไม่ใช่ VehicleSeat) — ลุกก่อน" end
            local path, err = computePF(r.Position, goal)
            if not path then
                tries += 1
                if tries > 2 then return false, "คำนวณเส้นทางเดินไม่ได้: " .. tostring(err) end
                addAvoid(r.Position + r.CFrame.LookVector * 4)
                task.wait(0.4)
            else
                NAV.method = "PATHFINDING"
                local wps = path:GetWaypoints()
                local blockedAt = nil
                local bc = path.Blocked:Connect(function(i) blockedAt = i end)
                local okLeg, why = true, nil
                NAV.walking = true
                NAV.userWalk = false
                for i = 2, #wps do
                    if NAV.token ~= token then okLeg, why = false, "STOP" break end
                    if userKeysDown() then okLeg, why = false, "USER" break end
                    if NAV.farmCheck then okLeg, why = false, "FARMCHECK" break end
                    if blockedAt and blockedAt >= i then okLeg, why = false, "BLOCKED" break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then h.Jump = true end
                    h:MoveTo(wp.Position)
                    local rr = root()
                    local dd = rr and (rr.Position - wp.Position).Magnitude or 6
                    if not waitMoveTo(h, wp.Position, dd / math.max(h.WalkSpeed, 4) * 1.8 + 1.2, token) then
                        if NAV.token ~= token then why = "STOP"
                        elseif userKeysDown() or NAV.userWalk then why = "USER"
                        else why = "STUCK" end
                        okLeg = false
                        break
                    end
                end
                bc:Disconnect()
                if NAV.token == token then NAV.walking = false end
                if okLeg then return true, nil end
                if why == "STOP" or why == "USER" or why == "FARMCHECK" then return false, why end
                tries += 1
                if tries > CFGN.MAX_RETRY then return false, "เดินไม่ผ่าน (" .. why .. ") เกิน " .. CFGN.MAX_RETRY .. " ครั้ง" end
                local rp = root()
                if rp then addAvoid(rp.Position + rp.CFrame.LookVector * 3) end
                log(string.format("เดินติด (%s) — วาง BK_AVOID แล้วคำนวณใหม่ %d/%d", why, tries, CFGN.MAX_RETRY))
            end
        end
        return false, "STOP"
    end

    -- ═══ 24.12 ROUTE DISPLAY (Beam neon บนเส้นทางจริง) ═══
    local TH = {
        BG = Color3.fromRGB(6, 8, 16), BG2 = Color3.fromRGB(12, 16, 34), CARD = Color3.fromRGB(14, 18, 38),
        CYAN = Color3.fromRGB(0, 240, 255), MAG = Color3.fromRGB(255, 43, 214), LIME = Color3.fromRGB(57, 255, 136),
        AMBER = Color3.fromRGB(255, 176, 32), RED = Color3.fromRGB(255, 51, 85), TEXT = Color3.fromRGB(255, 255, 255),
        SUB = Color3.fromRGB(205, 225, 245),
        FONT = Enum.Font.GothamMedium, BOLD = Enum.Font.GothamBold, MONO = Enum.Font.Code,
    }
    local function drawRoute()
        visClear()
        local route, t = NAV.route, NAV.target
        if not (CFGN.show3D and route and t) then return end
        local here = myPos()
        local refY = here and here.Y or 0
        local s0 = NAV.s or 0
        local pts = {}
        local p0 = pointAt(route, s0)
        table.insert(pts, p0)
        for i = 2, #route.pts do
            if route.cum[i] > s0 then
                table.insert(pts, route.pts[i])
                if #pts >= 70 or route.cum[i] - s0 > 3000 then break end
            end
        end
        setRayFilter(nil)
        local prev = nil
        for i, p in ipairs(pts) do
            local hit = workspace:Raycast(Vector3.new(p.X, refY + 40, p.Y), Vector3.new(0, -140, 0), rayParams)
            local y = (hit and hit.Normal.Y > 0.6) and hit.Position.Y or refY
            local a = attAt(Vector3.new(p.X, y + 1.4, p.Y))
            if prev then
                local k = i / #pts
                beam(prev, a, 1.6, TH.CYAN:Lerp(TH.MAG, k * 0.6), TH.CYAN:Lerp(TH.MAG, math.min(1, k * 0.6 + 0.1)), 0.12)
            end
            prev = a
        end
        local gpos = t.pos or Vector3.new(t.xz.X, refY, t.xz.Y)
        local base = attAt(gpos + Vector3.new(0, 0.5, 0))
        local top = attAt(gpos + Vector3.new(0, 70, 0))
        beam(base, top, 3.5, TH.MAG, TH.CYAN, 0.25)
        local bb = Instance.new("BillboardGui")
        bb.Name = "BK_NAV_DEST"
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(220, 46)
        bb.StudsOffset = Vector3.new(0, 6, 0)
        bb.LightInfluence = 0
        bb.Parent = base
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.BackgroundColor3 = TH.BG
        lbl.BackgroundTransparency = 0.25
        lbl.TextColor3 = TH.TEXT
        lbl.Font = TH.BOLD
        lbl.TextScaled = true
        lbl.Text = "◈ " .. t.name
        lbl.Parent = bb
        local st = Instance.new("UIStroke")
        st.Color = TH.CYAN
        st.Thickness = 1.5
        st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        st.Parent = lbl
        VIS.destLabel = lbl
    end
    local function setRoute(route)
        NAV.route = route
        NAV.seg, NAV.s = 1, 0
        NAV.method = route and route.method or "ROUTE NOT FOUND"
        if not route then
            NAV.remain = nil
            NAV.status = "ROUTE NOT FOUND"
        else
            NAV.remain = route.total
        end
        drawRoute()
    end

    -- ═══ 24.13 OBSTACLE RAY (รถ) ═══
    local function rayAhead(chassis, f, vf, model)
        setRayFilter(model)
        local origin = chassis.Position + Vector3.new(0, 1.2, 0)
        local len = 8 + math.max(0, vf) * 0.9
        local hit = workspace:Raycast(origin, Vector3.new(f.X, 0, f.Y) * len, rayParams)
        if hit and hit.Normal.Y < 0.55 then return (hit.Position - origin).Magnitude end
        return nil
    end

    -- ═══ 24.14 ARRIVAL VERIFY (ตรวจตำแหน่งก่อนทำขั้นต่อไป) ═══
    local function verifyArrival(t, token, driving)
        NAV.mode = "VERIFY"
        task.wait(0.4)
        local pos = myPos()
        if not pos then return false, "POS", "ไม่พบตำแหน่งผู้เล่น" end
        local goal = (driving and t.carPos) and xz(t.carPos) or t.xz
        local rad = (driving and t.footOnly) and math.max(t.radius or 8, CFGN.DRIVE_R_FOOT) or (t.radius or CFGN.GENERIC_R)
        local dxz = (xz(pos) - goal).Magnitude
        local okY = true
        if t.kind == "delivery" and t.pos and DS and DS.ARRIVE_HEIGHT then
            okY = math.abs(pos.Y - t.pos.Y) <= DS.ARRIVE_HEIGHT
        end
        if dxz > rad or not okY then
            return false, "POS", string.format("ยังไม่ถึง: ห่าง %.1f studs (รัศมี %.0f)%s", dxz, rad, okY and "" or " · ระดับความสูงไม่ตรง")
        end
        if t.kind == "delivery" then
            local t0 = os.clock()
            while os.clock() - t0 < 8 and NAV.token == token do
                if LP:GetAttribute("DeliveryArrived") == true then
                    return true, "OK", string.format("เซิร์ฟเวอร์ยืนยันถึงจุด (DeliveryArrived) · ห่าง %.1f studs", dxz)
                end
                task.wait(0.2)
            end
            return false, "SERVER", "ตำแหน่งผ่าน แต่เซิร์ฟเวอร์ยังไม่ยืนยัน (DeliveryArrived ≠ true)"
        end
        if driving and t.footOnly then
            return true, "OK", string.format("ถึงบริเวณแล้ว (ห่าง %.1f studs) — ลงจากรถแล้วกด START เพื่อเดินไปที่จุดกดปุ่ม", dxz)
        end
        return true, "OK", string.format("ถึงจุดหมาย — ตรวจตำแหน่งผ่าน (ห่าง %.1f studs)", dxz)
    end

    -- ═══ 24.15 DRIVE (Pure Pursuit บนเส้นทางถนน) ═══
    local function driveNav(t, token, radiusScale)
        local model, chassis = vehicle()
        if not chassis then return false, "NOSEAT" end
        local goalXZ = t.carPos and xz(t.carPos) or t.xz
        local initialRoute = buildRoute(chassis.Position, goalXZ)
        setRoute(initialRoute)
        if not initialRoute then
            release()
            return false, "ROUTE NOT FOUND"
        end
        log(string.format("เส้นทาง %s · %s · %d จุด", distText(initialRoute.total), initialRoute.method, #initialRoute.pts))
        local baseR = t.footOnly and math.max(t.radius or 8, CFGN.DRIVE_R_FOOT) or (t.radius or CFGN.GENERIC_R)
        local arriveR = math.max(4, baseR * (radiusScale or 0.7))
        local function mine() return NAV.token == token end
        local function releaseMine() if mine() then release() end end
        DRV.overwrites = 0
        local stuckT, blockT, offT, lastSteer, redrawAt = 0, 0, 0, 0, os.clock()
        local obstSeen, noMove = false, 0
        local startAt = os.clock()
        while mine() do
            local dt = task.wait(0.05)
            if not mine() then break end
            model, chassis = vehicle()
            if not chassis then releaseMine() return false, "ออกจากรถแล้ว — หยุดขับอัตโนมัติ" end
            if NAV.farmCheck then releaseMine() return false, "FARMCHECK" end
            if t.kind == "delivery" and deliveryState() ~= t.state then releaseMine() return false, "JOBCHANGED" end
            if DRV.on and os.clock() - DRV.userAt < 0.5 then releaseMine() return false, "USER" end
            setDriving(CFGN.autoDrive)
            local pos = chassis.Position
            local p2 = xz(pos)
            local f3 = chassis.CFrame.LookVector
            local f = Vector2.new(f3.X, f3.Z)
            f = (f.Magnitude > 1e-3) and f.Unit or Vector2.new(0, -1)
            local v3 = chassis.AssemblyLinearVelocity
            local vf = Vector2.new(v3.X, v3.Z):Dot(f)
            NAV.speed = Vector2.new(v3.X, v3.Z).Magnitude
            local route = NAV.route
            local seg, s, lat = project(route, p2, NAV.seg)
            NAV.seg, NAV.s, NAV.lat = seg, s, lat
            NAV.remain = math.max(0, route.total - s)
            local dGoal = (goalXZ - p2).Magnitude
            NAV.straight = dGoal
            if os.clock() - redrawAt > 2.5 then redrawAt = os.clock() drawRoute() end
            local engineOn = (not model) or model:GetAttribute("EngineOn") == true
            if LP:GetAttribute("Tuning") then
                cmd(0, 0) NAV.sub = "อยู่ในโหมดจูน (Tuning) — รอ"
            elseif chassis.Anchored then
                cmd(0, 0) NAV.sub = "รถถูกล็อก (Anchored) — รอ"
            elseif DRV.on and not engineOn then
                cmd(0, 0) NAV.sub = "เครื่องยนต์ดับ — กด R เพื่อสตาร์ท (NAV ไม่สตาร์ทให้)"
            elseif dGoal <= arriveR then
                NAV.mode = "ARRIVING"
                NAV.sub = "ชะลอ/หยุดเพื่อตรวจตำแหน่ง"
                if math.abs(vf) > 1.2 then
                    cmd(vf > 0 and -1 or 1, 0)
                else
                    cmd(0, 0)
                    releaseMine()
                    local ok, code, msg = verifyArrival(t, token, true)
                    if ok then return true, msg end
                    return false, code .. ": " .. msg
                end
            else
                NAV.mode = DRV.on and "DRIVE" or "GUIDE"
                NAV.sub = DRV.on and "" or "โหมดนำทาง — ผู้เล่นขับเอง"
                if lat > 45 then offT += dt else offT = 0 end
                if offT > 1.5 then
                    offT = 0
                    local recalculated = buildRoute(pos, goalXZ)
                    setRoute(recalculated)
                    if not recalculated then
                        releaseMine()
                        return false, "ROUTE NOT FOUND — Recalculate Route ไม่สำเร็จ"
                    end
                    log("ออกนอกเส้นทาง — คำนวณเส้นทางใหม่จากตำแหน่งจริง")
                else
                    -- Pure Pursuit บนเส้นทางถนน (SteerFloat +1 = เลี้ยวขวา — ยืนยันจาก Driver: heading -= yawRate)
                    local obst = rayAhead(chassis, f, vf, model)
                    if obst then
                        obstSeen = true
                        if math.abs(vf) < 1.5 then blockT += dt end
                    else
                        blockT = math.max(0, blockT - dt)
                    end
                    local CSH = MOD.CarShared
                    local MS = (model and model:GetAttribute("MaxSteer")) or (CSH and CSH.MAX_STEER) or 0.59
                    local maxAng = (CSH and CSH.maxSteer and CSH.MAX_STEER) and math.min(MS, CSH.maxSteer(vf) * MS / CSH.MAX_STEER) or MS
                    local wb = (model and model:GetAttribute("Wheelbase")) or 10   -- Driver: GetAttribute("Wheelbase") or 10
                    local thr, steer = pursuit(route, s, p2, f, vf, NAV.remain, arriveR, obst, CFGN.maxKmh / KMH, wb, maxAng)
                    cmd(thr, steer)
                    lastSteer = steer
                    if DRV.on and engineOn and thr > 0.3 and math.abs(vf) < 1.2 then stuckT += dt else stuckT = math.max(0, stuckT - dt * 2) end
                    if DRV.on and os.clock() - startAt > 1.5 and (stuckT > 2.6 or blockT > 5) then
                        NAV.retries += 1
                        if NAV.retries > CFGN.MAX_RETRY then releaseMine() return false, "ติดสิ่งกีดขวางเกิน " .. CFGN.MAX_RETRY .. " ครั้ง" end
                        log(string.format("ติด/ถูกขวาง — ถอยแล้วคำนวณเส้นทางใหม่ (%d/%d)", NAV.retries, CFGN.MAX_RETRY))
                        NAV.mode = "RECOVER"
                        local moved, t0 = false, os.clock()
                        while os.clock() - t0 < 1.3 and mine() do
                            cmd(-1, -lastSteer)
                            task.wait(0.05)
                            local _, ch2 = vehicle()
                            if ch2 and ch2.AssemblyLinearVelocity.Magnitude > 1.2 then moved = true end
                        end
                        cmd(0, 0)
                        if not mine() then break end
                        -- เดินหน้าไม่ไป + ถอยไม่ไป + ไม่มีสิ่งกีดขวางที่ตรวจเจอ 2 รอบติด = อินพุตไม่ถึงรถ
                        if not moved and not obstSeen then
                            noMove += 1
                            if noMove >= 2 then
                                releaseMine()
                                CFGN.autoDrive = false
                                if UI.syncToggles then pcall(UI.syncToggles) end
                                log(string.format("รถไม่ตอบสนองทั้งเดินหน้า/ถอย (overwrites=%d) — อาจติดแน่น หรืออินพุตถูกเขียนทับ (ปุ่มแตะของเกมบนมือถือ) → ปิด AUTO DRIVE", DRV.overwrites))
                                return false, "INPUT CONFLICT: รถไม่ตอบสนองต่ออินพุตของ NAV — เหลือโหมดนำทาง"
                            end
                        else
                            noMove = 0
                        end
                        markBlockedEdge(chassis.Position)
                        local alt = rerouteAvoid(chassis.Position, goalXZ)
                        local nextRoute = alt or buildRoute(chassis.Position, goalXZ)
                        setRoute(nextRoute)
                        if not nextRoute then
                            releaseMine()
                            return false, "ROUTE NOT FOUND — Recalculate Route ไม่สำเร็จ"
                        end
                        log("เส้นทางใหม่: " .. nextRoute.method .. " · " .. distText(nextRoute.total))
                        stuckT, blockT, obstSeen = 0, 0, false
                    end
                end
            end
        end
        return false, "STOP"
    end

    -- ═══ 24.16 WALK (PathfindingService + เส้นถนนเป็นช่วงๆ) ═══
    local function walkNav(t, token)
        local r = root()
        if not r then return false, "ไม่พบตัวละคร" end
        local goal = t.yKnown and t.pos or nil
        if not goal then
            local gy = groundY(t.xz.X, t.xz.Y, r.Position.Y)
            if not gy then return false, "ไม่พบข้อมูลความสูงพื้นที่ปลายทาง (พื้นที่อาจยังไม่โหลด) — ไม่เดาพิกัด" end
            goal = Vector3.new(t.xz.X, gy + 3, t.xz.Y)
        end
        goal = approachPoint(t, goal, r.Position)
        local initialRoute = buildRoute(r.Position, xz(goal))
        setRoute(initialRoute)
        NAV.mode = "WALK"
        if not initialRoute and (xz(goal) - xz(r.Position)).Magnitude > CFGN.PF_MAX then
            return false, "ROUTE NOT FOUND — ไม่สามารถสร้างช่วงถนนสำหรับการเดินระยะไกล"
        end
        while NAV.token == token do
            local rp = root()
            if not rp then return false, "ตัวละครหาย" end
            local far = (xz(goal) - xz(rp.Position)).Magnitude
            NAV.straight = far
            if far <= CFGN.PF_MAX then break end
            if not NAV.route then return false, "ROUTE NOT FOUND" end
            local seg, s = project(NAV.route, xz(rp.Position), NAV.seg)
            NAV.seg, NAV.s = seg, s
            NAV.remain = math.max(0, NAV.route.total - s)
            local p2 = pointAt(NAV.route, s + CFGN.LEG)
            local gy = groundY(p2.X, p2.Y, rp.Position.Y)
            if not gy then return false, "ไม่พบพื้นบนเส้นทางช่วงถัดไป (พื้นที่ยังไม่โหลด)" end
            local ok, why = walkLeg(Vector3.new(p2.X, gy + 3, p2.Y), token)
            if not ok then return false, why end
            drawRoute()
        end
        local ok, why = walkLeg(goal, token)
        if not ok then return false, why end
        local okV, code, msg = verifyArrival(t, token, false)
        if okV then return true, msg end
        return false, code .. ": " .. msg
    end

    -- ═══ 24.17 RUN ONE TARGET (Retry + กันงานซ้อน) ═══
    local function runTarget(t, token)
        NAV.retries = 0
        NAV.target = t
        local scale = 0.7
        while NAV.token == token do
            local ok, why
            if seat() then
                ok, why = driveNav(t, token, scale)
            else
                ok, why = walkNav(t, token)
            end
            if NAV.token ~= token then return false, "STOP" end
            if ok then return true, why end
            NAV.lastWhy = tostring(why)
            if why == "FARMCHECK" or why == "USER" or why == "STOP" or why == "JOBCHANGED" or why == "NOSEAT" then return false, why end
            if type(why) == "string" and (why:find("INPUT CONFLICT", 1, true) or why:find("ไม่พบข้อมูล", 1, true) or why:find("ออกจากรถ", 1, true)) then return false, why end
            if type(why) == "string" and why:sub(1, 7) == "SERVER:" then scale = 0.35 end -- เข้าใกล้จุดมากขึ้นแล้วรอเซิร์ฟเวอร์ยืนยันอีกครั้ง
            NAV.retries += 1
            if NAV.retries > CFGN.MAX_RETRY then return false, why end
            log(string.format("ลองใหม่ %d/%d: %s", NAV.retries, CFGN.MAX_RETRY, tostring(why)))
            task.wait(1)
        end
        return false, "STOP"
    end

    -- ═══ 24.18 DELIVERY JOB CYCLE (รับงาน → เดินทาง → ส่งงาน → รับงานใหม่) ═══
    -- ใช้เฉพาะ action ที่ยืนยันจาก DeliveryClient: Start(mode) · Accept · Confirm
    -- ทุกขั้นตรวจผลจาก DeliveryState ที่เซิร์ฟเวอร์ตั้ง · นับงานสำเร็จเมื่อ DeliveryJobs เพิ่มจริงเท่านั้น
    local function dAct(action, arg)
        if NAV.actBusy then return false, "busy" end
        if not (HUB.deliveryRemote and HUB.netSeal and type(HUB.netInvoke) == "function") then
            return false, "NOT VERIFIED: Delivery remote / NetSeal ไม่พร้อม"
        end
        NAV.actBusy = true
        local callOk, r1, r2 = pcall(HUB.netInvoke, HUB.deliveryRemote, action, arg)
        NAV.actBusy = false
        if not callOk then
            log("Delivery:" .. tostring(action) .. " invoke error: " .. tostring(r1))
            return false, tostring(r1)
        end
        log(string.format("Delivery:%s → %s %s", action, tostring(r1), tostring(r2 or "")))
        return r1 == true, r2
    end
    local function waitDState(pred, timeout, token)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if NAV.token ~= token then return false end
            if pred(deliveryState()) then return true end
            task.wait(0.2)
        end
        return false
    end
    local function deliveryCycle(token)
        if not (DS and HUB.deliveryRemote and HUB.netSeal) then
            NAV.status = "⛔ ไม่มี DeliveryShared / Delivery remote — เริ่ม JOB CYCLE ไม่ได้"
            return
        end
        local fails = 0
        while NAV.token == token do
            if NAV.farmCheck then release() NAV.status = "⏸ FarmCheck — ตอบเองแล้วกด START" return end
            local st = deliveryState()
            if st == "Off" then
                local cd = (LP:GetAttribute("DeliveryCooldownEnd") or 0) - workspace:GetServerTimeNow()
                if cd > 0 then
                    NAV.status = string.format("⏳ คูลดาวน์รับงาน %d วิ", math.ceil(cd))
                    task.wait(1)
                else
                    local mode = CFGN.MODES[CFGN.modeIdx].id
                    NAV.status = "📡 เปิดรับงาน (" .. CFGN.MODES[CFGN.modeIdx].th .. ")"
                    local ok, msg = dAct("Start", mode)
                    if ok and waitDState(function(x) return x ~= "Off" end, 5, token) then
                        fails = 0
                    else
                        fails += 1
                        NAV.status = "⚠ Start ยังไม่ผ่าน: " .. tostring(msg or "สถานะไม่เปลี่ยน")
                        if fails >= 3 then log("Start ไม่ผ่าน 3 ครั้ง — หยุด JOB CYCLE") return end
                        task.wait(3)
                    end
                end
            elseif st == "Searching" then
                NAV.status = "🔎 เซิร์ฟเวอร์กำลังหางาน..."
                task.wait(0.5)
            elseif st == "Offer" then
                -- V12.2/V12.3 source confirms Start/Stop/Box/Confirm/Skip, but does not
                -- establish an Accept action or the pickup ProximityPrompt contract.
                NAV.status = "NOT VERIFIED — Offer accept action / pickup prompt ไม่พบหลักฐานใน source"
                log("JOB CYCLE หยุดที่ Offer: ไม่ส่ง action ที่ไม่มีหลักฐาน")
                return
            elseif st == "ToShop" or st == "ToHome" then
                local t = deliveryTarget()
                if not t then
                    NAV.status = "⚠ ไม่พบข้อมูลจุดหมายใน DeliveryJob — ไม่เดาพิกัด"
                    task.wait(1)
                else
                    NAV.status = (st == "ToShop" and "🚚 ไปจุดรับ" or "🚚 ไปจุดส่ง") .. " · " .. t.name
                    local ok, why = runTarget(t, token)
                    if NAV.token ~= token then return end
                    if why == "JOBCHANGED" then
                        log("สถานะงานเปลี่ยนระหว่างทาง — ประเมินใหม่")
                    elseif why == "FARMCHECK" then
                        NAV.status = "⏸ FarmCheck — ตอบเองแล้วกด START"
                        return
                    elseif why == "USER" then
                        NAV.status = "✋ ผู้เล่นควบคุมเอง — JOB CYCLE หยุด (กด START เพื่อไปต่อ)"
                        return
                    elseif not ok then
                        NAV.status = "⛔ นำทางไม่สำเร็จ: " .. tostring(why)
                        log("หยุด JOB CYCLE: " .. tostring(why))
                        return
                    else
                        if st == "ToShop" then
                            -- Pickup confirmation is performed by the game's own prompt.
                            -- No prompt name/trigger contract is confirmed in the supplied source.
                            NAV.status = "ถึงจุดรับแล้ว — รอเกมยืนยันการรับ / PROMPT NOT VERIFIED"
                            if not waitDState(function(x) return x == "ToHome" end, 12, token) then
                                log("หยุด JOB CYCLE: pickup prompt ไม่ได้รับการยืนยันจากเซิร์ฟเวอร์")
                                return
                            end
                            fails = 0
                        else
                            local jobs0 = LP:GetAttribute("DeliveryJobs") or 0
                            local earn0 = LP:GetAttribute("DeliveryEarned") or 0
                            local okC, msgC = dAct("Confirm", nil)
                            if okC and waitDState(function(x) return x ~= st end, 6, token) then
                                fails = 0
                                task.wait(0.6)
                                local jobs1 = LP:GetAttribute("DeliveryJobs") or 0
                                local earn1 = LP:GetAttribute("DeliveryEarned") or 0
                                if jobs1 > jobs0 then
                                    NAV.stats.jobs += (jobs1 - jobs0)
                                    NAV.stats.earned += math.max(0, earn1 - earn0)
                                    log(string.format("✅ ส่งงานสำเร็จ — DeliveryJobs %d→%d · +%s", jobs0, jobs1, money(earn1 - earn0)))
                                else
                                    log("เซิร์ฟเวอร์ยังไม่เพิ่ม DeliveryJobs — ไม่นับว่าสำเร็จ")
                                end
                            else
                                fails += 1
                                NAV.status = "⚠ Confirm ยังไม่ผ่าน: " .. tostring(msgC or "สถานะไม่เปลี่ยน")
                                if fails >= 3 then log("Confirm ไม่ผ่าน 3 ครั้ง — หยุด JOB CYCLE") return end
                                task.wait(2)
                            end
                        end
                    end
                end
            else
                NAV.status = "สถานะ Delivery: " .. tostring(st)
                task.wait(1)
            end
        end
    end

    -- ═══ 24.19 START / STOP ALL / REFRESH ═══
    local function stopNav(reason)
        NAV.token += 1
        NAV.running = false
        release()
        clearAvoid(true)
        NAV.mode = "IDLE"
        if reason then NAV.status = reason end
    end
    local function start()
        if NAV.startBusy then return end
        NAV.startBusy = true
        stopNav(nil)
        local token = NAV.token
        NAV.running = true
        NAV.retries = 0
        NAV.lastWhy = ""
        task.spawn(function()
            local ok, err = pcall(function()
                if CFGN.jobCycle then
                    if HUB.AJ and HUB.AJ.enabled and HUB.AJ.jobType == "Delivery" then
                        HUB.AJ.enabled = false
                        HUB.AJ.status = "⏸ ปิดโดย NAV (กันเรียก Delivery ซ้ำกับ JOB CYCLE)"
                        log("ปิด Auto Job (S20) ชั่วคราว — กันเรียก Start ซ้ำกับ JOB CYCLE")
                    end
                    NAV.status = "🔁 JOB CYCLE (Delivery) ทำงาน"
                    deliveryCycle(token)
                else
                    local t = NAV.selected
                    if t and t.cat == "job" then
                        scanTargets()
                        local fresh = nil
                        for _, o in ipairs(NAV.targets) do if o.key == t.key then fresh = o end end
                        t = fresh or deliveryTarget() or (workTarget())
                    end
                    if not t then
                        NAV.status = "⚠ ยังไม่ได้เลือกจุดหมาย (หรือไม่พบข้อมูลจุดหมาย)"
                        return
                    end
                    NAV.status = "🧭 นำทางไป " .. t.name
                    log("START → " .. t.name .. " [" .. t.src .. "]")
                    local okR, why = runTarget(t, token)
                    if NAV.token ~= token then return end
                    if okR then
                        NAV.status = "✅ " .. tostring(why)
                        NAV.mode = "ARRIVED"
                        log("✅ " .. tostring(why))
                    else
                        local w = tostring(why)
                        if w == "FARMCHECK" then w = "⏸ FarmCheck ขึ้น — ตอบเองแล้วกด START"
                        elseif w == "USER" then w = "✋ ผู้เล่นควบคุมเอง — NAV หยุด (กด START เพื่อไปต่อ)"
                        elseif w == "NOSEAT" then w = "ไม่ได้นั่งใน VehicleSeat" end
                        NAV.status = "⛔ " .. w
                        NAV.mode = "STOPPED"
                        log("หยุด: " .. w)
                    end
                end
            end)
            if not ok then
                NAV.status = "⚠ NAV error: " .. tostring(err):sub(1, 70)
                log("ERROR " .. tostring(err))
            end
            if NAV.token == token then
                NAV.running = false
                release()
                if NAV.mode ~= "ARRIVED" then NAV.mode = "IDLE" end
            end
        end)
        NAV.startBusy = false
    end
    local function stopAll()
        stopNav("⏹ STOP ALL — หยุดทุกระบบแล้ว")
        visClear()
        -- ระบบ Hub เดิม (ตัวแปรเดียวกับ S23 STOP ALL)
        local S, AJ, AT, AQ, MC = HUB.State, HUB.AJ, HUB.AT, HUB.AQ, HUB.MC
        if S then S.autoFuel = false S.autoRepair = false end
        if AJ then
            AJ.generation = (AJ.generation or 0) + 1
            AJ.enabled = false
            AJ.status = "⏸ หยุด (STOP ALL)"
        end
        if AT then
            AT.generation = (AT.generation or 0) + 1
            AT.engAuto = false
            AT.brkAuto = false
            AT.status = "⏸ หยุด (STOP ALL)"
        end
        if AQ then AQ.enabled = false end
        if MC then MC.allRunning = false end
        local L = HUB.labels or {}
        pcall(function() if L.autoFuel then L.autoFuel:Set("⛽ Auto Fuel: OFF") end end)
        pcall(function() if L.autoRepair then L.autoRepair:Set("🔧 Auto Repair: OFF") end end)
        pcall(function() if L.job then L.job:Set("สถานะ: ⏸ หยุด (STOP ALL)") end end)
        pcall(function() if L.tune then L.tune:Set("สถานะ: ⏸ หยุด (STOP ALL)") end end)
        log("STOP ALL: หยุด NAV + Auto Fuel/Repair/Job/Tune/Quest")
        -- ยกเลิกงานในเกม (remote ที่ยืนยันแล้ว) แล้วตรวจผลจาก DeliveryState
        if CFGN.stopCancels and DS and HUB.deliveryRemote and HUB.netSeal then
            task.spawn(function()
                local st = deliveryState()
                local action = nil
                if st == "ToShop" or st == "ToHome" then action = "Cancel"
                elseif st == "Searching" or st == "Offer" then action = "Stop" end
                if not action then log("Delivery: ไม่มีงานค้าง (" .. tostring(st) .. ")") return end
                local r1, r2 = HUB.netInvoke(HUB.deliveryRemote, action, nil)
                local t0 = os.clock()
                local after = st
                while os.clock() - t0 < 5 do
                    after = deliveryState()
                    if after ~= st then break end
                    task.wait(0.2)
                end
                if after ~= st then
                    log(string.format("✅ Delivery:%s ยืนยันแล้ว (%s → %s)%s", action, st, tostring(after),
                        action == "Cancel" and " · เกมหักเรตติ้ง+คูลดาวน์ตาม DeliveryShared" or ""))
                else
                    log(string.format("⚠ Delivery:%s ยังไม่เห็นผล (%s) · ตอบกลับ: %s %s", action, st, tostring(r1), tostring(r2 or "")))
                end
            end)
        end
        if UI.refreshAll then pcall(UI.refreshAll) end
    end
    -- Expose one cancellation entry point to S23; both STOP ALL buttons share the same stop path.
    if HUB.MC then HUB.MC.stopNavigation = stopAll end

    local function scanModifiers()
        task.spawn(function()
            local labels, n, i = {}, 0, 0
            local own = workspace:FindFirstChild("BK_NAV_V1241")
            for _, d in ipairs(workspace:GetDescendants()) do
                i += 1
                if i % 6000 == 0 then task.wait() end
                if d:IsA("PathfindingModifier") and not (own and d:IsDescendantOf(own)) then
                    n += 1
                    labels[d.Label] = true
                end
            end
            NAV.modifiers = labels
            NAV.modCount = n
        end)
    end
    local function refreshRouteForSelected()
        local t = NAV.selected
        if not t or NAV.running then return end
        local here = myPos()
        if not here then return end
        local goalXZ = (seat() and t.carPos) and xz(t.carPos) or t.xz
        NAV.target = t
        local route = buildRoute(here, goalXZ)
        setRoute(route)
        NAV.straight = (goalXZ - xz(here)).Magnitude
        NAV.remain = route and route.total or nil
    end
    local function refresh()
        scanTargets()
        scanModifiers()
        if NAV.selected then
            local still = nil
            for _, o in ipairs(NAV.targets) do if o.key == NAV.selected.key then still = o end end
            NAV.selected = still
            if not still then NAV.status = "จุดหมายเดิมไม่พบในการสแกนล่าสุด — เลือกใหม่" end
        end
        refreshRouteForSelected()
        if UI.refreshAll then pcall(UI.refreshAll) end
        log(string.format("REFRESH: พบ %d จุดหมาย%s", #NAV.targets, NAV.scanMsg ~= "" and (" · " .. NAV.scanMsg) or ""))
    end

    -- ═══ 24.20 ECU 8 TABLES (อ่านอย่างเดียว: Ecu "Get" ตาม EcuPanel.open) ═══
    local function readEcu()
        if NAV.ecuBusy then return end
        if os.clock() - NAV.ecuAt < 5 then NAV.ecuMsg = "รอ 5 วินาทีระหว่างการอ่าน" return end
        local E = MOD.EcuShared
        if not (E and type(E.TABLES) == "table" and E.clean) then NAV.ecuMsg = "ไม่พบ EcuShared" return end
        if not (HUB.ecuRemote and HUB.netSeal) then NAV.ecuMsg = "ไม่พบ Ecu remote / NetSeal" return end
        local v = HUB.getMyVehicle()
        if not v then NAV.ecuMsg = "ไม่พบรถของคุณ (ขึ้นรถก่อน)" return end
        NAV.ecuBusy = true
        NAV.ecuAt = os.clock()
        NAV.ecuMsg = "กำลังอ่าน..."
        local r1, r2 = HUB.netInvoke(HUB.ecuRemote, "Get", v)
        NAV.ecuBusy = false
        if type(r1) ~= "table" then
            NAV.ecu = nil
            NAV.ecuMsg = "เซิร์ฟเวอร์ไม่ส่งข้อมูล ECU: " .. tostring(r2 or r1)
            return
        end
        local okC, file = pcall(E.clean, r1)
        if not okC or type(file) ~= "table" then
            NAV.ecu = nil
            NAV.ecuMsg = "ข้อมูล ECU ไม่ผ่าน EcuShared.clean"
            return
        end
        local stock = E.stockFile and E.stockFile() or {}
        local rows = {}
        for _, tb in ipairs(E.TABLES) do
            local vals, base = file[tb.key], stock[tb.key]
            local mod, mn, mx = false, math.huge, -math.huge
            if type(vals) == "table" then
                for i, x in ipairs(vals) do
                    mn, mx = math.min(mn, x), math.max(mx, x)
                    if type(base) == "table" and base[i] and math.abs(x - base[i]) > (tb.step or 0.01) * 0.5 then mod = true end
                end
            end
            table.insert(rows, { key = tb.key, label = tb.label, n = type(vals) == "table" and #vals or 0, mod = mod, mn = mn, mx = mx })
        end
        NAV.ecu = rows
        local gain = nil
        if E.gain then
            local okG, g = pcall(E.gain, v)
            if okG and type(g) == "number" then gain = g end
        end
        NAV.ecuMsg = string.format("อ่านสำเร็จ %d/8 ตาราง%s", #rows, gain and string.format(" · Gain ×%.2f", gain) or "")
        log("ECU: " .. NAV.ecuMsg)
    end

    -- ═══ 24.21 FARMCHECK WATCH (ฟังอย่างเดียว — ผู้เล่นต้องตอบเอง) ═══
    local fcRemote = HUB.remotesFolder and HUB.remotesFolder:FindFirstChild("FarmCheck")
    if fcRemote and fcRemote:IsA("RemoteEvent") then
        fcRemote.OnClientEvent:Connect(function(kind)
            if kind == "Show" then
                NAV.farmCheck = true
                if NAV.running then
                    release()
                    log("FarmCheck ขึ้น — หยุดรถ/หยุด NAV รอผู้เล่นตอบเอง")
                end
            elseif kind == "Hide" then
                if NAV.farmCheck then log("FarmCheck ปิดแล้ว — กด START เพื่อไปต่อ") end
                NAV.farmCheck = false
            end
        end)
    end
    LP.CharacterAdded:Connect(function()
        if NAV.running then stopNav("ตัวละครเกิดใหม่ — NAV หยุด") log("CharacterAdded → NAV หยุด") end
    end)

    -- ═══ 24.22 UI — FUTURISTIC 2030 NEON CYBER ═══
    local function new(class, props)
        local o = Instance.new(class)
        local parent = nil
        for k, v in pairs(props or {}) do
            if k == "Parent" then parent = v else o[k] = v end
        end
        if parent then o.Parent = parent end
        return o
    end
    local playerGui = LP:WaitForChild("PlayerGui")
    local old = playerGui:FindFirstChild("BALLKUN_NAV_V1241")
    if old then old:Destroy() end
    -- Reuse Rayfield's ScreenGui root so the navigation panel belongs to the
    -- same top-level UI container instead of creating a second ScreenGui.
    local gui = nil
    for _, child in ipairs(playerGui:GetChildren()) do
        if child:IsA("ScreenGui") and child.Name:lower():find("rayfield", 1, true) then
            gui = child
            break
        end
    end
    if not gui then
        gui = new("ScreenGui", { Name = "BALLKUN_HUB_V13", ResetOnSpawn = false, IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 60, Parent = playerGui })
    end
    local oldPanel = gui:FindFirstChild("BALLKUN_NAV_PANEL")
    if oldPanel then oldPanel:Destroy() end
    local panel = new("Frame", { Name = "BALLKUN_NAV_PANEL", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(372, 600), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.04,
        BorderSizePixel = 0, Active = true, Parent = gui })
    new("UICorner", { CornerRadius = UDim.new(0, 12), Parent = panel })
    new("UIGradient", { Color = ColorSequence.new(TH.BG2, TH.BG), Rotation = 90, Parent = panel })
    local pStroke = new("UIStroke", { Thickness = 1.6, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = panel })
    local pGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, TH.CYAN),
        ColorSequenceKeypoint.new(0.5, TH.MAG), ColorSequenceKeypoint.new(1, TH.CYAN) }), Parent = pStroke })
    local pScale = new("UIScale", { Parent = panel })
    for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do   -- มุม HUD neon
        local ax, ay = c[1], c[2]
        new("Frame", { AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 6 or -6, ay, ay == 0 and 6 or -6),
            Size = UDim2.fromOffset(16, 2), BackgroundColor3 = TH.CYAN, BorderSizePixel = 0, Parent = panel })
        new("Frame", { AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 6 or -6, ay, ay == 0 and 6 or -6),
            Size = UDim2.fromOffset(2, 16), BackgroundColor3 = TH.CYAN, BorderSizePixel = 0, Parent = panel })
    end
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, Active = true, Parent = panel })
    new("TextLabel", { Text = "BALL KUN V13.0", Font = TH.BOLD, TextSize = 21, TextColor3 = TH.TEXT, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -110, 0, 24), Parent = header })
    new("TextLabel", { Text = "◢ SMART NAV // FUTURISTIC 2030", Font = TH.MONO, TextSize = 12, TextColor3 = TH.CYAN, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 34), Size = UDim2.new(1, -110, 0, 16), Parent = header })
    local dot = new("Frame", { Size = UDim2.fromOffset(9, 9), Position = UDim2.new(1, -96, 0, 18), BackgroundColor3 = TH.LIME,
        BorderSizePixel = 0, Parent = header })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
    local function headBtn(txt, x)
        local b = new("TextButton", { Text = txt, Font = TH.BOLD, TextSize = 18, TextColor3 = TH.TEXT, BackgroundColor3 = TH.CARD,
            BackgroundTransparency = 0.2, AutoButtonColor = true, Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, x, 0, 10), Parent = header })
        new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
        new("UIStroke", { Color = TH.CYAN, Transparency = 0.5, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
        return b
    end
    local btnMin = headBtn("–", -78)
    local btnHide = headBtn("×", -42)
    local body = new("ScrollingFrame", { Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 1, -70), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = TH.CYAN, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = panel })
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
    new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 10), Parent = body })
    local order = 0
    local function card(title)
        order += 1
        local c = new("Frame", { BackgroundColor3 = TH.CARD, BackgroundTransparency = 0.12, BorderSizePixel = 0, LayoutOrder = order,
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
        new("UICorner", { CornerRadius = UDim.new(0, 9), Parent = c })
        new("UIStroke", { Color = TH.CYAN, Transparency = 0.6, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = c })
        new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = c })
        new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 9), Parent = c })
        new("TextLabel", { Text = title, Font = TH.MONO, TextSize = 12, TextColor3 = TH.CYAN, BackgroundTransparency = 1,
            TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 0, Parent = c })
        return c
    end
    local lineN = 0
    local function line(parent, txt, size, color, font, h)
        lineN += 1
        return new("TextLabel", { Text = txt, Font = font or TH.FONT, TextSize = size or 13, TextColor3 = color or TH.TEXT,
            BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
            Size = UDim2.new(1, 0, 0, h or 0), AutomaticSize = h and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
            LayoutOrder = lineN, Parent = parent })
    end
    local function button(parent, txt, color, w, h)
        lineN += 1
        local b = new("TextButton", { Text = txt, Font = TH.BOLD, TextSize = 14, TextColor3 = TH.TEXT, BackgroundColor3 = color,
            BackgroundTransparency = 0.25, AutoButtonColor = true, Size = UDim2.new(w or 1, w and -4 or 0, 0, h or 36),
            LayoutOrder = lineN, Parent = parent })
        new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
        new("UIStroke", { Color = color, Transparency = 0.15, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
        return b
    end
    local function row(parent, h)
        lineN += 1
        local r = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h or 36), LayoutOrder = lineN, Parent = parent })
        new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = r })
        return r
    end

    -- การ์ด 1: STATUS / TELEMETRY
    local cStat = card("▸ STATUS // TELEMETRY")
    UI.status = line(cStat, "● พร้อม", 14, TH.TEXT, TH.BOLD)
    UI.sub = line(cStat, "", 12, TH.SUB)
    UI.dist = line(cStat, "— ", 30, TH.TEXT, TH.BOLD, 36)
    UI.eta = line(cStat, "ETA —  ·  ความเร็ว —", 13, TH.TEXT)
    UI.turn = line(cStat, "ถัดไป: —", 13, TH.TEXT)
    UI.method = line(cStat, "เส้นทาง: —", 12, TH.SUB, TH.MONO)
    lineN += 1
    local barBg = new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = TH.BG, BorderSizePixel = 0, LayoutOrder = lineN, Parent = cStat })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = barBg })
    UI.bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = barBg })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = UI.bar })
    new("UIGradient", { Color = ColorSequence.new(TH.CYAN, TH.MAG), Parent = UI.bar })
    UI.pos = line(cStat, "ตำแหน่ง —", 12, TH.SUB, TH.MONO)

    -- การ์ด 2: TARGET
    local cTgt = card("▸ TARGET // จุดหมายจากแมพ")
    local chips = row(cTgt, 30)
    local CATS = { { "job", "🎯 งาน" }, { "locker", "🔑 รับงาน" }, { "tune", "🔧 จูน" }, { "service", "⛽ บริการ" }, { "all", "📍 ทั้งหมด" } }
    UI.chips = {}
    for i, c in ipairs(CATS) do
        local b = new("TextButton", { Text = c[2], Font = TH.BOLD, TextSize = 11, TextColor3 = TH.TEXT, BackgroundColor3 = TH.BG,
            BackgroundTransparency = 0.1, AutoButtonColor = true, Size = UDim2.new(0.2, -4, 1, 0), LayoutOrder = i, Parent = chips })
        new("UICorner", { CornerRadius = UDim.new(0, 7), Parent = b })
        UI.chips[c[1]] = { btn = b, stroke = new("UIStroke", { Color = TH.CYAN, Transparency = 0.6, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b }) }
    end
    UI.sel = line(cTgt, "เป้าหมาย: —", 13, TH.TEXT, TH.BOLD)
    UI.selSrc = line(cTgt, "แหล่งข้อมูล: —", 11, TH.SUB, TH.MONO)
    lineN += 1
    UI.list = new("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 170), BackgroundColor3 = TH.BG, BackgroundTransparency = 0.3,
        BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = TH.MAG, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, LayoutOrder = lineN, Parent = cTgt })
    new("UICorner", { CornerRadius = UDim.new(0, 7), Parent = UI.list })
    new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = UI.list })
    new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = UI.list })
    UI.listNote = line(cTgt, "", 11, TH.AMBER)

    -- การ์ด 3: CONTROL
    local cCtl = card("▸ CONTROL")
    local r1 = row(cCtl, 42)
    local bStart = button(r1, "▶ START", TH.LIME, 0.34, 42)
    local bStop = button(r1, "⏹ STOP ALL", TH.RED, 0.36, 42)
    local bRef = button(r1, "⟳ REFRESH", TH.CYAN, 0.30, 42)
    local function toggleBtn(parent, label, getf, setf)
        local b = button(parent, "", TH.BG2, nil, 30)
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.TextSize = 13
        local function sync() b.Text = "   " .. (getf() and "◉ " or "○ ") .. label .. (getf() and "  [ON]" or "  [OFF]") b.TextColor3 = getf() and TH.LIME or TH.TEXT end
        b.Activated:Connect(function() setf(not getf()) sync() end)
        sync()
        return sync
    end
    UI.syncs = {}
    table.insert(UI.syncs, toggleBtn(cCtl, "AUTO DRIVE (ขับให้ — ถ้าปิด = นำทางอย่างเดียว)", function() return CFGN.autoDrive end, function(v) CFGN.autoDrive = v end))
    table.insert(UI.syncs, toggleBtn(cCtl, "JOB CYCLE Delivery (รับ→ไป→ส่ง→รับใหม่)", function() return CFGN.jobCycle end, function(v) CFGN.jobCycle = v end))
    table.insert(UI.syncs, toggleBtn(cCtl, "แสดงเส้นทาง 3D", function() return CFGN.show3D end, function(v) CFGN.show3D = v if v then drawRoute() else visClear() end end))
    table.insert(UI.syncs, toggleBtn(cCtl, "STOP ALL ยกเลิกงาน Delivery ในเกมด้วย", function() return CFGN.stopCancels end, function(v) CFGN.stopCancels = v end))
    UI.syncToggles = function() for _, f in ipairs(UI.syncs) do f() end end
    local r2 = row(cCtl, 32)
    local bSlow = button(r2, "−", TH.BG2, 0.18, 32)
    UI.speed = button(r2, "", TH.BG2, 0.46, 32)
    local bFast = button(r2, "+", TH.BG2, 0.18, 32)
    local bMode = button(r2, "", TH.BG2, 0.18, 32)
    bMode.TextSize = 11
    UI.ctlNote = line(cCtl, "WASD / ปุ่มเหยียบ = ผู้เล่นคุมเอง → NAV หยุดทันที · เครื่องดับ = รอ (กด R เอง)", 11, TH.SUB)
    UI.cancelNote = line(cCtl, "", 11, TH.AMBER)

    -- การ์ด 4: ECU 8 TABLES
    local cEcu = card("▸ ECU // 8 ตาราง (EcuShared.TABLES)")
    UI.ecuRows = {}
    local grid = nil
    for i = 1, 8 do
        if i % 2 == 1 then grid = row(cEcu, 20) end
        local l = new("TextLabel", { Text = "—", Font = TH.MONO, TextSize = 12, TextColor3 = TH.TEXT, BackgroundTransparency = 1,
            TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.5, -2, 1, 0), LayoutOrder = i, Parent = grid })
        UI.ecuRows[i] = l
    end
    UI.ecuMsg = line(cEcu, "ยังไม่อ่าน", 12, TH.SUB)
    local bEcu = button(cEcu, "🧠 อ่าน ECU (Get · อ่านอย่างเดียว)", TH.MAG, nil, 32)

    -- การ์ด 5: SYSTEM
    local cSys = card("▸ SYSTEM // แหล่งข้อมูล + Hub")
    UI.mods = line(cSys, "", 11, TH.SUB, TH.MONO)
    UI.hub = line(cSys, "", 12, TH.TEXT)
    UI.stats = line(cSys, "", 12, TH.TEXT)
    UI.guard = line(cSys, "⚠ เกมมีระบบ UiGuard ตรวจ GUI/วัตถุแปลกปลอม/คำใน log — NAV ไม่หลบเลี่ยงระบบนี้", 11, TH.AMBER)

    -- การ์ด 6: LOG
    local cLog = card("▸ LOG")
    UI.logLbl = line(cLog, "", 11, TH.SUB, TH.MONO)
    UI.refreshLog = function()
        local out = {}
        for i = 1, math.min(9, #NAV.log) do out[i] = NAV.log[i] end
        UI.logLbl.Text = table.concat(out, "\n")
    end

    -- แผงนำทางถูกเปิดจากแท็บ 🗺 แผนที่ ของ Hub หลัก (ไม่มีปุ่มลอยแยก)
    if HUB.setNavPanel then HUB.setNavPanel(panel) end

    -- ── UI LOGIC ──
    UI.listSig, UI.distRefs = nil, {}
    local function renderList(force)
        for cat, c in pairs(UI.chips) do
            c.stroke.Transparency = (cat == NAV.cat) and 0 or 0.6
            c.stroke.Color = (cat == NAV.cat) and TH.MAG or TH.CYAN
        end
        local items = targetsIn(NAV.cat)
        local here = myPos()
        local parts = { NAV.cat, NAV.selected and NAV.selected.key or "" }
        for i, t in ipairs(items) do
            if i > 45 then break end
            parts[#parts + 1] = t.key
        end
        local sig = table.concat(parts, "|")
        if not force and sig == UI.listSig then
            for _, ref in pairs(UI.distRefs) do   -- รายการเดิม: อัปเดตแค่ระยะทาง (ไม่สร้างปุ่มใหม่)
                local d = here and (ref.t.xz - xz(here)).Magnitude or nil
                ref.lbl.Text = distText(d) .. "  ·  " .. ref.t.src .. (ref.t.yKnown and "" or "  · Y จาก raycast")
            end
            return
        end
        UI.listSig, UI.distRefs = sig, {}
        for _, ch in ipairs(UI.list:GetChildren()) do
            if ch:IsA("TextButton") then ch:Destroy() end
        end
        for i, t in ipairs(items) do
            if i > 45 then break end
            local d = here and (t.xz - xz(here)).Magnitude or nil
            local sel = NAV.selected and NAV.selected.key == t.key
            local b = new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = sel and TH.BG2 or TH.CARD,
                BackgroundTransparency = sel and 0 or 0.3, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = i, Parent = UI.list })
            new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = b })
            if sel then new("UIStroke", { Color = TH.MAG, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b }) end
            new("TextLabel", { Text = t.name, Font = TH.BOLD, TextSize = 12, TextColor3 = TH.TEXT, BackgroundTransparency = 1,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
                Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -12, 0, 17), Parent = b })
            local dl = new("TextLabel", { Text = distText(d) .. "  ·  " .. t.src .. (t.yKnown and "" or "  · Y จาก raycast"), Font = TH.MONO,
                TextSize = 10, TextColor3 = TH.SUB, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 20), Size = UDim2.new(1, -12, 0, 14), Parent = b })
            UI.distRefs[t.key] = { lbl = dl, t = t }
            b.Activated:Connect(function()
                NAV.selected = t
                if not NAV.running then
                    refreshRouteForSelected()
                    NAV.status = "เลือก: " .. t.name .. " — กด START"
                end
                renderList(true)
            end)
        end
        if #items == 0 then
            UI.listNote.Text = (NAV.cat == "job")
                and ("ไม่พบข้อมูลงานปัจจุบัน (ไม่มี DeliveryJob/WorkTask)" .. (NAV.scanMsg ~= "" and (" · " .. NAV.scanMsg) or ""))
                or "ไม่พบข้อมูลจุดหมายในหมวดนี้ — กด REFRESH (บางจุดโหลดเฉพาะเมื่ออยู่ใกล้)"
        else
            UI.listNote.Text = (NAV.cat == "job" and NAV.scanMsg ~= "") and NAV.scanMsg or ""
        end
    end
    for cat, c in pairs(UI.chips) do
        c.btn.Activated:Connect(function() NAV.cat = cat renderList(true) end)
    end
    local function syncSpeed()
        UI.speed.Text = string.format("MAX %d %s", math.floor(CFGN.maxKmh), SPEED_UNIT)
        bMode.Text = CFGN.MODES[CFGN.modeIdx].th
    end
    bSlow.Activated:Connect(function() CFGN.maxKmh = math.max(20, CFGN.maxKmh - 10) syncSpeed() end)
    bFast.Activated:Connect(function() CFGN.maxKmh = math.min(140, CFGN.maxKmh + 10) syncSpeed() end)
    bMode.Activated:Connect(function() CFGN.modeIdx = (CFGN.modeIdx % #CFGN.MODES) + 1 syncSpeed() end)
    syncSpeed()
    local function renderEcu()
        local E = MOD.EcuShared
        for i = 1, 8 do
            local rowd = NAV.ecu and NAV.ecu[i]
            local tb = E and E.TABLES and E.TABLES[i]
            if rowd then
                UI.ecuRows[i].Text = string.format("%-5s %s", rowd.key:upper(), rowd.mod and "◆ MOD" or "· STOCK")
                UI.ecuRows[i].TextColor3 = rowd.mod and TH.MAG or TH.TEXT
            elseif tb then
                UI.ecuRows[i].Text = string.format("%-5s —", tostring(tb.key):upper())
                UI.ecuRows[i].TextColor3 = TH.SUB
            else
                UI.ecuRows[i].Text = "ไม่พบข้อมูล"
            end
        end
        UI.ecuMsg.Text = NAV.ecuMsg
    end
    UI.refreshAll = function()
        renderList(true)
        renderEcu()
        UI.refreshLog()
    end
    bStart.Activated:Connect(function() start() end)
    bStop.Activated:Connect(function() stopAll() end)
    bRef.Activated:Connect(function() refresh() end)
    bEcu.Activated:Connect(function() task.spawn(function() readEcu() renderEcu() end) end)
    local minimized = false
    btnMin.Activated:Connect(function()
        minimized = not minimized
        body.Visible = not minimized
        panel.Size = minimized and UDim2.fromOffset(372, 66) or UDim2.fromOffset(372, 600)
    end)
    btnHide.Activated:Connect(function() panel.Visible = false end)
    UIS.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == CFGN.TOGGLE_KEY then panel.Visible = not panel.Visible end
    end)
    do -- ลากหน้าต่าง (เมาส์ + ทัช)
        local dragging, dragStart, startPos = false, nil, nil
        header.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, dragStart, startPos = true, input.Position, panel.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
    end
    local function rescale()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        pScale.Scale = math.clamp(math.min(vp.X / 1150, vp.Y / 760), 0.58, 1)
    end
    rescale()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) end

    -- ── HUD UPDATE (real-time) ──
    local MODE_COLOR = { IDLE = TH.SUB, DRIVE = TH.LIME, GUIDE = TH.CYAN, WALK = TH.LIME, ARRIVING = TH.AMBER,
        VERIFY = TH.AMBER, ARRIVED = TH.LIME, RECOVER = TH.RED, STOPPED = TH.RED }
    local hudAcc, listAcc = 0, 0
    local function updateHud()
        local here = myPos()
        local t = NAV.target or NAV.selected
        local route = NAV.route
        -- โหมดขับ: driveNav อัปเดตความคืบหน้าเองทุก 0.05 วิ · โหมดอื่น (เดิน/ว่าง/นำทาง) อัปเดตที่นี่
        local driveLoop = NAV.running and (NAV.mode == "DRIVE" or NAV.mode == "GUIDE" or NAV.mode == "ARRIVING" or NAV.mode == "RECOVER")
        if here and t and not driveLoop then
            local goalXZ = (seat() and t.carPos) and xz(t.carPos) or t.xz
            NAV.straight = (goalXZ - xz(here)).Magnitude
            if route and #route.pts >= 2 then
                local seg, s = project(route, xz(here), NAV.seg)
                NAV.seg, NAV.s = seg, s
                NAV.remain = math.max(0, route.total - s)
            end
        end
        local mc = MODE_COLOR[NAV.mode] or TH.TEXT
        UI.status.Text = "● " .. NAV.mode .. "  ·  " .. tostring(NAV.status)
        UI.status.TextColor3 = mc
        dot.BackgroundColor3 = NAV.farmCheck and TH.AMBER or (NAV.running and TH.LIME or TH.SUB)
        UI.sub.Text = NAV.farmCheck and "⚠ FarmCheck กำลังแสดง — ตอบเองบนหน้าจอเกม" or (NAV.sub or "")
        UI.dist.Text = (NAV.remain and distText(NAV.remain)) or (NAV.straight and distText(NAV.straight)) or "—"
        local spdTxt = string.format("%d %s", math.floor((NAV.speed or 0) * KMH + 0.5), SPEED_UNIT)
        local eta = nil
        if NAV.remain then
            local v = (NAV.speed and NAV.speed > 3) and NAV.speed or (CFGN.maxKmh / KMH)
            eta = NAV.remain / math.max(v, 1)
        end
        UI.eta.Text = string.format("ETA %s  ·  ความเร็ว %s  ·  เส้นตรง %s", timeText(eta), spdTxt, distText(NAV.straight))
        if route and #route.pts >= 2 then
            local tt, td = nextTurn(route, NAV.s or 0)
            UI.turn.Text = string.format("ถัดไป: %s · %s", tt, distText(td))
            UI.method.Text = string.format("เส้นทาง: %s · %d จุด · ทั้งหมด %s · retry %d/%d",
                route.method, #route.pts, distText(route.total), NAV.retries, CFGN.MAX_RETRY)
            UI.bar.Size = UDim2.fromScale(math.clamp((NAV.s or 0) / math.max(route.total, 1), 0, 1), 1)
        else
            UI.turn.Text = "ถัดไป: —"
            UI.method.Text = "เส้นทาง: — (เลือกจุดหมายเพื่อคำนวณ)"
            UI.bar.Size = UDim2.fromScale(0, 1)
        end
        UI.pos.Text = here and string.format("ตำแหน่ง X %.0f  Y %.0f  Z %.0f  ·  %s", here.X, here.Y, here.Z, seat() and "ในรถ" or "เดินเท้า") or "ตำแหน่ง: ไม่พบตัวละคร"
        if VIS.destLabel and t then VIS.destLabel.Text = "◈ " .. t.name .. "  ·  " .. distText(NAV.straight) end
        local sel = NAV.selected
        UI.sel.Text = "เป้าหมาย: " .. (sel and sel.name or "—")
        UI.selSrc.Text = "แหล่งข้อมูล: " .. (sel and sel.src or "—")
        local function on(b) return b and "ON" or "off" end
        local S, AJ, AT, AQ = HUB.State or {}, HUB.AJ or {}, HUB.AT or {}, HUB.AQ or {}
        UI.hub.Text = string.format("Hub: Fuel %s · Repair %s · Job %s · Tune %s · Quest %s",
            on(S.autoFuel), on(S.autoRepair), on(AJ.enabled), on(AT.engAuto or AT.brkAuto), on(AQ.enabled))
        UI.stats.Text = string.format("ส่งสำเร็จ (ยืนยันจาก DeliveryJobs): %d งาน · รายได้ %s", NAV.stats.jobs, money(NAV.stats.earned))
        UI.mods.Text = string.format("RoadGraph loaded %s · MapPlaces loaded %s · MapConfig loaded %s · Delivery %s · Ecu %s · PathfindingModifier ในแมพ: %s",
            MOD.RoadGraph and "✓" or "✗", MOD.MapPlaces and "✓" or "✗", MOD.MapConfig and "✓" or "✗",
            (DS and HUB.deliveryRemote) and "✓" or "✗", (MOD.EcuShared and HUB.ecuRemote) and "✓" or "✗",
            NAV.modCount and tostring(NAV.modCount) or "…")
        local st = deliveryState()
        UI.cancelNote.Text = (CFGN.stopCancels and (st == "ToShop" or st == "ToHome"))
            and "STOP ALL จะยกเลิกงาน Delivery ที่รับอยู่ (เกมหักเรตติ้ง + คูลดาวน์)" or ""
    end
    RunSvc.Heartbeat:Connect(function(dt)
        pGrad.Rotation = (os.clock() * 45) % 360
        hudAcc += dt
        listAcc += dt
        if hudAcc >= 0.15 then
            hudAcc = 0
            pcall(updateHud)
        end
        if listAcc >= 4 and not NAV.running and panel.Visible then
            listAcc = 0
            pcall(function() scanTargets() renderList() end)
        end
    end)

    -- ── INIT ──
    for _, a in ipairs(workspace.Terrain:GetChildren()) do
        if a.Name == "BK_NAV_PT" then a:Destroy() end
    end
    scanTargets()
    scanModifiers()
    UI.refreshAll()
    log(string.format("NAV พร้อม · RoadGraph loaded=%s MapPlaces loaded=%s MapConfig loaded=%s DeliveryShared=%s · จุดหมาย %d",
        MOD.RoadGraph and "✓" or "✗", MOD.MapPlaces and "✓" or "✗", MOD.MapConfig and "✓" or "✗", DS and "✓" or "✗", #NAV.targets))
end)
if not navOk then
    warn("[BK NAV V13.0] init error: " .. tostring(navErr))
    pcall(function() HUB.labels.server:Set(("⚠ NAV init error: " .. tostring(navErr)):sub(1, 80)) end)
end
end

-- Navigation Module is isolated from S1–S23 and receives only explicit Hub dependencies.
task.spawn(NavigationModule, {
    LocalPlayer = LocalPlayer, RS = RS, RunService = RunService, UserInputSvc = UserInputSvc,
    CollectionService = CollectionService, netSeal = netSeal, netInvoke = netInvoke, fmt = fmt,
    getMyVehicle = getMyVehicle, STUDS_KM = STUDS_KM,
    ecuShared = ecuShared, careShared = careShared, jobShared = jobShared,
    deliveryRemote = deliveryRemote, ecuRemote = ecuRemote, remotesFolder = remotesFolder,
    State = State, AJ = AJ, AT = AT, AQ = AQ, MC = MC,
    labels = { autoFuel = lblAutoFuelState, autoRepair = lblAutoRepairState, job = lblAutoJobStatus,
               tune = lblAutoTuneStatus, server = lblServerMsg },
    setNavPanel = function(panel) BKNavPanelRef = panel end,
})


--[[
════════════════════════════════════════════════════════════════
CHANGELOG — BALL KUN HUB V13.0 ALL-IN-ONE
════════════════════════════════════════════════════════════════
1. Grouped the original 17 page declarations into four shared tabs: Home, Work, Vehicle, Map.
2. Kept the existing S1–S24 feature code; controls are grouped, not rewritten as new game capabilities.
3. Navigation panel reuses the Rayfield ScreenGui root when discoverable; it is opened from the Map tab, not from a separate floating launcher.
4. Kept NavigationModule(HUB) and its existing route validation and STOP path.
5. Preserved the existing FarmCheck read-only listener; Farm automation remains
   locked where the server challenge cannot be verified.
6. Kept the pinned Rayfield loader and its dropdown callback normalization.
7. Navigation panel is opened from the Map tab and reuses the Rayfield ScreenGui
   root when discoverable; its route controls remain a dockable panel component.
8. No anti-cheat bypass, identity spoofing, ban evasion, or ban-prevention
   guarantee is included.

════════════════════════════════════════════════════════════════
TEST REPORT — STATIC REVIEW ONLY
════════════════════════════════════════════════════════════════
PASS (static):
- Output is a full copy derived from BALL_KUN_HUB_V12_4_2.lua.
- All original page declarations are mapped into four grouped tabs.
- Navigation panel reuses a Rayfield ScreenGui root when its name contains "Rayfield"; otherwise it falls back to its own ScreenGui.
- S1–S23 section markers remain present.
- Straight-line route fallback removed.
- FarmCheckAnswer is not looked up or invoked.
- Luau syntax was normalized for a Lua parser pass; parser accepted
  the normalized source. This is not a native Luau compiler test.

NOT TESTED / NOT VERIFIED:
- The supplied 7z archive could not be extracted in this environment.
- RoadGraph, MapPlaces, MapConfig contents and actual road connectivity
  could not be runtime-inspected from the supplied Lua source files.
- No Roblox client/server session was available for in-game testing.
- Vehicle control, obstacle recovery, prompt names/activation, Delivery
  server transitions, and STOP ALL under live latency are not verified.
- Cryptographic Stamp verification is intentionally unavailable;
  Farm remains locked.
- Engine, Brake, ECU, Piston, TuneShop, and Care behavior is preserved
  from the supplied source/report but has not been re-tested in-game.
- Native Luau compilation and executor compatibility were not tested.

Do not treat this build as confirmed working in-game until tested in
the target experience with the supplied game build.
]]
