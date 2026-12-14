-- Turns the *.svg files of a directory into engine shape ids.
--
-- The pipeline is svg text --(ext.svg)--> path tables --(ext.vg)--> triangle
-- geometry --(soluna.load_shapes)--> shape bank ids. Every part keeps its own
-- id and bbox, and the union bbox is what the viewers use to centre and scale
-- the artwork without measuring pixels.

local soluna = require "soluna"
local file = require "soluna.file"
local svg = require "ext.svg"
local vg = require "ext.vg"

local M = {}

local function union_bbox(parts)
	local minx, miny, maxx, maxy
	for i = 1, #parts do
		local b = parts[i].bbox
		minx = minx and math.min(minx, b[1]) or b[1]
		miny = miny and math.min(miny, b[2]) or b[2]
		maxx = maxx and math.max(maxx, b[3]) or b[3]
		maxy = maxy and math.max(maxy, b[4]) or b[4]
	end
	return minx, miny, maxx, maxy
end

---@param text string
---@param name string
---@return table?
local function build(text, name)
	local paths = svg.parse(text)
	if #paths == 0 then
		return nil
	end
	local parts = vg.geometry(paths)
	if #parts == 0 then
		return nil
	end
	local minx, miny, maxx, maxy = union_bbox(parts)
	local w = maxx - minx
	local h = maxy - miny
	if w <= 0 or h <= 0 then
		return nil
	end
	return {
		name = name,
		parts = #parts,
		ids = soluna.load_shapes(parts),
		minx = minx,
		miny = miny,
		maxx = maxx,
		maxy = maxy,
		width = w,
		height = h,
		cx = (minx + maxx) * 0.5,
		cy = (miny + maxy) * 0.5,
		-- the longest side, so a requested size is the visible size
		size = math.max(w, h),
	}
end

--- Compile svg text straight from memory (clipboard, network, ...).
--- Raises on malformed input, call it with pcall.
---@param text string
---@param name string
---@return table?
function M.load_string(text, name)
	return build(text, name or "svg")
end

---@param path string
---@return table?
function M.load_file(path)
	local data = file.load(path)
	if not data then
		return nil
	end
	return build(data, path)
end

--- Load every `*.svg` of a directory, sorted by file name.
---@param dir string
---@return string[] names
---@return table<string, table> items
function M.load(dir)
	local names, items = {}, {}
	local ok, list = pcall(function()
		local files = {}
		for filename in file.dir(dir) do
			files[#files + 1] = filename
		end
		return files
	end)
	if not ok then
		-- a missing directory is not an error, it just has no assets
		return names, items
	end
	table.sort(list)
	for i = 1, #list do
		local name = list[i]:match "^(.-)%.svg$"
		if name then
			local item = M.load_file(dir .. "/" .. list[i])
			if item then
				items[name] = item
				names[#names + 1] = name
			end
		end
	end
	return names, items
end

return M
