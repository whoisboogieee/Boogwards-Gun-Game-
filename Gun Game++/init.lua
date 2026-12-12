local groups = {}
local baseNames = {}
local prefixes = {}

local lastWeapon = nil

local toastText =""
local toastUntil = 0

local IDWeapon = nil
local whenEquip = 0

local KillCount = 0
local ReceivedAmmo = 10

local function showToast(text)
    toastText = text
    toastUntil = os.clock() + 4
end

registerForEvent("onDraw", function()
    if os.clock() < toastUntil then
        ImGui.SetNextWindowPos(20, 20)
        ImGui.Begin("GunGameToast", ImGuiWindowFlags.NoTitleBar + ImGuiWindowFlags.AlwaysAutoResize + ImGuiWindowFlags.NoMove + ImGuiWindowFlags.NoInputs)
        ImGui.Text(toastText)
        ImGui.End()
    end
end)

local function matchesPrefix(id)
    for _, word in ipairs(prefixes) do
        if string.sub(id, 1, #word) == word then return word
        end
    end
    return false
end

local function isUsable(id)
    if string.sub(id, 1, 13) ~= "Items.Preset_" and not matchesPrefix(id) then return false end
    local banned = { "Left_Hand", "Default_Left", "Psycho", "Preset_Base", "Cutscene", "_Shop", "_Pickup", "_Prop", "_Off" }
    for _, word in ipairs(banned) do
        if string.find(id, word, 1, true) then return false end
    end
    return true
end

local function  loadExtraWeapons()
    local file = io.open("mod_prefixes.txt", "r")
    if not file then return end
    for line in file:lines() do
        local clean = string.match(line, "^%s*(.-)%s*$")
        if clean ~= "" then
            table.insert(prefixes, clean)
        end
    end
    file:close()
    print("Loaded " .. #prefixes .. " prefixes")
end

local function buildWeaponList()
    local records = TweakDB:GetRecords("gamedataWeaponItem_Record")
    for _, record in ipairs(records) do
        local id = record:GetID().value
        if isUsable(id) then
            local base = string.match(id, "^Items%.Preset_([^_]+)") or matchesPrefix(id)
            if base then
                if not groups[base] then
                    groups[base] = {}
                    table.insert(baseNames, base)
                end
                table.insert(groups[base], id)
            end
        end
    end
end

local function giveAmmo()
    KillCount = KillCount + 1
    if KillCount >= ReceivedAmmo then
        local AmmoType = {"Ammo.HandgunAmmo", "Ammo.RifleAmmo", "Ammo.ShotgunAmmo", "Ammo.SniperRifleAmmo"}
        for _, bullets in ipairs(AmmoType) do
            Game.AddToInventory(bullets, 1000)
        end
        KillCount = 0
    end
end

local function getRandomWeapon()
    if #baseNames == 0 then buildWeaponList () end
    if #baseNames == 0 then return nil end
    local pick = nil
    for attempt = 1, 10 do
        local base = baseNames[math.random(1, #baseNames)]
        local variants = groups[base]
        pick = variants[math.random(1, #variants)]
        if pick ~= lastWeapon then break end
    end
    lastWeapon = pick
    return pick
end

local function removeWeapon(weaponId)
    if weaponId then
        Game.GetTransactionSystem():RemoveItemByTDBID(Game.GetPlayer(), TweakDBID.new(weaponId), 1)
    end
end

local function unequipHeld()
    local ESPD = Game.GetScriptableSystemsContainer():Get('EquipmentSystem'):GetPlayerData(Game.GetPlayer())
    local HELD = ESPD:GetItemInEquipSlot(gamedataEquipmentArea.Weapon, 0)
    ESPD:UnequipItem(HELD)
end

local function equipWeapon(w)
    local ESPD = Game.GetScriptableSystemsContainer():Get('EquipmentSystem'):GetPlayerData(Game.GetPlayer())
    local ok, items = Game.GetTransactionSystem():GetItemList(Game.GetPlayer())
    local FOUND = nil 
        for _, it in ipairs(items) do if TDBID.ToStringDEBUG(it:GetID().id) == w then FOUND = it:GetID() end
    end
    if FOUND then 
        ESPD:EquipItem(FOUND)
    end
end

registerForEvent("onUpdate", function()
    if IDWeapon and os.clock() >= whenEquip then
        equipWeapon(IDWeapon)
        IDWeapon = nil
    end
end)

local function giveNewWeapon()
    removeWeapon(lastWeapon)
    unequipHeld()
    local id = getRandomWeapon()
    if id then
        Game.AddToInventory(id, 1)
        IDWeapon = id
        whenEquip = os.clock() + 0.3
        giveAmmo()
        print("Gave " .. id)
        showToast("New weapon: " .. (Game.GetLocalizedTextByKey(TweakDB:GetRecord(id):DisplayName())))
    end
end

local function onNpcDeath(this, evt)
    if not IsDefined(evt.instigator) or not evt.instigator:IsPlayer() then return end
    giveNewWeapon()
end

registerForEvent("onInit", function()
    print("Gun Game++ loaded")
    loadExtraWeapons()
math.randomseed(os.time())

ObserveAfter('NPCPuppet', 'OnDeath', onNpcDeath)
end)

registerHotkey("giveRandomWeapon", "Give random weapon", function()
    giveNewWeapon()
end)

registerHotkey("dumpAll", "Dump ALL weapon records", function()
    local records = TweakDB:GetRecords("gamedataWeaponItem_Record")
    local file = io.open("weapons.txt", "w")
    local count = 0
    for _, record in ipairs(records) do
        local id = record:GetID().value
            file:write(id .. "\n")
            count = count + 1 
    end

    file:close()
        print("Saved " .. count .. " dumped weapons")
end)

registerHotkey("listWeapons", "Save weapon list to file", function()
    local records = TweakDB:GetRecords("gamedataWeaponItem_Record")
    local file = io.open("weapons_filtered.txt", "w")
    local extrafile = io.open("extra_loaded.txt", "w")
    local count = 0
    local extracount = 0
    for _, record in ipairs(records) do
        local id = record:GetID().value
        if isUsable(id) then
            file:write(id .. "\n")
            count = count + 1 
            if matchesPrefix(id) then
                extrafile:write(id .. "\n")
                extracount = extracount + 1
            end
        end
    end
    file:close()
    extrafile:close()
    print("Saved " .. count .. " usable weapons")
    print("Saved " .. extracount .. " usable modded weapons")
end)
