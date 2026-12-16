-- Unlimited Box: a box that supplies unlimited power, network, soft water and clean water.
-- Work in progress: the spawn and supply code comes after probing the game's utility classes.

local cfg = DCT.config({ key = "U", ctrl = true, shift = false })
if type(cfg.key) ~= "string" or cfg.key == "" then cfg.key = "U" end

local function modifiers()
  local m = {}
  if cfg.ctrl then m[#m + 1] = "CONTROL" end
  if cfg.shift then m[#m + 1] = "SHIFT" end
  return m
end

DCT.key(cfg.key, modifiers(), function()
  if not DCT.game_state() then return end
  if not DCT.has_authority() then
    DCT.warn("only the host can place an Unlimited Box")
    return
  end
  DCT.log("spawn key pressed (not built yet)")
end)

-- Read-only probe: which supply classes exist in the loaded save.
DCT.test("can see the player and game state", function(check)
  check.ok(DCT.game_state() ~= nil, "game state")
  check.ok(DCT.player() ~= nil, "player controller")
end)

DCT.log("loaded UnlimitedBox")
