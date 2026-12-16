-- Writes the cabinet slices of the Unlimited Box: UnlimitedBox/models/<id>.obj and one cabinet.mtl.
-- Plain Lua 5.4, no game objects. Run it in the game with the bridge:
--   dofile("D:/programming/DCT-unlimitedBox/tools/make_models.lua")("D:/programming/DCT-unlimitedBox/UnlimitedBox/models")
--
-- Units are centimetres with Z up (buildables use "up": "z", "scale": 1). The origin is the module's origin: the
-- middle of its floor. A module's sockets sit at x = +-21.5, 7 cm up, from y = -62.5 to 62.5, one more at the
-- end (-12.5, 75); its input is at (-12.5, -75). Each slice is one 20 cm layer of the tower, so the slices of a
-- tower stack into one cabinet with the sockets standing out of its sides.

local LAYER = 20          -- tower layer height (layout.lua)
local BODY = { x = 18, y = 72 }          -- half sizes of the body: inside the socket line, so sockets stand out
local POST = 3                            -- corner posts, cm square, a little outside the body
local BAND = { z0 = 14.5, z1 = 18.5, out = 0.6 }   -- coloured band above the sockets

local SLICES = {
  { id = "UnlimitedPower",         band = "band_power" },
  { id = "UnlimitedNetwork",       band = "band_network" },
  { id = "UnlimitedAir",           band = "band_air" },
  { id = "UnlimitedWaterTap",      band = "band_tap" },
  { id = "UnlimitedWaterFiltered", band = "band_filtered" },
  { id = "UnlimitedWaterSoft",     band = "band_soft" },
  { id = "UnlimitedWaterPure",     band = "band_pure", lid = true },
}

local MATERIALS = {
  { "body",          0.09, 0.10, 0.12 },
  { "frame",         0.62, 0.65, 0.70 },
  { "lid",           0.20, 0.22, 0.26 },
  { "band_power",    1.00, 0.78, 0.05 },
  { "band_network",  0.10, 0.80, 0.35 },
  { "band_air",      0.20, 0.45, 1.00 },
  { "band_tap",      0.60, 0.80, 0.92 },
  { "band_filtered", 0.15, 0.80, 0.78 },
  { "band_soft",     0.10, 0.60, 1.00 },
  { "band_pure",     0.96, 0.97, 1.00 },
}

-- An axis-aligned box as 6 quads, counter-clockwise seen from outside (right-handed, Z up).
local function box(out, x0, x1, y0, y1, z0, z1)
  local base = out.n
  local v = {
    { x0, y0, z0 }, { x1, y0, z0 }, { x1, y1, z0 }, { x0, y1, z0 },
    { x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, z1 }, { x0, y1, z1 },
  }
  for _, p in ipairs(v) do out.lines[#out.lines + 1] = string.format("v %.2f %.2f %.2f", p[1], p[2], p[3]) end
  out.n = out.n + 8
  local faces = {
    { 1, 4, 3, 2 },   -- bottom (-z)
    { 5, 6, 7, 8 },   -- top (+z)
    { 1, 2, 6, 5 },   -- -y
    { 3, 4, 8, 7 },   -- +y
    { 2, 3, 7, 6 },   -- +x
    { 4, 1, 5, 8 },   -- -x
  }
  for _, f in ipairs(faces) do
    out.lines[#out.lines + 1] = string.format("f %d %d %d %d", base + f[1], base + f[2], base + f[3], base + f[4])
  end
end

local function slice(s)
  local out = { lines = { "# Unlimited Box cabinet slice: " .. s.id, "mtllib cabinet.mtl" }, n = 0 }
  local function group(name, mat)
    out.lines[#out.lines + 1] = "o " .. name
    out.lines[#out.lines + 1] = "usemtl " .. mat
  end
  local bx, by = BODY.x, BODY.y
  group("body", "body")
  box(out, -bx, bx, -by, by, 0, LAYER)
  group("frame", "frame")
  for _, sx in ipairs({ -1, 1 }) do
    for _, sy in ipairs({ -1, 1 }) do
      local cx, cy = sx * (bx + POST / 2 - 1), sy * (by + POST / 2 - 1)
      box(out, cx - POST / 2, cx + POST / 2, cy - POST / 2, cy + POST / 2, 0, LAYER)
    end
  end
  group("band", s.band)
  local o = BAND.out
  box(out, bx, bx + o, -by + 2, by - 2, BAND.z0, BAND.z1)        -- +x side
  box(out, -bx - o, -bx, -by + 2, by - 2, BAND.z0, BAND.z1)      -- -x side
  box(out, -bx + 2, bx - 2, by, by + o, BAND.z0, BAND.z1)        -- +y end
  box(out, -bx + 2, bx - 2, -by - o, -by, BAND.z0, BAND.z1)      -- -y end
  if s.lid then
    group("lid", "lid")
    box(out, -bx - POST + 1, bx + POST - 1, -by - POST + 1, by + POST - 1, LAYER, LAYER + 3)
  end
  return table.concat(out.lines, "\n") .. "\n"
end

local function mtl()
  local lines = { "# Unlimited Box cabinet colours" }
  for _, m in ipairs(MATERIALS) do
    lines[#lines + 1] = "newmtl " .. m[1]
    lines[#lines + 1] = string.format("Kd %.3f %.3f %.3f", m[2], m[3], m[4])
  end
  return table.concat(lines, "\n") .. "\n"
end

return function(dir)
  local function write(name, text)
    local f = assert(io.open(dir .. "/" .. name, "w"))
    f:write(text)
    f:close()
  end
  write("cabinet.mtl", mtl())
  for _, s in ipairs(SLICES) do write(s.id .. ".obj", slice(s)) end
  return #SLICES .. " slices written to " .. dir
end
