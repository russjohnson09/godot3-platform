-- Find a state byte that differs between attract and live play.
-- Phase A (F200-900): attract. Phase B: after coin+start at F950-1000.
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local screen = machine.screens[":screen"]
local field = function(n) return iop.ports[":IN0"].fields[n] end

local frames = 0
local snapshot_A = nil
emu.register_frame_done(function()
    frames = frames + 1
    if frames == 500 then
        snapshot_A = {}
        for a = 0x4e00, 0x4eff do snapshot_A[a] = mem:read_u8(a) end
        for a = 0x4c80, 0x4cff do snapshot_A[a] = mem:read_u8(a) end
        screen:snapshot("D:\\mame\\attract.png")
        print("phase A captured")
    elseif frames == 950 then field("Coin 1"):set_value(1)
    elseif frames == 1000 then field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 1050 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0)
    elseif frames == 1400 or frames == 1800 then
        screen:snapshot("D:\\mame\\play" .. frames .. ".png")
        print("== diffs at F" .. frames .. " ==")
        for a, v in pairs(snapshot_A) do
            local w = mem:read_u8(a)
            if w ~= v then
                print(string.format("  %04x: %02x -> %02x", a, v, w))
            end
        end
    end
    if frames > 1900 then machine:exit() end
end)
