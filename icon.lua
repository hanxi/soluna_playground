-- The icon set: every asset/icons/<name>.svg becomes a set of shape ids that
-- `view/icon` can draw at any size. See svgasset.lua for the loading pipeline.

local svgasset = require "svgasset"
---@diagnostic disable-next-line: unresolved-require
local matring = require "playground.material.ring"

local M = {}

local icons = {}
local names = {}
local loaded_dir

-- asset/icons/circle.svg has inner and outer radii of 8 and 10 SVG units.
-- Other icon directories may use the same name for different artwork.
---@param name string
---@param size number
---@param color integer
---@return string?
function M.ring(name, size, color)
	if loaded_dir == "asset/icons" and name == "circle" and size > 0 then
		return matring.ring(size * 0.5, size * 0.4, color)
	end
end

function M.init(dir)
	dir = dir or "asset/icons"
	if loaded_dir == dir then
		return
	end
	loaded_dir = dir
	names, icons = svgasset.load(dir)
end

---@param name string
---@return table?
function M.get(name)
	return icons[name]
end

---@return string[]
function M.list()
	return names
end

return M
