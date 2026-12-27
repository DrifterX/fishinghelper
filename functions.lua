---@diagnostic disable: unused-function, undefined-global, undefined-field
local const = require("constants");
require('common');
local chat = require('chat');
local imgui = require('imgui');
local func = T{};
local colorConverter = imgui.ColorConvertU32ToFloat4;
local listOfFish = require('fish');
local bait = require('bait');
local messageEchoed = false;

local function returnKeys(theTable)
    local localTable = theTable
    if (type(theTable) == "userdata") then
        localTable = getmetatable(theTable)
    end
    local output = {
        keys = {},
        loops = 0.0
    }
    local i = 1
    for keys in pairs(localTable) do
        output.keys[i] = keys
        i = i + 1
    end
    output.loops = i
    return output
end

local function debugSlot(slot)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local rm  = AshitaCore:GetResourceManager();
    local e = inv:GetEquippedItem(slot);
    local index     = bit.band(e.Index, 0x00FF);
    local container = bit.rshift(bit.band(e.Index, 0xFF00), 8);
    local item      = inv:GetContainerItem(container, index);
    local function nameOf(id)
        local r = id and rm:GetItemById(id);
        return (r and r.Name[1]) or 'nil';
    end
    imgui.Text(string.format('slot %d  packed=0x%04X', slot, e.Index));
    imgui.Text(string.format('container=%d  index=%d', container, index));
    imgui.Text(string.format('lookup id=%s  (%s)', tostring(item and item.Id), nameOf(item and item.Id)));
    imgui.Text(string.format('13808 = %s', nameOf(13808)));
end

local function toTenths(x)
    return math.floor(x * 10 + 0.1);
end

local function returnGearId(equipId)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local equippedItem = inv:GetEquippedItem(equipId);
    if (equippedItem == nil) then
        return;
    end
    local equipedItemIndex = bit.band(equippedItem.Index, 0x00FF);
    local equippedItemContainer = bit.rshift(bit.band(equippedItem.Index, 0xFF00), 8) -- / 256;
    local itemId = inv:GetContainerItem(equippedItemContainer, equipedItemIndex);

    return itemId.Id
end

local function determinePossibleFish(fishing)
    local baitId = returnGearId(3);
    local baitInfo = bait[baitId]

    if baitInfo == nil then
        return fishing;
    end
    local function toSet(myList)
        local set = {}
        for _, object in ipairs(myList) do
            set[object] = true;
        end
        return set;
    end
    local common = toSet(baitInfo.fish or {});
    local rarely = toSet(baitInfo.fishRarely or {});

    local results = {};
    for _, fish in ipairs(listOfFish) do
        local byBait = common[fish.name] -- or rarely[fish.name];
        if byBait and fishing.Type == fish.size then
            for _, zone in ipairs(fish.zones) do
                if zone == fishing.CurrentZone then
                    results[#results + 1] = fish
                end
            end
        end
    end
    fishing.PossibleFish = results;
    return fishing;
end

local function getFishingGear()
    local fishingGear = {
        rod = nil,
        bait = nil,
        body = nil,
        hands = nil,
        legs = nil,
        feet = nil,
        bonusSkill = 0,
    };
    local fishingRodId = returnGearId(2);

    if (const.fishingGear[fishingRodId] ~= nil) then
        fishingGear.rod = const.fishingGear[fishingRodId].name;
        if (const.fishingGear[fishingRodId].name == 'Lu Shang\'s F. Rod') then
            fishingGear.bonusSkill = fishingGear.bonusSkill + 15;
        end
    end
    local baitId = returnGearId(3);
    if (bait[baitId] ~= nil) then
        fishingGear.bait = bait[baitId].name;
    end

	local bodyId = returnGearId(5);
    if (const.fishingGear[bodyId] ~= nil) then
        fishingGear.body = const.fishingGear[bodyId].name;
        fishingGear.bonusSkill = fishingGear.bonusSkill + 1;
    end
    local handId = returnGearId(6);
    if (const.fishingGear[handId] ~= nil) then
        fishingGear.hands = const.fishingGear[handId].name;
        fishingGear.bonusSkill = fishingGear.bonusSkill + 1;
    end
    local legsId = returnGearId(7);
    if (const.fishingGear[legsId] ~= nil) then
        fishingGear.legs = const.fishingGear[legsId].name;
        fishingGear.bonusSkill = fishingGear.bonusSkill + 1;
    end
    local feetId = returnGearId(8);
    if (const.fishingGear[feetId] ~= nil) then
        fishingGear.feet = const.fishingGear[feetId].name;
        fishingGear.bonusSkill = fishingGear.bonusSkill + 1;
    end

    return fishingGear;

end

local function getFishingLevel()
    local player = AshitaCore:GetMemoryManager():GetPlayer()
    if (player == nil) then
        return;
    end
    local memSkill = player:GetCraftSkill(0):GetSkill()
    --[[ if (toTenths(Config.FishingSkill) < memSkill * 10) then
        Config.FishingSkill = memSkill;
    end ]]
end


func.handlePacketIn = function(e, fishing)

    if (e.id == 0x037) then
        if (struct.unpack('B', e.data, 0x30 + 1) == 0) then
            fishing.Catching = false;
            fishing.Type = '';
            fishing.Difficulty = '';
            fishing.Breaks = 'None';
            fishing.PossibleFish = {};
        else
            fishing.Catching = true;
        end
    end
    return fishing;
end

func.handleTextIn = function(e, fishing)
    -- Types of message for hook
    if (string.match(e.message, 'Something caught the hook!!')) then -- Big fish
        fishing.Type = 'Large';
        fishing.Difficulty = 'Low';
    elseif (string.match(e.message, 'Something caught the hook!')) then
        fishing.Type = 'Small';
        fishing.Difficulty = 'Low';
    end

    if (string.match(e.message, 'Something clamps onto your line ferociously!')) then
        fishing.Type = 'Monster';
        fishing.Difficulty = 'Low';
    end

    if(string.match(e.message, 'You feel something pulling at your line')) then
        fishing.Type = 'Item';
        fishing.Difficulty = 'Low';
    end

    if (string.match(e.message, 'You have a good feeling')) then
        fishing.Breaks = 'None';
    end

    if (string.match(e.message, 'You have a bad feeling about this one.')) then
        fishing.Breaks = 'Line';
    end

    if (string.match(e.message, 'You have a terrible feeling about this one...')) then
        fishing.Breaks = 'Rod';
    end

    if (string.match(e.message, 'have enough skill to reel this one in.')) then
        fishing.Difficulty = 'High';
    end

    if (string.match(e.message, 'you are on the verge of an epic catch!')) then
        fishing.Large = true;
    end

    if (string.match(e.message, fishing.PlayerName..'\'s fishing skill rises ([%d%.]+) points.')) then
        local increaseAmount = string.match(e.message, '\'s fishing skill rises ([%d%.]+) points.');
        local newSkill = toTenths(increaseAmount) + toTenths(Config.FishingSkill);
        Config.FishingSkill = newSkill / 10;
        Settings.save();
    end

    if (string.match(e.message, fishing.PlayerName..'\'s fishing skill reaches level ([%d%.]+).')) then
        local newLevel = tonumber(string.match(e.message, fishing.PlayerName..'\'s fishing skill reaches level ([%d%.]+).'));
        if (newLevel > Config.FishingSkill) then
            Config.FishingSkill = newLevel;
            Settings.save();
        end
    end

    if (string.match(e.message, 'Your keen angler\'s senses tell you that')) then
        for idx, fish in ipairs(listOfFish) do
            if (string.match(string.lower(e.message), string.lower(fish.name)) ~= nil) then
                fishing.Type = fish.size;
                fishing.Difficulty = 'Low';
                fishing.PossibleFish = { fish };
            end
        end
    elseif (string.match(e.message, fishing.PlayerName..' caught a ')) then
        for idx, fish in ipairs(listOfFish) do
            if (string.match(string.lower(e.message), string.lower(fish.name)) ~= nil) then
                if (fishing.CaughtFish[string.lower(fish.name)] == nil) then
                    fishing.CaughtFish[string.lower(fish.name)] = {
                        name = fish.name,
                        caught = 1
                    };
                    fishing.NumberOfTypesOfFishCaught = fishing.NumberOfTypesOfFishCaught + 1;
                else
                    fishing.CaughtFish[string.lower(fish.name)].caught = fishing.CaughtFish[string.lower(fish.name)].caught + 1
                end
            end
        end
    else
        fishing = determinePossibleFish(fishing);
    end

    return fishing;

end

func.renderFishingHelper = function(fishing)
    local player = GetPlayerEntity();
    local currentZoneID = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    local currentZoneName = AshitaCore:GetResourceManager():GetString('zones.names', currentZoneID);
    fishing.CurrentZone = currentZoneName;

    local function is_empty(i)
        return next(i) == nil;
    end

    if (fishing.PlayerName == nil) then
        fishing.PlayerName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);
    end

    local defaultFont = imgui.GetFont();
    local defaultFontSize = imgui.GetFontSize();
    -- local bodyId = returnGearId(5);

    local windowHeight = 65;
    if (fishing.Catching == true) and (fishing.Type ~= '') then
        if (fishing.Type == 'Monster') then
            windowHeight = windowHeight + 85;
        else
            windowHeight = windowHeight + 100;
        end
    end
    if (bodyId ~= nil) then
        windowHeight = windowHeight + 15;
    end

    if (fishing.NumberOfTypesOfFishCaught > 0) then
        windowHeight = windowHeight + 8 + (fishing.NumberOfTypesOfFishCaught * 15);
    end

    if (player == nil) then
        return fishing;
    end

    getFishingLevel();

    local fishingGear = getFishingGear();
    local equippedBait
    if (fishingGear.bait ~= nil) then
        equippedBait = fishingGear.bait;
    else
        equippedBait = 'None'
    end

    if (fishing.Catching == true) or (Config.AlwaysDisplay == true) then
        local textColor = {};
        local windowSizeModifier = 245;
        local possibleFishString = 'Possible fish: '
        if (#fishing.PossibleFish > 0) then
            local i = 0
            for _, fish in ipairs(fishing.PossibleFish) do
                if i == 0 then
                    possibleFishString = possibleFishString..fish.name..'('..fish.skillcap..')'
                else
                    possibleFishString = possibleFishString..', '..fish.name..'('..fish.skillcap..')'
                end
            i = i + 1;
            end
            if imgui.CalcTextSize(possibleFishString) > 245 then
                windowSizeModifier = imgui.CalcTextSize(possibleFishString) + 15;
            end
        else
            windowSizeModifier = 245;
        end
        if (fishing.Type == 'Monster') or (fishing.Difficulty == 'High') or (fishing.Breaks ~= 'None') then
            textColor = {colorConverter(250), colorConverter(15), colorConverter(15), 1.0};
        elseif (fishing.Type == 'Fish') then
            textColor = {colorConverter(36), colorConverter(252), colorConverter(3), 1.0};
        elseif (fishing.Type == 'Large') then
            textColor = {colorConverter(36), colorConverter(252), colorConverter(3), 1.0};
        elseif (fishing.Type == 'Small') then
            textColor = {colorConverter(36), colorConverter(252), colorConverter(3), 1.0};
        elseif (fishing.Type == 'Item') then
            textColor = {colorConverter(255), colorConverter(255), colorConverter(0), 1.0};
        end
        imgui.SetNextWindowBgAlpha(0.9);
        imgui.PushStyleColor(ImGuiCol_WindowBg, const.colors.windowBackground);
	    imgui.PushStyleColor(ImGuiCol_Border, const.colors.windowBorder);
	    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, const.windowBorderSize);
        local windowSize = {windowSizeModifier, windowHeight};
        imgui.SetNextWindowSize(windowSize, ImGuiCond_Always);
        if (imgui.Begin('fishing', true, bit.bor(ImGuiWindowFlags_NoDecoration))) then
            if (fishing.Catching == true) and (fishing.Type ~= '') then
                imgui.PushFont(defaultFont, defaultFontSize * 1.5);
                imgui.TextColored(textColor, "Type: "..fishing.Type);
                imgui.TextColored(textColor, "Difficulty: "..fishing.Difficulty);
                imgui.TextColored(textColor, "Possible break: "..fishing.Breaks);
                imgui.PopFont();

                if (fishing.Type ~= 'Monster') then
                    imgui.PushFont(defaultFont, defaultFontSize);
                    local trackingString = 'Possible fish:  ';
                    imgui.Text(trackingString);
                    local i = 0;
                    for _, fish in ipairs(fishing.PossibleFish) do
                        imgui.SameLine();
                        imgui.SetCursorPosX(imgui.CalcTextSize(trackingString) - 1);
                        if (fish.skillcap <= Config.FishingSkill) then
                            textColor = {colorConverter(127), colorConverter(127), colorConverter(127), 1.0}
                        elseif (fish.skillcap > Config.FishingSkill) and (fish.skillcap <= Config.FishingSkill + 10) then
                            textColor = {colorConverter(255), colorConverter(255), colorConverter(0), 1.0};
                        elseif (fish.skillcap > Config.FishingSkill + 10 ) and (fish.skillcap <= Config.FishingSkill + 15) then
                            textColor = {colorConverter(36), colorConverter(252), colorConverter(3), 1.0};
                        else
                            textColor = {colorConverter(250), colorConverter(15), colorConverter(15), 1.0};
                        end
                        if i == 0 then
                            trackingString = trackingString..fish.name..'('..fish.skillcap..')'
                            imgui.TextColored(textColor, fish.name..'('..fish.skillcap..')');
                        else
                            imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize(trackingString));
                            imgui.Text(',')
                            imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize(trackingString..', '));
                            trackingString = trackingString..', '..fish.name..'('..fish.skillcap..')'
                            imgui.TextColored(textColor,fish.name..'('..fish.skillcap..')');
                            -- imgui.SetCursorPosX(imgui.CalcTextSize(fish.name..'('..fish.skillcap..')'))
                        end
                        i = i + 1;
                    end
                    imgui.PopFont();
                end
                -- imgui.TextColored(textColor, possibleFishString);
                imgui.Separator();
            end
            imgui.Text("Current Fishing Skill: "..string.format('%.1f', Config.FishingSkill).." (+"..fishingGear.bonusSkill..")");
            imgui.Text("Current zone: "..fishing.CurrentZone);
            imgui.Text("Equipped bait: "..equippedBait);
            if (fishing.NumberOfTypesOfFishCaught > 0) then
                imgui.Separator();
                for fish in pairs(fishing.CaughtFish) do
                    imgui.Text(fishing.CaughtFish[fish].name..": "..fishing.CaughtFish[fish].caught);
                end
            end
            -- imgui.Text('  bodyId: '..bodyId)
        end
        imgui.PopStyleVar();
	    imgui.PopStyleColor(2);
        imgui.End();
    end
    return fishing;
end

return func