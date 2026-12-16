-- Unlimited Box: unlimited power, network, cooling air and water (tap, filtered, soft, pure).
--
-- How it works (see CLAUDE.md, "Utilities"):
-- - The box is seven buildables of this mod (buildables/unlimited.json): copies of the 12-way power distributor,
--   network switch, air distributor and water manifold. They are saved like anything the player builds, and so are
--   the cables from them.
-- - Each placed module gets its own hidden source chain, made by the mod far outside the halls: a generator,
--   network hub, CRAC unit or water main with unlimited capacity and no cost, and for better water the game's own
--   pre-filter, softener and reverse osmosis stages, with their own hidden power and drain. The module's input is
--   linked to the end of that chain. The game does not save these hidden objects, so they are made again after
--   every load.
-- - Ctrl+U builds the seven modules as a tower (layout.lua).

local Layout = require("layout")

local cfg = DCT.config({ key = "U", ctrl = true, shift = false })
if type(cfg.key) ~= "string" or cfg.key == "" then cfg.key = "U" end

local BIG = 1000000     -- kW and L/min: far beyond anything a save can use
local GRID_MODE = 1     -- EBaquPlacementMode::Grid: distributors refuse free placement

-- Module id -> what feeds it. Numbers are EDCTWaterQuality: 1 Tap, 2 Filtered, 3 Soft, 4 Pure.
local FEED = {
  UnlimitedPower = "power", UnlimitedNetwork = "network", UnlimitedAir = "air",
  UnlimitedWaterTap = 1, UnlimitedWaterFiltered = 2, UnlimitedWaterSoft = 3, UnlimitedWaterPure = 4,
}

local function valid(o) return o ~= nil and o.IsValid ~= nil and o:IsValid() end
local function same(a, b) return valid(a) and valid(b) and a:GetAddress() == b:GetAddress() end

local function toast(text, warning)
  local pc = DCT.player()
  if valid(pc) then pcall(function() pc:ClientShowToast(warning and 2 or 1, FName("None"), FText(text), 0, 0) end) end
end

-- Hidden sources ------------------------------------------------------------------------------------

local sets = {}   -- [module address] = { module, out, slot, actors = {}, stages = {} }

-- Hidden spots in use, so two modules never share one.
local function free_slot()
  local used = {}
  for _, s in pairs(sets) do used[s.slot] = true end
  local n = 1
  while used[n] do n = n + 1 end
  return n
end

local function spawn(class, x, y, z)
  local c = StaticFindObject("/Script/AITycoon." .. class)
  if not valid(c) then error("class " .. class .. " not found") end
  local a = DCT.world():SpawnActor(c, { X = x, Y = y, Z = z }, { Pitch = 0, Yaw = 0, Roll = 0 })
  if not valid(a) then error("could not create " .. class) end
  return a
end

local function make_free(a)
  a.CapacityKW = BIG
  a.CostPerKWSecond = 0
  a.IdleCostPerSecond = 0
  a.bCanBreak = false
end

-- A power or drain line into a water stage, written as the game stores a cable: kind, source, the source's
-- outlet and a route. Fields one by one: not every field takes from the table, and the game drops a record with
-- no route.
local function link_input(stage, kind, source)
  local sl, al = source:K2_GetActorLocation(), stage:K2_GetActorLocation()
  local list = stage.Inputs.States
  local index = #list + 1
  for i = 1, #list do if list[i].Kind == kind then index = i end end
  list[index] = { Kind = kind, Source = source }
  local s = list[index]
  s.Kind, s.Source, s.Outlet = kind, source, 0
  s.Points[1] = { X = sl.X, Y = sl.Y, Z = sl.Z }
  s.Points[2] = { X = al.X, Y = al.Y, Z = al.Z }
  stage.Inputs:OnRep_States()
end

local function destroy(set)
  for _, a in ipairs(set.actors) do
    if valid(a) then pcall(function() a:K2_DestroyActor() end) end
  end
end

local function build_set(module, feed)
  local slot = free_slot()
  local x, y, z = Layout.hidden_spot(slot)
  local set = { module = module, slot = slot, actors = {}, stages = {} }
  local function add(class, dx, dy)
    local a = spawn(class, x + dx, y + dy, z)
    set.actors[#set.actors + 1] = a
    return a
  end
  local ok, err = pcall(function()
    if feed == "power" then
      set.out = add("DCTPowerGenerator", 0, 0); make_free(set.out)
    elseif feed == "network" then
      set.out = add("DCTNetworkHub", 0, 0)
    elseif feed == "air" then
      set.out = add("DCTCracUnit", 0, 0); make_free(set.out)
    else
      local main = add("DCTWaterMain", 0, 0)
      local b = main.Budget
      b.BudgetLPerMin = BIG
      main.Budget = b
      set.out = main
      local sewer
      if feed >= 2 then
        local f = add("DCTWaterFilter", 150, 0)
        f.InputSource = main
        set.stages[#set.stages + 1] = f
        set.out = f
      end
      if feed >= 3 then
        sewer = add("DCTSewer", 0, 150)
        sewer.MaxConnections = 8
        -- A diesel generator takes one cable, so each stage gets its own.
        local s = add("DCTWaterTreatment", 300, 0)
        local g = add("DCTPowerGenerator", 300, 150); make_free(g)
        s.InputSource = set.out
        link_input(s, 0, g)
        link_input(s, 4, sewer)
        set.stages[#set.stages + 1] = s
        set.out = s
      end
      if feed >= 4 then
        local r = add("DCTReverseOsmosis", 450, 0)
        local g = add("DCTPowerGenerator", 450, 150); make_free(g)
        r.InputSource = set.out
        link_input(r, 0, g)
        link_input(r, 4, sewer)
        set.stages[#set.stages + 1] = r
        set.out = r
      end
    end
  end)
  if not ok then
    destroy(set)
    error(err, 0)
  end
  return set
end

-- Keeps the stages running: full salt and filters, never broken.
local function service(set)
  for _, s in ipairs(set.stages) do
    if valid(s) then
      s.bCanBreak = false
      local c = s.Consumable
      if valid(c) and c.Amount < c.Capacity then c.Amount = c.Capacity end
    end
  end
end

-- The game draws a module's input as a pipe all the way from the hidden source, with clips and plug ends, and the
-- player could grab it ("Take the Power cable here"). Its parts are made a moment after the link and again whenever
-- the game redraws it, so this looks every time: anything visible is hidden and loses its collision.
local function shown(c)
  local ok, v = pcall(function() return c:IsValid() and c:IsVisible() end)
  return ok and v
end

local function quiet(c)
  if valid(c) then
    pcall(function() c:SetHiddenInGame(true, true) end)
    pcall(function() c:SetCollisionEnabled(0) end)
  end
end

local function hide_route(r)
  if not valid(r) then return end
  if r.bShowClips then r.bShowClips = false end
  local parts = { r.Tube }
  for i = 1, #r.Plugs do parts[#parts + 1] = r.Plugs[i] end
  local any = false
  for _, c in ipairs(parts) do if shown(c) then any = true end end
  if not any and #r.Clips > 0 then any = shown(r.Clips[1]) end
  if not any then return end
  quiet(r)
  for _, c in ipairs(parts) do quiet(c) end
  for i = 1, #r.Clips do quiet(r.Clips[i]) end
end

-- The route is planned from the source's socket, 200 m away, to the module's input, again whenever anything is
-- built. With obstacle avoidance that search made the game lag badly; as a straight line it costs nothing (tested).
-- (Moving the source's socket onto the module instead made the game keep the area clear: "Keep Water Main clear".)
-- The input's catch sphere is switched off, or the player is offered to take the hidden cable out
-- ("Take the Power cable here"). Nobody needs to plug into a module's input.
local function settle_input(m)
  local r = m.InputRoute
  if valid(r) then
    if r.bAvoidObstacles then r.bAvoidObstacles = false end
    if r.MaxSearchSteps > 100 then r.MaxSearchSteps = 100 end
  end
  local port = m.InputPort
  local cs = valid(port) and port.CatchSphere
  if valid(cs) and cs:GetCollisionEnabled() ~= 0 then cs:SetCollisionEnabled(0) end
end

local function link_module(set)
  local m = set.module
  settle_input(m)
  if not same(m.InputSource, set.out) then
    m.InputSource = set.out
    m.InputOutlet = 0
  end
  hide_route(m.InputRoute)
end

local function sync()
  -- Modules that were removed: take their hidden sources away too.
  for key, set in pairs(sets) do
    if not valid(set.module) then
      destroy(set)
      sets[key] = nil
    end
  end
  for id, feed in pairs(FEED) do
    for _, m in ipairs(DCT.placed(id)) do
      if valid(m) then
        local key = m:GetAddress()
        local set = sets[key]
        if set and not valid(set.out) then destroy(set); set = nil end
        if not set then
          local ok, r = pcall(build_set, m, feed)
          if ok then
            set = r
            sets[key] = set
          else
            DCT.warn("%s: hidden source not made: %s", id, tostring(r))
          end
        end
        if set then
          link_module(set)
          service(set)
        end
      end
    end
  end
end

-- After a load all objects are new. The event can come twice during one load (seen: a second set of hidden sources
-- next to the first), so hidden sources that still exist are taken away before they are forgotten.
DCT.on("map_loaded", function()
  for _, set in pairs(sets) do destroy(set) end
  sets = {}
end)

DCT.every(2000, function()
  if not DCT.game_state() or not DCT.has_authority() then return end
  local ok, e = pcall(sync)
  if not ok then DCT.warn("sync: %s", tostring(e)) end
end)

-- The game redraws the hidden input pipes when a save loads and whenever anything is built; with the 2 s sync they
-- showed for about a second. A few visibility checks per module, so this runs often.
DCT.every(100, function()
  if not DCT.game_state() then return end
  for _, set in pairs(sets) do
    if valid(set.module) then pcall(hide_route, set.module.InputRoute) end
  end
end)

-- Placing the box ---------------------------------------------------------------------------------

local last_build = nil
DCT.hook("/Script/BaquBuild.BaquBuilderComponent:ClientBuildResult", function(_, ok, _, reason)
  local r = ""
  pcall(function() r = reason:get():ToString() end)
  last_build = { ok = ok:get(), reason = r }
end)

local function grid_corner()
  for _, a in ipairs(DCT.find_all("BaquBuildGrid")) do
    if valid(a) and valid(a.Area) then
      local p, e = a.Area:K2_GetComponentLocation(), a.Area:GetScaledBoxExtent()
      return { x = p.X - e.X, y = p.Y - e.Y }
    end
  end
  return { x = 0, y = 0 }
end

-- The module standing on the floor at x, y (just placed: the layers above are lifted), or nil. Looked up in the
-- world, not in the build manager's records, which can come a moment after the object.
local function placed_at(x, y)
  for _, m in ipairs(DCT.find_all("DCTDistributor")) do
    local p = m:K2_GetActorLocation()
    if math.abs(p.X - x) < 1 and math.abs(p.Y - y) < 1 and math.abs(p.Z) < 1 then return m end
  end
end

-- Puts a module at x, y, z turned to yaw, and writes that into the build manager's record, which is what the game
-- saves. A module saved that way stays there after a load, also in the air (tested). True if the record was found.
local function put(m, x, y, z, yaw)
  m:K2_SetActorLocationAndRotation({ X = x, Y = y, Z = z }, { Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, true)
  local addr = m:GetAddress()
  for _, mgr in ipairs(DCT.find_all("BaquBuildManager")) do
    local list = mgr.Placed
    for i = 1, #list do
      local v = list[i]
      if valid(v.Actor) and v.Actor:GetAddress() == addr then
        v.Transform = { Rotation = Layout.quat(yaw), Translation = { X = x, Y = y, Z = z }, Scale3D = { X = 1, Y = 1, Z = 1 } }
        return true
      end
    end
  end
  return false
end

local function lift(m, z)
  local p = m:K2_GetActorLocation()
  return put(m, p.X, p.Y, z, m:K2_GetActorRotation().Yaw)
end

-- Builds the tower from the top down: each module is placed on the floor and lifted to its layer, so the floor is
-- free again for the one below it.
local function place_box()
  local pc = DCT.player()
  local pawn = valid(pc) and pc.Pawn
  if not valid(pawn) then return end
  local loc = pawn:K2_GetActorLocation()
  local plan = Layout.plan({ x = loc.X, y = loc.Y }, pc:GetControlRotation().Yaw, grid_corner())
  local builder = pc:GetBuilder()
  local placed, why = 0, nil
  for i = #plan, 1, -1 do
    local slot = plan[i]
    local def = DCT.buildable(slot.id)
    if not def then
      why = slot.id .. " is not loaded"
      break
    end
    last_build = nil
    builder:ServerRequestPlace(def, { Rotation = Layout.quat(slot.yaw),
      Translation = { X = slot.x, Y = slot.y, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, GRID_MODE, nil, nil, 0)
    local m = last_build and last_build.ok and placed_at(slot.x, slot.y)
    if not m then
      why = last_build and last_build.reason ~= "" and last_build.reason or "no answer"
      break
    end
    placed = placed + 1
    if slot.z > 0 and not lift(m, slot.z) then DCT.warn("%s: height not saved", slot.id) end
  end
  DCT.log("placed %d of %d modules%s", placed, #plan, why and (" (" .. why .. ")") or "")
  if placed == #plan then
    toast("Unlimited Box placed")
  else
    toast(string.format("Unlimited Box: %d of %d modules placed (%s). Find a clear spot and press again.",
      placed, #plan, why or "?"), true)
  end
end

-- Moving and removing the box as one ---------------------------------------------------------------

-- All modules of this mod in the world.
local function modules()
  local list = {}
  for id in pairs(FEED) do
    for _, m in ipairs(DCT.placed(id)) do if valid(m) then list[#list + 1] = m end end
  end
  return list
end

local function is_module(a)
  if not valid(a) then return false end
  local addr = a:GetAddress()
  for _, m in ipairs(modules()) do if m:GetAddress() == addr then return true end end
  return false
end

-- The other modules of a's cabinet: those standing on the same spot, with their heights.
local function cabinet_of(a)
  local p, addr, out = a:K2_GetActorLocation(), a:GetAddress(), {}
  for _, m in ipairs(modules()) do
    local q = m:K2_GetActorLocation()
    if m:GetAddress() ~= addr and math.abs(q.X - p.X) < 1 and math.abs(q.Y - p.Y) < 1 then
      out[#out + 1] = { actor = m, z = q.Z }
    end
  end
  return out
end

-- The player moves one layer with the game's move tool; the game puts it on the floor at the new place. The others
-- follow, each at its own height above the new floor and turned the same way (tested: cables stay plugged in).
local moving = nil
DCT.hook("/Script/BaquBuild.BaquBuilderComponent:ServerRequestMove", function(_, actor)
  moving = nil
  local ok, e = pcall(function()
    local a = actor:get()
    if not is_module(a) then return end
    local p = a:K2_GetActorLocation()
    local mates = cabinet_of(a)
    local floor = p.Z
    for _, mt in ipairs(mates) do floor = math.min(floor, mt.z) end
    moving = { actor = a, x = p.X, y = p.Y, z = p.Z, floor = floor, mates = mates }
  end)
  if not ok then DCT.warn("move: %s", tostring(e)) end
end, function()
  local M = moving
  moving = nil
  if not M or not valid(M.actor) then return end
  local ok, e = pcall(function()
    local n = M.actor:K2_GetActorLocation()
    if math.abs(n.X - M.x) < 1 and math.abs(n.Y - M.y) < 1 and math.abs(n.Z - M.z) < 1 then return end -- refused
    local yaw = M.actor:K2_GetActorRotation().Yaw
    if M.z - M.floor > 0.5 then put(M.actor, n.X, n.Y, n.Z + (M.z - M.floor), yaw) end
    for _, mt in ipairs(M.mates) do
      if valid(mt.actor) then put(mt.actor, n.X, n.Y, n.Z + (mt.z - M.floor), yaw) end
    end
    DCT.log("cabinet moved with %d more modules", #M.mates)
  end)
  if not ok then DCT.warn("move: %s", tostring(e)) end
end)

-- Removing one layer removes the whole cabinet, so no layers are left in the air.
local removing = false
DCT.hook("/Script/BaquBuild.BaquBuilderComponent:ServerRequestRemove", function(_, actor)
  if removing then return end
  local ok, e = pcall(function()
    local a = actor:get()
    if not is_module(a) then return end
    local mates = cabinet_of(a)
    if #mates == 0 then return end
    -- After the player's own request, so the game handles that one first.
    DCT.after(50, function()
      local pc = DCT.player()
      local builder = valid(pc) and pc:GetBuilder()
      if not valid(builder) then return end
      removing = true
      for _, mt in ipairs(mates) do
        if valid(mt.actor) then pcall(function() builder:ServerRequestRemove(mt.actor) end) end
      end
      removing = false
      DCT.log("cabinet removed with %d more modules", #mates)
    end)
  end)
  if not ok then DCT.warn("remove: %s", tostring(e)) end
end)

local function modifiers()
  local m = {}
  if cfg.ctrl then m[#m + 1] = "CONTROL" end
  if cfg.shift then m[#m + 1] = "SHIFT" end
  return m
end

DCT.key(cfg.key, modifiers(), function()
  if not DCT.game_state() then return end
  if not DCT.has_authority() then
    toast("Only the host can place an Unlimited Box", true)
    return
  end
  local ok, e = pcall(place_box)
  if not ok then DCT.warn("place: %s", tostring(e)) end
end)

-- Tests (read only) -------------------------------------------------------------------------------

DCT.test("layout: a tower of seven on one grid spot, 20 cm apart", function(check)
  local corner = { x = -2000, y = -2950 }
  for _, yaw in ipairs({ 0, 37, 90, 181, 270, -95 }) do
    local plan = Layout.plan({ x = -1234.5, y = 987.6 }, yaw, corner)
    check.equal(#plan, 7, "modules")
    for i, a in ipairs(plan) do
      check.ok(Layout.on_grid(a.x, corner.x) and Layout.on_grid(a.y, corner.y), string.format("yaw %d layer %d off grid", yaw, i))
      check.ok(a.x == plan[1].x and a.y == plan[1].y, string.format("yaw %d layer %d not on the tower", yaw, i))
      check.equal(a.z, (i - 1) * 20, string.format("yaw %d layer %d height", yaw, i))
    end
  end
  local spots = {}
  for n = 1, 50 do
    local x, y = Layout.hidden_spot(n)
    local key = x .. "," .. y
    check.ok(not spots[key], "hidden spot " .. n .. " used twice")
    spots[key] = true
  end
end)

DCT.test("buildables: all seven modules are loaded", function(check)
  for id in pairs(FEED) do check.ok(DCT.buildable(id) ~= nil, id) end
end)

DCT.test("game: every placed module is fed", function(check)
  local n = 0
  for id in pairs(FEED) do
    for _, m in ipairs(DCT.placed(id)) do
      n = n + 1
      local set = sets[m:GetAddress()]
      check.ok(set ~= nil, id .. " has no hidden source")
      if set then
        check.ok(same(m.InputSource, set.out) and m.bInputLive, id .. " input not live")
        for _, s in ipairs(set.stages) do
          check.ok(s.bWorking, string.format("%s: %s not working (problem %d)", id, s:GetClass():GetFName():ToString(), s.Problem))
        end
      end
    end
  end
  check.note(n .. " modules placed")
end)

DCT.log("loaded UnlimitedBox")
