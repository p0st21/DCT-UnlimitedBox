-- Where the modules of an Unlimited Box go. Pure logic, no game objects: tested on its own.
--
-- The box is a tower: the seven modules stand on one spot in front of the player, one above the other, 20 cm
-- apart (a module is 15 cm high with its sockets 7 cm up, so plugs have room). The spot is on whole 25 cm grid
-- cells, square to the grid, like the game wants. The game refuses to build a module on top of another, so the
-- mod builds from the top down: it places a module on the floor, lifts it to its layer, and places the next one
-- under it.

local Layout = {}

Layout.CELL = 25
Layout.LAYER = 20        -- cm from one module to the next
Layout.DISTANCE = 200    -- cm from the player to the tower

-- Bottom to top.
Layout.ORDER = {
  "UnlimitedPower",
  "UnlimitedNetwork",
  "UnlimitedAir",
  "UnlimitedWaterTap",
  "UnlimitedWaterFiltered",
  "UnlimitedWaterSoft",
  "UnlimitedWaterPure",
}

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
-- Returns the tower's layers bottom to top: { id, x, y, z, yaw } with the module's own yaw. The module's long side
-- (its local Y) points away from the player, so its sockets face left and right.
function Layout.plan(player, yaw, corner)
  local q = Layout.square_yaw(yaw)
  local r = math.rad(q)
  local x = snap(player.x + clean(math.cos(r)) * Layout.DISTANCE, corner.x, Layout.CELL)
  local y = snap(player.y + clean(math.sin(r)) * Layout.DISTANCE, corner.y, Layout.CELL)
  local out = {}
  for i, id in ipairs(Layout.ORDER) do
    out[i] = { id = id, x = clean(x), y = clean(y), z = (i - 1) * Layout.LAYER, yaw = (q - 90) % 360 }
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

-- Where the hidden sources of the n-th module go: far outside every hall and below the ground, so the game's
-- placement rules (such as "leave the cell in front of the sockets free") never see them. 6 m apart.
Layout.HIDDEN = { x = -20000, y = -20000, z = -5000, step = 600 }

function Layout.hidden_spot(n)
  local h = Layout.HIDDEN
  return h.x - ((n - 1) % 20) * h.step, h.y - math.floor((n - 1) / 20) * h.step, h.z
end

return Layout
