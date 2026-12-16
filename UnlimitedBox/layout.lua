-- Where the modules of an Unlimited Box go. Pure logic, no game objects: tested on its own.
--
-- The block is laid out in front of the player, square to the build grid (25 cm cells). In local coordinates
-- `ahead` is the distance in front of the player and `side` is to the right. The modules are 59 x 165 cm
-- (water manifolds 42 x 105) with outputs along both long sides: they stand with their long side pointing
-- away from the player, 1 m apart, in two rows. Every place is on whole grid cells, like the game wants.

local Layout = {}

Layout.CELL = 25

-- Front row: power, network, air. Back row: the four waters.
Layout.SLOTS = {
  { id = "UnlimitedPower",         ahead = 0,   side = -100 },
  { id = "UnlimitedNetwork",       ahead = 0,   side = 0 },
  { id = "UnlimitedAir",           ahead = 0,   side = 100 },
  { id = "UnlimitedWaterTap",      ahead = 200, side = -150 },
  { id = "UnlimitedWaterFiltered", ahead = 200, side = -50 },
  { id = "UnlimitedWaterSoft",     ahead = 200, side = 50 },
  { id = "UnlimitedWaterPure",     ahead = 200, side = 150 },
}

Layout.DISTANCE = 250   -- cm from the player to the front row

-- Yaw rounded to a multiple of 90 degrees, in [0, 360).
function Layout.square_yaw(yaw)
  return (math.floor(yaw / 90 + 0.5) * 90) % 360
end

local function snap(v, corner, cell)
  return corner + math.floor((v - corner) / cell + 0.5) * cell
end

-- Rounds tiny float errors (cos 90 = 6e-17) so places stay on exact cells.
local function clean(v) return math.floor(v * 1000 + 0.5) / 1000 end

-- player: {x, y}, yaw in degrees, corner: {x, y} of the build grid.
-- Returns a list of { id, x, y, yaw } with the module's own yaw.
function Layout.plan(player, yaw, corner)
  local cell = Layout.CELL
  local q = Layout.square_yaw(yaw)
  local r = math.rad(q)
  local fx, fy = clean(math.cos(r)), clean(math.sin(r))   -- ahead
  local rx, ry = -fy, fx                                   -- right
  local ox = snap(player.x + fx * Layout.DISTANCE, corner.x, cell)
  local oy = snap(player.y + fy * Layout.DISTANCE, corner.y, cell)
  local out = {}
  for i, s in ipairs(Layout.SLOTS) do
    out[i] = {
      id = s.id,
      x = clean(ox + fx * s.ahead + rx * s.side),
      y = clean(oy + fy * s.ahead + ry * s.side),
      -- A module's long side is its local Y. Turned by -90 degrees, it points ahead.
      yaw = (q - 90) % 360,
    }
  end
  return out
end

-- Quaternion for a turn around Z (UE FQuat: X, Y, Z, W).
function Layout.quat(yaw)
  local h = math.rad(yaw) / 2
  return { X = 0, Y = 0, Z = clean(math.sin(h)), W = clean(math.cos(h)) }
end

-- True if v lies on a grid line counted from corner.
function Layout.on_grid(v, corner)
  local k = (v - corner) / Layout.CELL
  return math.abs(k - math.floor(k + 0.5)) < 1e-6
end

return Layout
