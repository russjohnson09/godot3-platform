-- Stage-clear + safe-spot run: BFS-steer pac to the nearest unvisited
-- dot tile (robust across deaths — eaten dots stay eaten), then park
-- at the (15,20) safe-spot alley cap facing Up for the rest of the run.
-- CSV: f,input,pacx,pacy,g0x..g3y,pal0..pal3,dots
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local field = function(n) return iop.ports[":IN0"].fields[n] end
local DIRS = {"P1 Left", "P1 Up", "P1 Right", "P1 Down"}
local DIRBIT = {1, 2, 4, 8}
local DX = {-1, 0, 1, 0}
local DY = {0, -1, 0, 1}

local MAZE = {
"############################",
"#............##............#",
"#.####.#####.##.#####.####.#",
"#o####.#####.##.#####.####o#",
"#.####.#####.##.#####.####.#",
"#..........................#",
"#.####.##.########.##.####.#",
"#.####.##.########.##.####.#",
"#......##....##....##......#",
"######.##### ## #####.######",
"     #.##### ## #####.#     ",
"     #.##          ##.#     ",
"     #.## ###--### ##.#     ",
"######.## #      # ##.######",
"      .   #      #   .      ",
"######.## #      # ##.######",
"     #.## ######## ##.#     ",
"     #.##          ##.#     ",
"     #.## ######## ##.#     ",
"######.## ######## ##.######",
"#............##............#",
"#.####.#####.##.#####.####.#",
"#.####.#####.##.#####.####.#",
"#o..##.......  .......##..o#",
"###.##.##.########.##.##.###",
"###.##.##.########.##.##.###",
"#......##....##....##......#",
"#.##########.##.##########.#",
"#.##########.##.##########.#",
"#..........................#",
"############################",
}
local function cell(x, y)
    if x < 0 or x > 27 or y < 0 or y > 30 then return '#' end
    return MAZE[y + 1]:sub(x + 1, x + 1)
end
local function walk(x, y) local c = cell(x, y); return c ~= '#' and c ~= '-' end
local function isdot(x, y) local c = cell(x, y); return c == '.' or c == 'o' end

-- Real remaining-dot set is read from VRAM each frame:
-- maze cell (x,y) -> tilemap 0x4000 + (x+2)*32 + (y+1),
-- 0x10 = dot, 0x14 = energizer. Visit-tracking by pac tile
-- over-counts (pac clips tiles without eating the dot).
local function vdot(x, y)
    local b = mem:read_u8(0x4000 + (x + 2) * 32 + (y + 1))
    return b == 0x10 or b == 0x14
end
local failed = {}   -- tile -> frame of a death while heading there
local total_dots = 0
for y = 0, 30 do
    for x = 0, 27 do if isdot(x, y) then total_dots = total_dots + 1 end end
end
local dots_left = total_dots
local level_n = 1
local last_goal = nil
local last_pac_alive = false

-- BFS from (sx,sy) to nearest tile satisfying pred; returns first-step
-- direction index or nil. blocked(x,y) excludes tiles from the path.
local function bfs_dir(sx, sy, pred, blocked)
    local prev = {}
    local q = {sy * 32 + sx}
    prev[q[1]] = -1
    local head = 1
    while head <= #q do
        local cur = q[head]; head = head + 1
        local cx, cy = cur % 32, math.floor(cur / 32)
        if pred(cx, cy) and not (cx == sx and cy == sy) then
            -- walk back to the first step
            local node = cur
            while prev[node] ~= sx + sy * 32 do node = prev[node] end
            local px_, py_ = node % 32, math.floor(node / 32)
            for d = 1, 4 do
                if px_ == sx + DX[d] and py_ == sy + DY[d] then
                    return d, cur
                end
            end
            return nil
        end
        for d = 1, 4 do
            local nx_, ny_ = cx + DX[d], cy + DY[d]
            local nk = ny_ * 32 + nx_
            if nx_ >= 0 and nx_ < 32 and ny_ >= 0 and ny_ < 31
                and prev[nk] == nil and walk(nx_, ny_)
                and not (blocked and blocked(nx_, ny_)) then
                prev[nk] = cur
                q[#q + 1] = nk
            end
        end
    end
    return nil
end

local out = io.open("mame_clear.csv", "w")
local frames = 0
local f0 = nil
local spawn_frames = 0
local cap = 60000
-- Park in the safe spot FIRST: the documented break-in window (~84s,
-- when the 4th scatter ends and permanent chase begins) only exists
-- early. 5400 frames ≈ 89s covers the transition, then clear the maze.
local PARK_UNTIL = 0

local function px(s) return 246 - mem:read_u8(0x4c30 + s * 2) end
local function py(s) return 256 - mem:read_u8(0x4c30 + s * 2 + 1) end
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

    if f0 == nil then
        local expect = {{112, 92}, {112, 116}, {92, 116}, {124, 116}}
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
        local ptx, pty = math.floor(pacx / 8), math.floor(pacy / 8)
        -- Count real dots from VRAM; no bookkeeping to go stale.
        local now_dots = 0
        for y = 0, 30 do for x = 0, 27 do
            if isdot(x, y) and vdot(x, y) then now_dots = now_dots + 1 end
        end end
        -- Progress = the board actually losing dots.
        if now_dots < dots_left then last_progress = f end
        dots_left = now_dots
        -- Death: pac sprite vanished or teleported back to spawn while
        -- we were steering to a goal -> mark that goal as failed so
        -- BFS tries other dots first and retries it later.
        -- Live-play gate: 4e02 is 0 during play, non-0 in attract
        -- (the demo also eats dots and would pollute tracking).
        local live = mem:read_u8(0x4e02) == 0
        local dying = mem:read_u8(0x4e04) == 10
        local lives = mem:read_u8(0x4e14)
        local hwlevel = mem:read_u8(0x4e13) + 1
        local pac_alive = live and not dying
            and pacx > 0 and pacx < 230 and pacy < 240
        if last_pac_alive and not pac_alive and last_goal then
            failed[last_goal] = f
            print("death near goal at f" .. f)
        end
        last_pac_alive = pac_alive
        if pac_alive and last_progress == nil then last_progress = f end
        -- True level from hardware RAM.
        if live and hwlevel ~= level_n then
            level_n = hwlevel
            failed = {}
            print("level " .. level_n .. " at f" .. f)
        end

        local inp = 0
        local dir_i
        -- lethal ghosts: normal palettes only. 17/18 = frightened
        -- (edible), 9 = eyes returning home (harmless).
        local lethal = {}
        for g = 1, 4 do
            local pal = mem:read_u8(0x4c20 + g * 2 + 1)
            if pal ~= 17 and pal ~= 18 and pal ~= 9 then
                lethal[#lethal + 1] = {g, px(g), py(g)}
            end
        end
        -- threat map: one multi-source BFS seeds every lethal ghost's
        -- tile; threat[y*32+x] = maze distance to the nearest one.
        -- (Seeding ghosts' forward tiles was tried — made pac too
        -- fearful, regressed to 191 dots left vs 84 baseline.)
        local threat = {}
        local q, head = {}, 1
        for _, gp in ipairs(lethal) do
            local k = math.floor(gp[3] / 8) * 32 + math.floor(gp[2] / 8)
            if threat[k] == nil then threat[k] = 0; q[#q + 1] = k end
        end
        while head <= #q do
            local cur = q[head]; head = head + 1
            local cx, cy = cur % 32, math.floor(cur / 32)
            for d = 1, 4 do
                local nx_, ny_ = cx + DX[d], cy + DY[d]
                local k = ny_ * 32 + nx_
                if threat[k] == nil and walk(nx_, ny_) then
                    threat[k] = threat[cur] + 1
                    q[#q + 1] = k
                end
            end
        end
        -- plan-level avoidance: BFS to nearest unvisited dot through
        -- tiles at threat >= SAFE; falls back to max-threat neighbor.
        local SAFE = 5
        local function evade(dir)
            if dir == nil then return nil end
            local nx_, ny_ = ptx + DX[dir], pty + DY[dir]
            if (threat[ny_ * 32 + nx_] or 99) >= SAFE then return dir end
            -- prefer exits with onward runway: score own threat plus
            -- the best threat one step further (dead-end pockets lose)
            local best, bestd = nil, -1
            for d = 1, 4 do
                local ex, ey = ptx + DX[d], pty + DY[d]
                if walk(ex, ey) then
                    local dd = threat[ey * 32 + ex] or 99
                    local dd2 = 0
                    for e = 1, 4 do
                        local fx, fy = ex + DX[e], ey + DY[e]
                        if walk(fx, fy) and not (fx == ptx and fy == pty) then
                            dd2 = math.max(dd2, threat[fy * 32 + fx] or 99)
                        end
                    end
                    local sc = dd + dd2 * 0.5
                    if sc > bestd then best, bestd = d, sc end
                end
            end
            return best
        end
        if f < PARK_UNTIL then
            -- park at the (15,20) cap, face Up into the wall
            if ptx ~= 15 or pty ~= 20 then
                dir_i = bfs_dir(ptx, pty, function(x, y) return x == 15 and y == 20 end)
            else
                dir_i = 2 -- hold Up
            end
        else
            -- Adaptive patience: SAFE shrinks while no progress is
            -- made, so pac eventually pushes into contested dots.
            local safe = SAFE - math.floor((f - (last_progress or 0)) / 900)
            if safe < 2 then safe = 2 end
            if safe > SAFE then safe = SAFE end
            -- targets: unvisited dots; recently-failed goals excluded
            -- while alternatives remain (they retry when cool again)
            local function isgoal(x, y)
                return isdot(x, y) and vdot(x, y)
            end
            local function warm(x, y)
                local t = failed[y * 32 + x]
                return not t or f - t > 4000
            end
            local dir, goal
            if dots_left <= 4 then
                -- Endgame: don't push into contested dots on a timer.
                -- Only commit to a goal when its tile is currently
                -- calm (threat >= 7) and a safe path exists; else hold
                -- on the locally-safest ground until a gap opens.
                dir, goal = bfs_dir(ptx, pty, function(x, y)
                    return isgoal(x, y)
                        and (threat[y * 32 + x] or 99) >= 7
                end, function(x, y)
                    return (threat[y * 32 + x] or 99) < safe
                        and not (x == ptx and y == pty)
                end)
                if dir == nil then
                    -- no calm goal: retreat to the (15,20) safe-spot
                    -- alley (verified ghost-free on hardware) and wait
                    -- for the contested zone to clear
                    dir = bfs_dir(ptx, pty, function(x, y)
                        return x == 15 and y == 20
                    end, function(x, y)
                        return (threat[y * 32 + x] or 99) < 3
                    end)
                    if dir == nil then
                        local best, bestd = nil, -1
                        for d = 1, 4 do
                            local ex, ey = ptx + DX[d], pty + DY[d]
                            if walk(ex, ey) then
                                local dd = threat[ey * 32 + ex] or 99
                                if dd > bestd then best, bestd = d, dd end
                            end
                        end
                        dir = best
                    end
                end
            else
                dir, goal = bfs_dir(ptx, pty, function(x, y)
                    return isgoal(x, y) and warm(x, y)
                end, function(x, y)
                    return (threat[y * 32 + x] or 99) < safe
                        and not (x == ptx and y == pty)
                end)
                if dir == nil then
                    dir, goal = bfs_dir(ptx, pty, isgoal, function(x, y)
                        return (threat[y * 32 + x] or 99) < safe
                            and not (x == ptx and y == pty)
                    end)
                end
                -- fully boxed in: drop the blocked mask and re-plan
                if dir == nil then
                    dir, goal = bfs_dir(ptx, pty, isgoal)
                end
                -- tactical energizer: a close ghost makes the nearest
                -- uneaten energizer the best goal -- it flips the
                -- threat and pac outruns frightened ghosts.
                if (threat[pty * 32 + ptx] or 99) <= 4 then
                    local edir = bfs_dir(ptx, pty, function(x, y)
                        return mem:read_u8(0x4000 + (x + 2) * 32 + (y + 1)) == 0x14
                            and not (x == ptx and y == pty)
                    end)
                    if edir then dir = edir end
                end
                if goal then last_goal = goal end
                dir = evade(dir)
            end
            dir_i = dir
        end
        if live then
            clear_dirs()
            if dir_i then
                field(DIRS[dir_i]):set_value(1)
                inp = DIRBIT[dir_i]
            end
        else
            inp = -1 -- attract/demo frame: no steering, marked in trace
        end
        out:write(string.format("%d,%d,%d,%d", f, inp, pacx, pacy))
        for g = 1, 4 do
            out:write(string.format(",%d,%d", px(g), py(g)))
        end
        for s = 1, 4 do
            out:write(string.format(",%d", mem:read_u8(0x4c20 + s * 2 + 1)))
        end
        out:write(string.format(",%d,%d,%d,%d\n", dots_left,
            mem:read_u8(0x4e13), lives, mem:read_u8(0x4e04)))
        if f % 60 == 0 then out:flush() end
        if f >= cap then
            out:close()
            print("trace done")
            machine:exit()
        end
    end
end)
