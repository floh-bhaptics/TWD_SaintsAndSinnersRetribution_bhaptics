-- TWD_SaintsAndSinnersRetribution_bhaptics
-- UE4SS Lua mod for The Walking Dead: Saints & Sinners - Chapter 2: Retribution
-- Triggers haptic feedback on bHaptics devices via bhaptics_wrapper.dll
--
-- The hooks and effect choices come from Astienth's original mod
-- (https://github.com/Astienth/TWDSS_Retribution_bhaptics_protube).
-- This version talks to the bHaptics SDK directly instead of sending UDP
-- messages to a separate Python server, and it registers the hooks only once
-- the game has loaded the blueprints.

local APP_ID  = "6b26f508454db579824c80ce"
local API_KEY = "XYmlSXScQs7H55qUS76D"

local MOD_VERSION      = "0.1.0"  -- keep in sync with the release tag (v0.1.0)
local MOD_TAG          = "[TWD_Retribution_bhaptics] "
local DEBUG            = true     -- true: log every hook and effect. Set to false for a release!

local POLL_INTERVAL_MS = 2000   -- how often we look for the player / newly loaded blueprints
local HEARTBEAT_MS     = 1000   -- low-health heartbeat interval
local CHAINSAW_MS      = 200    -- chainsaw vibration interval

local LOW_HEALTH       = 35     -- heartbeat below this health value (Astien's value)
local RECOIL_OFF_HAND  = 0.6    -- recoil intensity on the supporting hand
local CHAINSAW_IDLE    = 0.4    -- motor running
local CHAINSAW_CUTTING = 1.0    -- throttle pressed
local BANDAGE_STEP     = 25     -- one pulse per this many winding updates

-- ─── Logging ──────────────────────────────────────────────────────────────────

local function Log(msg)
    print(MOD_TAG .. tostring(msg) .. "\n")
end

local function Debug(fmt, ...)
    if DEBUG then Log(string.format(fmt, ...)) end
end

local reportedErrors = {}
local function LogOnce(msg)
    if reportedErrors[msg] then return end
    reportedErrors[msg] = true
    Log(msg)
end

-- ─── Load wrapper ─────────────────────────────────────────────────────────────

local ok, bhaptics = pcall(require, "bhaptics_wrapper")
if not ok then
    Log("ERROR: Could not load bhaptics_wrapper.dll")
    Log(tostring(bhaptics))
    return
end

-- ─── bHaptics play helpers ────────────────────────────────────────────────────
-- Event names are lower case, exactly as in the developer portal.

-- Always plays, even if the same event is still running (recoil, hits)
local function Effect(eventName, intensity, angleX)
    intensity = intensity or 1.0
    angleX    = (angleX or 0.0) % 360
    Debug("Effect %s (intensity %.2f, angle %.0f)", eventName, intensity, angleX)
    local reqId = bhaptics.play_param(eventName, 0, intensity, 1.0, angleX, 0.0)
    if type(reqId) == "number" and reqId < 0 then
        LogOnce("Could not play '" .. eventName .. "' - does the event exist in the developer portal?")
    end
end

-- Skipped while the same event is still running, like in Astien's server
local function EffectOnce(eventName, intensity, angleX)
    if bhaptics.is_playing_by_event_id(eventName) then return end
    Effect(eventName, intensity, angleX)
end

-- Arm and vest on one side ("l" or "r")
local function ArmAndVest(side, intensity)
    Effect("recoilarm_"  .. side, intensity)
    Effect("recoilvest_" .. side, intensity)
end

-- ─── Connect to bHaptics Player ───────────────────────────────────────────────

local function Connect()
    local initOk, initErr = bhaptics.registry_and_init(API_KEY, APP_ID, "{}")
    if not initOk then
        Log("ERROR: Init failed: " .. tostring(initErr))
        return
    end
    Log("Connected.")
    ExecuteWithDelay(500, function() Effect("heartbeat") end)
end

if bhaptics.is_player_installed() and not bhaptics.is_player_running() then
    Log("bHaptics Player not running, launching it...")
    bhaptics.launch_player(true)
    ExecuteWithDelay(3000, Connect)
else
    Connect()
end

-- ─── General helpers ──────────────────────────────────────────────────────────

-- True if the same key was used less than ms ago
local lastUse = {}
local function Throttled(key, ms)
    local now = os.clock() * 1000
    if lastUse[key] and now - lastUse[key] < ms then return true end
    lastUse[key] = now
    return false
end

local function IsValid(obj)
    if obj == nil then return false end
    local ran, valid = pcall(function() return obj:IsValid() end)
    return ran and valid == true
end

-- Value of a hook parameter, nil if it can't be read
local function Get(param)
    if param == nil then return nil end
    local ran, value = pcall(function() return param:get() end)
    if ran then return value end
    return nil
end

-- Object property, nil if it isn't a valid object
local function Prop(obj, name)
    local ran, value = pcall(function() return obj[name] end)
    if ran and IsValid(value) then return value end
    return nil
end

-- Full path of an object without the class name in front
local function PathOf(obj)
    if not IsValid(obj) then return nil end
    local ran, name = pcall(function() return obj:GetFullName() end)
    if not ran or type(name) ~= "string" then return nil end
    return name:match("^%S+%s+(.+)$") or name
end

-- ─── Player ───────────────────────────────────────────────────────────────────
-- Only object paths are kept between frames, never the objects themselves: a
-- stale object reference can crash the game after a level change.

local playerPath       = nil
local health           = nil    -- last value from OnHealthUpdated, nil = not known yet
local lastDamageId     = nil
local bandageCount     = 0
local chainsawPath     = nil    -- chainsaw with a running motor
local chainsawThrottle = false

local function Player()
    if playerPath == nil then return nil end
    local player = StaticFindObject(playerPath)
    return IsValid(player) and player or nil
end

-- ─── Hands ────────────────────────────────────────────────────────────────────
-- Every weapon knows which hands hold it (SDIHeldActor), so there is no need to
-- remember who grabbed what. That also works with a weapon in each hand.

local SIDES = { [0] = "l", [1] = "r" }   -- EControllerHand

local function HandSide(hand)
    if not IsValid(hand) then return nil end
    return SIDES[hand:GetControllerHand()]
end

-- Returns primary side, supporting side ("l", "r" or nil).
-- Both are nil if the player doesn't hold the item (enemies, thrown weapons).
local function HoldingSides(item)
    if not IsValid(item) then return nil, nil end
    local ran, primary, secondary = pcall(function()
        if not item:IsHeldByPlayer() then return nil, nil end
        return HandSide(item:GetPrimaryHeldHand()), HandSide(item:GetSecondaryHeldHand())
    end)
    if not ran then
        -- Better an effect on both sides than none at all
        LogOnce("Could not read the weapon hand: " .. tostring(primary))
        return "r", "l"
    end
    if primary == nil then primary, secondary = secondary, nil end
    if primary == secondary then secondary = nil end
    return primary, secondary
end

-- ─── Damage direction ─────────────────────────────────────────────────────────

local function Location(actor)
    local v = actor:K2_GetActorLocation()
    return v.X, v.Y
end

-- The camera follows the headset, the player's capsule might not
local function PlayerYaw(player)
    local ran, yaw = pcall(function()
        return player.Controller.PlayerCameraManager:GetCameraRotation().Yaw
    end)
    if ran and type(yaw) == "number" then return yaw end
    return player:K2_GetActorRotation().Yaw
end

-- bHaptics angle (0..360) of whoever damaged the player last, nil if unknown.
-- The game keeps the last damage in RepDamageTakenData.
local function DamageAngle(player)
    local ran, result = pcall(function()
        local data = player.RepDamageTakenData
        local id = tostring(data.DamageID) .. "/" .. tostring(data.Timestamp)
        if id == lastDamageId then return nil end   -- still the previous hit
        lastDamageId = id

        local source = Prop(data, "InstigatorPawn") or Prop(data, "DamageCauser")
        if source == nil or PathOf(source) == playerPath then return nil end
        local px, py = Location(player)
        local sx, sy = Location(source)
        if px == sx and py == sy then return nil end
        local delta = math.deg(math.atan(sy - py, sx - px)) - PlayerYaw(player)
        return (360 - delta) % 360
    end)
    if not ran then
        LogOnce("Could not read the damage direction: " .. tostring(result))
        return nil
    end
    return result
end

-- ─── Player callbacks ─────────────────────────────────────────────────────────

local function OnPlayerDamaged(Context)
    local angle = DamageAngle(Get(Context))
    if angle == nil then Debug("Damage without a known direction") end
    EffectOnce("impact", 1.0, angle or 0)
    EffectOnce("explosionface")
end

local function OnHealthUpdated(Context, PrevHealth, NewHealth)
    local value = Get(NewHealth)
    if type(value) ~= "number" then return end
    if value ~= health then Debug("Health %.1f", value) end
    health = value
end

local function OnCharacterDeath()
    health = 0
    Effect("death")
    Effect("explosionface")
end

local function OnLanded()
    EffectOnce("landafterjump")
end

-- ETWDCharacterGrappleLocation: where on the player's body the attacker holds on
local GRAPPLE = {
    [0] = { "attachknife_l", "attachknife_r", "bladehit", "shotvisor" },   -- Unknown
    [1] = { "bladehit", "shotvisor" },                                     -- Head
    [2] = { "attachknife_l" },                                             -- LeftArm
    [3] = { "attachknife_r" },                                             -- RightArm
    [4] = { "attachknife_l", "attachknife_r" },                            -- BothArms
    [5] = { "bladehit", "shotvisor" },                                     -- Neck
    [6] = { "attachknife_l", "attachknife_r", "bladehit" },                -- Front
    [7] = { "attachknife_l", "attachknife_r", "bladehit", angle = 180 },   -- Back
}

local function OnGrapple(action)
    return function(Context, Attacker, GrappleLocation)
        local location = Get(GrappleLocation)
        Debug("Grapple %s, location %s", action, tostring(location))
        local effects = GRAPPLE[location] or GRAPPLE[0]
        for _, name in ipairs(effects) do
            EffectOnce(name, 1.0, effects.angle)
        end
    end
end

-- ─── Backpack, food, bandages ─────────────────────────────────────────────────

local function OnBackpackShow()    EffectOnce("backpackretrieve") end
local function OnBackpackRelease() EffectOnce("backpackstore") end
local function OnConsumed()        EffectOnce("heal") end

-- Felt on the hand that winds the bandage, not on the bandaged one
local function BandagePulse(Context)
    local attachSide = HandSide(Prop(Get(Context), "BandageAttachHand"))
    if attachSide == nil then return end
    ArmAndVest(attachSide == "r" and "l" or "r", 0.75)
end

local function OnBandageAttach(Context)
    bandageCount = 0
    BandagePulse(Context)
end

local function OnBandageWinding(Context)
    bandageCount = bandageCount + 1
    if bandageCount % BANDAGE_STEP == 0 then BandagePulse(Context) end
end

local function OnBandageFinished()
    bandageCount = 0
    EffectOnce("heal")
end

-- ─── Weapons ──────────────────────────────────────────────────────────────────

-- Called by the blueprint hooks and by the native one, so the same shot can
-- arrive twice. The fastest guns fire about every 70 ms.
local function OnGunFired(Context)
    local gun = Get(Context)
    local primary, secondary = HoldingSides(gun)
    if primary == nil then return end
    local path = PathOf(gun) or "gun"
    if Throttled(path, 40) then return end
    Debug("Shot: %s", path)
    ArmAndVest(primary)
    if secondary ~= nil then ArmAndVest(secondary, RECOIL_OFF_HAND) end
end

-- A stab reports a hit as well, so don't play both
local function OnMelee(action)
    return function(Context)
        local primary, secondary = HoldingSides(Get(Context))
        if primary == nil or Throttled("melee_" .. primary, 100) then return end
        Debug("Melee %s", action)
        ArmAndVest(primary)
        if secondary ~= nil then ArmAndVest(secondary, RECOIL_OFF_HAND) end
    end
end

local function OnChainsawOn(Context)
    chainsawPath = PathOf(Get(Context))
end

local function OnChainsawOff()
    chainsawPath, chainsawThrottle = nil, false
end

local function OnThrottlePressed()  chainsawThrottle = true end
local function OnThrottleReleased() chainsawThrottle = false end

-- ─── Hook list ────────────────────────────────────────────────────────────────
-- Blueprint paths from Astien's mod. Each hook is registered as soon as its
-- class is loaded; many weapons only load when they are first needed.

local PLAYER  = "/Game/Blueprints/Player/BP_BaseVR3PlayerCharacter.BP_BaseVR3PlayerCharacter_C:"
local BACKPK  = "/Game/Blueprints/Player/BP_Backpack.BP_Backpack_C:"
local WEAPONS = "/Game/Blueprints/Interactables/Weapons/"
local SAW     = WEAPONS .. "Melee/BP_Melee_Chainsaw.BP_Melee_Chainsaw_C:"
local MELEE   = WEAPONS .. "Melee/BP_Melee_Weapon_Base.BP_Melee_Weapon_Base_C:"
local BANDAGE = "/Game/Blueprints/Interactables/Props/BP_Bandages.BP_Bandages_C:"
local LOOT    = "/Game/Blueprints/Interactables/Loot/"

local HOOKS = {
    -- Player
    { PLAYER .. "OnPlayerDamaged",             OnPlayerDamaged },
    { PLAYER .. "OnHealthUpdated",             OnHealthUpdated },
    { PLAYER .. "OnCharacterDeath",            OnCharacterDeath },
    { PLAYER .. "OnLanded",                    OnLanded },
    { PLAYER .. "OnGrappleGrabbedByAttacker",  OnGrapple("grabbed") },
    { PLAYER .. "OnGrappleReleasedByAttacker", OnGrapple("released") },

    -- Backpack
    { BACKPK .. "OnShow",        OnBackpackShow },
    { BACKPK .. "OnGripRelease", OnBackpackRelease },

    -- Guns
    { WEAPONS .. "45Revolver/BP_45Revolver.BP_45Revolver_C:ModeFiredRound",                         OnGunFired },
    { WEAPONS .. "Beretta_M9/BP_Beretta_M9.BP_Beretta_M9_C:ModeFiredRound",                         OnGunFired },
    { WEAPONS .. "BoltActionRifle/BP_BoltActionRifle.BP_BoltActionRifle_C:ModeFiredRound",          OnGunFired },
    { WEAPONS .. "DoubleBarrelShotgun/BP_DoubleBarrelShotgun.BP_DoubleBarrelShotgun_C:ModeFiredRound", OnGunFired },
    { WEAPONS .. "Benelli_SuperNova/BP_Benelli_SuperNova.BP_Benelli_SuperNova_C:ModeFiredRound",    OnGunFired },
    { WEAPONS .. "GrenadeLauncher/BP_GrenadeLauncher.BP_GrenadeLauncher_C:ModeFiredRound",          OnGunFired },
    { WEAPONS .. "LeverActionRifle/BP_LeverActionRifle.BP_LeverActionRifle_C:ModeFiredRound",       OnGunFired },
    { WEAPONS .. "M416/BP_M416.BP_M416_C:ModeFiredRound",                                           OnGunFired },
    { WEAPONS .. "SawedOff/BP_SawedOff_LowEnd_Crafted.BP_SawedOff_LowEnd_Crafted_C:ModeFiredRound", OnGunFired },
    { WEAPONS .. "SMG/BP_SMG_Crafted.BP_SMG_Crafted_C:ModeFiredRound",                              OnGunFired },
    -- Base class in the game's C++ code: meant to catch guns that aren't listed above
    { "/Script/SDIVRPlayerPlugin.SDIWeaponFirearm:ModeFiredRound",                                  OnGunFired },

    -- Melee
    { MELEE .. "BloodyWeaponOnWeaponHit", OnMelee("hit") },
    { MELEE .. "StartStab",               OnMelee("stab") },
    { MELEE .. "OnWeaponRemovedFromStab", OnMelee("pulled out") },

    -- Chainsaw
    { SAW .. "MotorOn",          OnChainsawOn },
    { SAW .. "MotorOff",         OnChainsawOff },
    { SAW .. "ThrottlePressed",  OnThrottlePressed },
    { SAW .. "ThrottleReleased", OnThrottleReleased },

    -- Food, medicine, bandages
    { LOOT .. "BP_Food_Base.BP_Food_Base_C:FinishConsume",         OnConsumed },
    { LOOT .. "BP_Medicine_Base.BP_Medicine_Base_C:FinishConsume", OnConsumed },
    { BANDAGE .. "AttachBandage",        OnBandageAttach },
    { BANDAGE .. "UpdateBandageWinding", OnBandageWinding },
    { BANDAGE .. "FinishBandage",        OnBandageFinished },
}

-- ─── Deferred hook registration ───────────────────────────────────────────────
-- Nothing is hooked at startup. A poll loop waits until the player exists, then
-- registers every hook whose class is loaded. Classes that load later are picked
-- up on a later pass.
-- Every hook is registered only once: UE4SS finds blueprint hooks by the
-- function's full name, so they keep working when a level change reloads the
-- class. Registering them again would call every callback twice.

local registered = {}   -- path -> true
local failed     = {}   -- path -> class address at the time registration failed

local function ObjectAddress(obj)
    local ran, addr = pcall(function() return obj:GetAddress() end)
    if ran and addr ~= nil then return addr end
    return 1   -- unknown: treat the class as unchanged
end

-- Errors in a callback are logged once. Never returns a value, because UE4SS
-- would use it as the return value of the hooked function.
local function Safe(path, callback)
    return function(...)
        local ran, err = pcall(callback, ...)
        if not ran then LogOnce("Error in hook " .. path .. ": " .. tostring(err)) end
    end
end

local function RegisterAvailableHooks()
    local added = 0
    for _, entry in ipairs(HOOKS) do
        local path, callback = entry[1], entry[2]
        if not registered[path] then
            local cls = StaticFindObject(path:match("^(.-):"))
            if IsValid(cls) then
                local addr = ObjectAddress(cls)
                if failed[path] ~= addr then
                    local ran, err = pcall(RegisterHook, path, Safe(path, callback))
                    if ran then
                        registered[path] = true
                        failed[path] = nil
                        added = added + 1
                        Debug("Hooked %s", path)
                    else
                        failed[path] = addr
                        Log("Hook failed: " .. path .. " (" .. tostring(err) .. ")")
                    end
                end
            end
        end
    end
    if added > 0 then
        local total = 0
        for _ in pairs(registered) do total = total + 1 end
        Log("Registered " .. added .. " new hooks (" .. total .. "/" .. #HOOKS .. " active).")
    end
end

local function UpdatePlayer()
    if Player() ~= nil then return true end

    local player = FindFirstOf("BP_BaseVR3PlayerCharacter_C")
    if not IsValid(player) then player = FindFirstOf("TWDPlayerCharacter") end
    local path = PathOf(player)
    if path == playerPath then return path ~= nil end

    playerPath   = path
    health       = nil
    lastDamageId = nil
    bandageCount = 0
    chainsawPath, chainsawThrottle = nil, false
    if path == nil then
        Debug("Player gone, waiting for the next one.")
        return false
    end
    Debug("Player found: %s", path)
    return true
end

-- ─── Loops ────────────────────────────────────────────────────────────────────

local function PollTick()
    if UpdatePlayer() then RegisterAvailableHooks() end
end

local function HeartbeatTick()
    if health ~= nil and health > 0 and health < LOW_HEALTH and Player() ~= nil then
        EffectOnce("heartbeat")
    end
end

-- Only vibrates on the hands that hold the saw, and stops when it is put away
local function ChainsawTick()
    if chainsawPath == nil then return end
    local saw = StaticFindObject(chainsawPath)
    if not IsValid(saw) then
        chainsawPath, chainsawThrottle = nil, false
        return
    end
    local intensity = chainsawThrottle and CHAINSAW_CUTTING or CHAINSAW_IDLE
    local primary, secondary = HoldingSides(saw)
    if primary   ~= nil then ArmAndVest(primary,   intensity) end
    if secondary ~= nil then ArmAndVest(secondary, intensity) end
end

local function Loop(name, intervalMs, tick)
    LoopAsync(intervalMs, function()
        ExecuteInGameThread(function()
            local ran, err = pcall(tick)
            if not ran then LogOnce(name .. " failed: " .. tostring(err)) end
        end)
        return false
    end)
end

Loop("Poll",      POLL_INTERVAL_MS, PollTick)
Loop("Heartbeat", HEARTBEAT_MS,     HeartbeatTick)
Loop("Chainsaw",  CHAINSAW_MS,      ChainsawTick)

Log("Version " .. MOD_VERSION .. " loaded" .. (DEBUG and " (debug logging on)" or "") .. ", waiting for the player...")
