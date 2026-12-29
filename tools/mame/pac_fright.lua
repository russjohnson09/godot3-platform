-- Drive pac to the right-side energizer (26,20), then park and watch ghost palettes.
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local screen = machine.screens[":screen"]
local field = function(n) return iop.ports[":IN0"].fields[n] end

local legs = {
    {x=21, y=23, dir="P1 Right"},
    {x=21, y=20, dir="P1 Up"},
    {x=26, y=20, dir="P1 Right"},  -- eats energizer at (26,20)
    {x=22, y=20, dir="P1 Left"},   -- retreat to watch ghosts
}
local leg_i, leg_frames = 1, 0

local function pac_pos()
    return 264 - mem:read_u8(0x4c34), 304 - mem:read_u8(0x4c35)
end

local frames = 0
emu.register_frame_done(function()
    frames = frames + 1
    if frames == 950 then field("Coin 1"):set_value(1)
    elseif frames == 1000 then field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 1050 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0) end

    if frames >= 1400 and leg_i <= #legs then
        local px, py = pac_pos()
        local leg = legs[leg_i]
        local tx, ty = leg.x*8+4, leg.y*8+4
        leg_frames = leg_frames + 1
        if (math.abs(px-tx) <= 12 and math.abs(py-ty) <= 12) or leg_frames > 1200 then
            leg_i, leg_frames = leg_i + 1, 0
        else
            field(leg.dir):set_value(1)
        end
    end

    if frames >= 1400 and frames <= 7000 and frames % 20 == 0 then
        local px, py = pac_pos()
        local out = string.format("F%d leg%d pac=(%d,%d) ", frames, leg_i, px, py)
        for s = 0, 3 do
            local a = 0x4c36 + s*2
            local pal = mem:read_u8(0x4c25 + s*2)
            out = out .. string.format("g%d=(%d,%d,p%02x) ",
                s, 264-mem:read_u8(a), 304-mem:read_u8(a+1), pal)
        end
        print(out)
    end
    if frames == 7100 then print("scenario done") end
end)
