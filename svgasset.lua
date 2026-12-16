-- Turns the *.svg files of a directory into engine shape ids.
--
-- The pipeline is svg text --(ext.svg)--> path tables --(ext.vg)--> triangle
-- geometry --(soluna.load_shapes)--> shape IDs. Every part keeps its own
-- id and bbox, and the union bbox is what the viewers use to centre and scale
-- the artwork without measuring pixels.

local soluna = require "soluna"
local file = require "soluna.file"
local svg = require "ext.svg"
local vg = require "ext.vg"

local M = {}

---@class SvgBounds
---@field minx number
---@field miny number
---@field maxx number
---@field maxy number
---@field width number
---@field height number
---@field cx number
---@field cy number
---@field size number

---@class SvgMesh: SvgBounds
---@field ids integer[]
---@field colors integer[]
---@field gradients? table<integer, table> Paint and bounds by part index

---@class SvgAsset: SvgMesh
---@field name string
---@field paths table[]
---@field parts integer
---@field preview SvgMesh?
---@field preview_error string?
---@field solid_preview SvgMesh?
---@field solid_preview_error string?

local ICON_MESH_SIZE <const> = 96
local CURVE_ERROR <const> = 1 / 8 -- logical pixels, at most half a physical pixel at DPR 4
local DEFAULT_TOLERANCE <const> = 0.25

local used_shapes = 0
local used_vertices = 0

---@param mesh SvgBounds
---@param parts table[]
---@return SvgMesh?
---@return string?
local function upload(mesh, parts)
	local vertices = 0
	local geos = {}
	local colors = {}
	local gradients
	for i = 1, #parts do
		geos[i] = parts[i].geometry
		-- shape_geo_header starts with uint32_t version, uint32_t count.
		local count = string.unpack("=I4", geos[i], 5)
		vertices = vertices + count
		colors[i] = parts[i].color
		if parts[i].gradient then
			gradients = gradients or {}
			gradients[i] = { paint = parts[i].gradient, bbox = parts[i].bbox }
		end
	end
	local settings = soluna.settings()
	if used_shapes + #parts > settings.shape_max or used_vertices + vertices > settings.shape_vertex_max then
		return nil, "SVG geometry exceeds the available shape buffer"
	end
	---@cast mesh SvgMesh
	mesh.ids = soluna.load_shapes(geos)
	mesh.colors = colors
	mesh.gradients = gradients
	used_shapes = used_shapes + #parts
	used_vertices = used_vertices + vertices
	return mesh
end

local function union_bbox(parts)
	local minx, miny, maxx, maxy = table.unpack(parts[1].bbox)
	for i = 2, #parts do
		local b = parts[i].bbox
		minx = math.min(minx, b[1])
		miny = math.min(miny, b[2])
		maxx = math.max(maxx, b[3])
		maxy = math.max(maxy, b[4])
	end
	return minx, miny, maxx, maxy
end

---@return SvgBounds?
local function measure(parts)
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

local function parts_for_size(paths, size, display_size, antialias)
	local tolerance = math.min(DEFAULT_TOLERANCE, CURVE_ERROR * size / display_size)
	local opts = { tolerance = tolerance, antialias = antialias }
	if not paths.gradients then
		return vg.geometry(paths, opts)
	end
	-- VG emits fill before stroke. Keep the association local to each path
	-- because a degenerate stroke or invisible path may produce no part.
	local parts = {}
	for _, path in ipairs(paths) do
		for i, part in ipairs(vg.geometry({ path }, opts)) do
			if i == 1 and path.fill then
				part.gradient = path.fill_gradient
			else
				part.gradient = path.stroke_gradient
			end
			parts[#parts + 1] = part
		end
	end
	return parts
end

---@param text string
---@param name string
---@return SvgAsset?
---@return string?
local function build(text, name)
	local paths = svg.parse(text, { gradients = true })
	if #paths == 0 then
		return nil
	end
	for _, path in ipairs(paths) do
		if path.fill_gradient or path.stroke_gradient then
			paths.gradients = true
			break
		end
	end
	-- Measure in SVG units so tight artwork in a spacious viewBox gets the
	-- same precision as artwork that fills its viewBox.
	local bounds = measure(vg.geometry(paths))
	if not bounds then
		return nil
	end
	local parts = parts_for_size(paths, bounds.size, ICON_MESH_SIZE)
	local mesh = measure(parts)
	if not mesh then
		return nil
	end
	local item, err = upload(mesh, parts)
	if not item then
		return nil, err
	end
	---@cast item SvgAsset
	item.name = name
	item.paths = paths
	item.parts = #parts
	return item
end

--- Reuse a second mesh for all enlarged previews of this asset.
---@param item SvgAsset
---@param size number
---@param max_size number
---@return SvgMesh
---@return string?
function M.preview_mesh(item, size, max_size)
	if size <= ICON_MESH_SIZE then
		return item
	end
	if not item.preview and not item.preview_error then
		local parts = parts_for_size(item.paths, item.size, max_size)
		local mesh = assert(measure(parts), "empty SVG preview mesh")
		item.preview, item.preview_error = upload(mesh, parts)
	end
	return item.preview or item, item.preview_error
end

---@param item SvgAsset
---@param max_size number
---@return SvgMesh?
---@return string?
function M.solid_preview(item, max_size)
	if not item.solid_preview and not item.solid_preview_error then
		local parts = parts_for_size(item.paths, item.size, max_size, false)
		local mesh = measure(parts)
		if mesh then
			item.solid_preview, item.solid_preview_error = upload(mesh, parts)
		else
			item.solid_preview_error = "empty SVG preview mesh"
		end
	end
	return item.solid_preview, item.solid_preview_error
end

--- Compile svg text straight from memory (clipboard, network, ...).
--- Raises on malformed input, call it with pcall.
---@param text string
---@param name string
---@return SvgAsset?
---@return string?
function M.load_string(text, name)
	return build(text, name or "svg")
end

---@param path string
---@return SvgAsset?
---@return string?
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
---@return table<string, SvgAsset> items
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
