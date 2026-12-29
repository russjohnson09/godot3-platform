-- Record an input+position trace from live play.
-- CSV: frame, input_bits, pacx,pacy, g0x..g3x, g0y..g3y, pal0..pal3
-- Decode (verified vs READY dump + screenshots): x = 246 - reg,
-- y = 256 - reg; sprite slots 1=blinky 2=pinky 3=inky 4=clyde 5=pac 6=fruit.
-- f=0 is the first frame actor positions move off spawn (live play start).
-- Replay with: cargo run --release --example replay -- <csv> (rust/pacman-sim)
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local field = function(n) return iop.ports[":IN0"].fields[n] end
local DIRS = {"P1 Left", "P1 Up", "P1 Right", "P1 Down"}
local DIRBIT = {1, 2, 4, 8}

local out = io.open("mame_trace.csv", "w")
local frames = 0
local yoff = 22     -- fixed from calibration: pac y_reg 210 -> 188
local slotmap = nil
local f0 = nil      -- frame counter value at first movement
local spawn_frames = 0
local cap = 4000

-- per-tile route through the whole maze (BFS-computed, matches our MAZE),
-- ending parked at the (15,20) safe-spot alley cap
local waypoints = {
    {13,23},{12,23},{11,23},{10,23},{9,23},{8,23},{7,23},{6,23},
    {6,22},{6,21},{6,20},{5,20},{4,20},{3,20},{2,20},{1,20},
    {1,21},{1,22},{1,23},{1,22},{1,21},{1,20},{2,20},{3,20},
    {4,20},{5,20},{6,20},{6,21},{6,22},{6,23},{6,22},{6,21},
    {6,20},{7,20},{8,20},{9,20},{10,20},{11,20},{12,20},{12,21},
    {12,22},{12,23},{13,23},{14,23},{15,23},{15,22},{15,21},{15,20},
    {16,20},{17,20},{18,20},{19,20},{20,20},{21,20},{22,20},{23,20},
    {24,20},{25,20},{26,20},{26,21},{26,22},{26,23},{26,22},{26,21},
    {26,20},{25,20},{24,20},{23,20},{22,20},{21,20},{21,19},{21,18},
    {21,17},{21,16},{21,15},{21,14},{22,14},{23,14},{24,14},{25,14},
    {26,14},{25,14},{24,14},{23,14},{22,14},{21,14},{20,14},{19,14},
    {18,14},{18,13},{18,12},{18,11},{17,11},{16,11},{15,11},{14,11},
    {13,11},{12,11},{11,11},{10,11},{9,11},{9,12},{9,13},{9,14},
    {8,14},{7,14},{6,14},{5,14},{4,14},{3,14},{2,14},{1,14},
    {2,14},{3,14},{4,14},{5,14},{6,14},{6,13},{6,12},{6,11},
    {6,10},{6,9},{6,8},{5,8},{4,8},{3,8},{2,8},{1,8},
    {2,8},{3,8},{4,8},{5,8},{6,8},{6,7},{6,6},{6,5},
    {6,4},{6,3},{6,2},{6,1},{5,1},{4,1},{3,1},{2,1},
    {1,1},{1,2},{1,3},{1,4},{1,5},{2,5},{3,5},{4,5},
    {5,5},{6,5},{7,5},{8,5},{9,5},{9,6},{9,7},{9,8},
    {10,8},{11,8},{12,8},{11,8},{10,8},{9,8},{9,7},{9,6},
    {9,5},{10,5},{11,5},{12,5},{13,5},{14,5},{15,5},{16,5},
    {17,5},{18,5},{19,5},{20,5},{21,5},{21,6},{21,7},{21,8},
    {22,8},{23,8},{24,8},{25,8},{26,8},{26,7},{26,6},{26,5},
    {26,4},{26,3},{26,2},{26,1},{25,1},{24,1},{23,1},{22,1},
    {21,1},{21,2},{21,3},{21,4},{21,5},{21,6},{21,7},{21,8},
    {21,9},{21,10},{21,11},{21,12},{21,13},{21,14},{20,14},{19,14},
    {18,14},{18,15},{18,16},{18,17},{18,18},{18,19},{18,20},{17,20},
    {16,20},{15,20},
}
local wp_i = 1

-- sprite slots: 0 unused, 1=blinky, 2=pinky, 3=inky, 4=clyde, 5=pac, 6=fruit
local function px(s) return 246 - mem:read_u8(0x4c30 + s*2) end
local function py(s) return 256 - mem:read_u8(0x4c30 + s*2 + 1) end

local function clear_dirs()
    for _, d in ipairs(DIRS) do field(d):set_value(0) end
end

emu.register_frame_done(function()
    frames = frames + 1
    if frames == 950 then field("Coin 1"):set_value(1)
    elseif frames == 1000 then
        field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 1050 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0) end

    -- Detect the READY/spawn layout: pac ~(112,188) at slot 5, ghosts
    -- in/near the pen at slots 1..4. (0x4e00==3 fires during attract
    -- too, so positions are the marker.)
    if f0 == nil then
        local expect = {{112,92},{112,116},{92,116},{124,116}}
        local ok = math.abs(px(5) - 112) < 10 and math.abs(py(5) - 188) < 10
        if ok then
            for g = 1, 4 do
                if math.abs(px(g) - expect[g][1]) > 10
                    or math.abs(py(g) - expect[g][2]) > 10 then
                    ok = false break
                end
            end
        end
        if ok then
            spawn_frames = spawn_frames + 1
            if spawn_frames == 1 then
                slotmap = {1, 2, 3, 4}  -- slots already blinky..clyde
                print("spawn layout F" .. frames)
            end
            -- play has begun once blinky moves off spawn
            if px(1) ~= 112 or py(1) ~= 92 then
                f0 = frames
                print("play start F" .. frames)
            end
        else
            spawn_frames = 0
        end
    end

    if f0 ~= nil then
        local f = frames - f0
        local pacx, pacy = px(5), py(5)
        -- latch the next frame's input: clear all, set the chosen one
        -- (it stays held until changed, like a real key press)
        local inp = 0
        if wp_i <= #waypoints then
            local tx = waypoints[wp_i][1]*8 + 4
            local ty = waypoints[wp_i][2]*8 + 4
            local dir_i
            if math.abs(pacx - tx) > 6 then
                dir_i = (pacx < tx) and 3 or 1
            elseif math.abs(pacy - ty) > 6 then
                dir_i = (pacy < ty) and 4 or 2
            else
                wp_i = wp_i + 1
            end
            clear_dirs()
            if dir_i then
                field(DIRS[dir_i]):set_value(1)
                inp = DIRBIT[dir_i]
            end
        end
        out:write(string.format("%d,%d,%d,%d", f, inp, pacx, pacy))
        for g = 1, 4 do
            out:write(string.format(",%d,%d", px(g), py(g)))
        end
        for s = 1, 4 do
            out:write(string.format(",%d", mem:read_u8(0x4c20 + s*2 + 1)))
        end
        out:write("\n")
        if f % 60 == 0 then out:flush() end
        if f >= cap then
            out:close()
            print("trace done")
            machine:exit()
        end
    end
end)
