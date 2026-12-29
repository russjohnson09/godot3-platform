-- Scan 0x4c00-0x4fff for bytes that move like pac: coin, start, then
-- during live play hold Right, and report addresses whose values
-- change steadily in one direction.
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local field = function(n) return iop.ports[":IN0"].fields[n] end

local frames = 0
local snap = nil
local deltas = {}
emu.register_frame_done(function()
    frames = frames + 1
    if frames == 30 then field("Coin 1"):set_value(1)
    elseif frames == 60 then field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 90 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0) end
    if frames >= 1100 and frames <= 1100 + 1200 then
        field("P1 Right"):set_value(1)
        if frames % 30 == 0 then
            for a = 0x4c00, 0x4fff do
                local v = mem:read_u8(a)
                if snap and snap[a] ~= v then
                    deltas[a] = (deltas[a] or 0) + 1
                end
                if not snap then snap = {} end
                snap[a] = v
            end
        end
    end
    if frames == 2300 then
        for a, c in pairs(deltas) do
            if c >= 30 then
                print(string.format("ADDR %04x changed %d times last=%02x", a, c, snap[a]))
            end
        end
        machine:exit()
    end
end)
