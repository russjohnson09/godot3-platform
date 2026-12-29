-- Correlate work-RAM bytes with known actor positions (from spriteram2 regs)
local machine = manager.machine
local iop = machine.ioport
local mem = machine.devices[":maincpu"].spaces["program"]
local spr2 = machine.memory.shares[":spriteram2"]
local field = function(n) return iop.ports[":IN0"].fields[n] end

-- known positions: x = 264 - reg, y = 304 - reg (hypothesis for byte1)
local function actor_pos(slot)  -- slot: 1=pac, 2..5=ghosts
    local x = 264 - spr2:read_u8(slot*2)
    local y = 304 - spr2:read_u8(slot*2 + 1)
    return x, y
end

-- correlation tracking for each addr vs each of 10 signals (5 actors x 2 axes)
local A0, A1 = 0x4c00, 0x4fff
local N = A1 - A0 + 1
local ns = 0
local sx = {}   -- per signal: {sum, sumsq}
local sa = {}   -- per addr: {sum, sumsq}
local sax = {}  -- per addr, per signal: cross sum
for i = 0, 9 do sx[i] = {0,0} end
for i = 0, N-1 do
    sa[i] = {0,0}
    sax[i] = {}
    for j = 0, 9 do sax[i][j] = 0 end
end

local frames = 0
emu.register_frame_done(function()
    frames = frames + 1
    if frames == 30 then field("Coin 1"):set_value(1)
    elseif frames == 60 then field("Coin 1"):set_value(0)
        iop.ports[":IN1"].fields["1 Player Start"]:set_value(1)
    elseif frames == 90 then iop.ports[":IN1"].fields["1 Player Start"]:set_value(0) end
    if frames >= 1150 then field("P1 Right"):set_value(1) end
    if frames >= 1200 and frames <= 3000 then
        local sig = {}
        for s = 0, 4 do
            local x, y = actor_pos(s + 1)
            sig[s*2] = x; sig[s*2+1] = y
        end
        ns = ns + 1
        for j = 0, 9 do sx[j][1] = sx[j][1] + sig[j]; sx[j][2] = sx[j][2] + sig[j]*sig[j] end
        for i = 0, N-1 do
            local v = mem:read_u8(A0 + i)
            sa[i][1] = sa[i][1] + v; sa[i][2] = sa[i][2] + v*v
            for j = 0, 9 do sax[i][j] = sax[i][j] + v*sig[j] end
        end
    end
    if frames > 3000 then
        local names = {"pacx","pacy","g0x","g0y","g1x","g1y","g2x","g2y","g3x","g3y"}
        for j = 0, 9 do
            print("-- " .. names[j+1])
            local best = {}
            for i = 0, N-1 do
                local nv = ns*sa[i][2] - sa[i][1]*sa[i][1]
                local dv = ns*sx[j][2] - sx[j][1]*sx[j][1]
                if nv > 0 and dv > 0 then
                    local cov = ns*sax[i][j] - sa[i][1]*sx[j][1]
                    local r = cov*cov / (nv*dv)  -- r^2
                    if r > 0.9 then
                        local slope = cov / dv
                        local inter = (sa[i][1] - slope*sx[j][1]) / ns
                        print(string.format("  %04x r2=%.3f val=%.1f*%s+%.1f",
                            A0+i, r, slope, names[j+1], inter))
                    end
                end
            end
        end
        machine:exit()
    end
end)
