---@diagnostic disable: unused-function, undefined-global
--[[
* Addons - Copyright (c) 2021 Ashita Development Team
* Contact: https://www.ashitaxi.com/
* Contact: https://discord.gg/Ashita
*
* This file is part of Ashita.
*
* Ashita is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* Ashita is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with Ashita.  If not, see <https://www.gnu.org/licenses/>.
--]]

addon.name      = 'fishinghelper';
addon.author    = 'Drakeson';
addon.version   = '1.0';
addon.desc      = 'Displays remaining shadows and CD for Utsusemi.';
addon.link      = 'https://ashitaxi.com/';

require('common');
Settings = require('settings');
local imgui     = require('imgui');
local fonts     = require('fonts');
local func      = require('functions');

local defaultConfig = {
    AlwaysOn = false,
    FishingSkill = 0.0,
}

Config = Settings.load(defaultConfig);

local fishing = T{
    Type = '',
    Catching = false,
    Breaks = 'None',
    Difficulty = 'Low',
    CaughtFish = {},
    NumberOfTypesOfFishCaught = 0.0,
    CurrentZone = '',
    CurrentRodSize = 'Small',
    CurrentBaitId = 0.0,
    PossibleFish = {},
    PlayerName = nil,
}

ashita.events.register('load', 'load_cb', function ()

end);

ashita.events.register('unload', 'unload_cb', function ()
    Settings.save();
end);


ashita.events.register('command', 'command_cb', function (e)
    local args = e.command:args();
    if (#args == 0 or not args[1]:any('/fishinghelper')) then
        return;
    end
    if (args[2] == 'alwaysdisplay') then
        if (Config.AlwaysDisplay == true) then
            Config.AlwaysDisplay = false;
        else
            Config.AlwaysDisplay = true;
        end
    end
end)

ashita.events.register('packet_in', 'fishing_handlepacket', function(e)

    fishing = func.handlePacketIn(e, fishing)

end)

ashita.events.register('text_in', 'fishing_HandleText', function (e)

    if (e.injected == true) then
        return;
    end

	fishing = func.handleTextIn(e, fishing);

end);

--------------------------------------------------------------------
--[[
* event: d3d_present
* desc : Event called when the Direct3D device is presenting a scene.
--]]
ashita.events.register('d3d_present', 'present_cb', function ()

	fishing = func.renderFishingHelper(fishing);
end);