-- Dump decoded actor positions each 15 frames during play
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local field = function(n) return iop.ports[":IN0"].fields[n] end

local function pos(slot)  -- slot 0=pac, 1..4=ghosts; addr = 0x4c32 + slot*2
    local xr = mem:read_u8(0x4c32 + slot*2)
    local yr = mem:read_u8(0x4c32 + slot*2 + 1)
    return 264 - xr, 304 - yr
end

local frames = 0
emu.register_frame_done(function()
    frames = frames + 1
    if frames == 30 then field("Coin 1"):set_value(1)
    elseif frames == 60 then field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 90 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0) end
    if frames >= 1150 then field("P1 Right"):set_value(1) end
    if frames >= 1150 and frames <= 1600 and frames % 15 == 0 then
        local out = string.format("F%d ", frames)
        for s = 0, 4 do
            local x, y = pos(s)
            out = out .. string.format("(%d,%d) ", x, y)
        end
        print(out)
    end
    if frames > 1610 then machine:exit() end
end)
