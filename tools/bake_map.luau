-- lune run tools/bake_map  ->  assets/Map.rbxm
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Sim = require("../tests/RobloxSim")

local sim = Sim.new({ Instance = roblox.Instance })
sim.mount("src/shared", "Shared", sim.service("ReplicatedStorage"))
local builder = sim.require(sim.mount("tools/MapBuilder.luau", "MapBuilder.luau", sim.service("ServerStorage")), { side = "server" })
local map = builder.build()

local parts = 0
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
fs.writeFile("assets/Map.rbxm", roblox.serializeModel({ map }))
print(`Map.rbxm: {parts} parts, {#map:GetDescendants()} instances`)
