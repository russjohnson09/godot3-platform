-- Discovery: enumerate ioport fields + dump sprite-position regs.
local machine = manager.machine

local iop = machine.ioport
for tag, port in pairs(iop.ports) do
    for name, field in pairs(port.fields) do
        print("PORT " .. tag .. " FIELD " .. name)
    end
end

local cpu = machine.devices[":maincpu"]
local mem = cpu.spaces["program"]

local frames = 0
emu.register_frame_done(function()
    frames = frames + 1
    if frames % 60 == 0 then
        local s = ""
        for a = 0x5060, 0x506f do
            s = s .. string.format("%02x ", mem:read_u8(a))
        end
        print(string.format("frame %d sprites: %s", frames, s))
    end
    if frames > 900 then
        machine:exit()
    end
end)
