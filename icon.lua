-- The icon set: every asset/icons/<name>.svg becomes a set of shape ids that
-- `view/icon` can draw at any size. See svgasset.lua for the loading pipeline.

local svgasset = require "svgasset"

local M = {}

local icons = {}
local names = {}

function M.init(dir)
	names, icons = svgasset.load(dir or "asset/icons")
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
