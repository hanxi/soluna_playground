-- The icon set: every asset/icons/<name>.svg becomes a set of shape ids that
-- `view/icon` can draw at any size. See svgasset.lua for the loading pipeline.

local svgasset = require "svgasset"

local M = {}

local icons = {}
local names = {}
local loaded_dir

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
