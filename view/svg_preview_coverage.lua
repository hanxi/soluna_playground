local soluna = require "soluna"
---@diagnostic disable-next-line: unresolved-require
local material = require "playground.material.svg_resolve"

local STAGE_SIZE <const> = 1568
local LARGE_SCALE <const> = 4
local ICON_SCALE <const> = 8

local M = {}

---@class SvgCoverageScene
---@field mesh SvgMesh
---@field size integer
---@field scale integer
---@field stage_color integer?
---@field strip_color integer?
---@field command string

---@class SvgCoverageBatch: ViewBatch
---@field pass fun(self: SvgCoverageBatch, id: integer)

-- Each cell includes one logical pixel of padding on every side.
-- Pack the thumbnails once, independently of the stage zoom.
---@param strip_sizes integer[]
---@param draw_mesh fun(batch: ViewBatch, mesh: SvgMesh, size: number, cx: number, cy: number, tint: integer?)
function M.new(strip_sizes, draw_mesh)
	local stage_pass, stage_sprite = soluna.target(STAGE_SIZE, STAGE_SIZE)
	local width = 2 * (strip_sizes[#strip_sizes] + 2) * ICON_SCALE
	local strip = {}
	local x, y, shelf = 0, 0, 0
	for i = #strip_sizes, 1, -1 do
		local size = strip_sizes[i]
		local extent = (size + 2) * ICON_SCALE
		if x + extent > width then
			x, y, shelf = 0, y + shelf, 0
		end
		strip[i] = { x = x, y = y, size = size, extent = extent }
		x = x + extent
		shelf = math.max(shelf, extent)
	end

	local strip_pass, strip_sprite = soluna.target(width, y + shelf)
	local strip_commands = {}
	for i, cell in ipairs(strip) do
		strip_commands[i] = material.resolve(strip_sprite, cell.x, cell.y, cell.extent, cell.extent, ICON_SCALE)
	end

	---@type SvgCoverageScene?
	local scene
	---@type SvgCoverageScene?
	local rendered

	---@param mesh SvgMesh
	---@param size integer
	---@param stage_color integer?
	---@param strip_color integer?
	---@return string, string[]
	local function select(mesh, size, stage_color, strip_color)
		local preferred = size <= strip_sizes[#strip_sizes] and ICON_SCALE or LARGE_SCALE
		local scale = math.min(preferred, STAGE_SIZE // (size + 2))
		local extent = (size + 2) * scale
		scene = {
			mesh = mesh,
			size = size,
			scale = scale,
			stage_color = stage_color,
			strip_color = strip_color,
			command = material.resolve(stage_sprite, 0, 0, extent, extent, scale),
		}
		return scene.command, strip_commands
	end

	---@param batch SvgCoverageBatch
	local function prepare(batch)
		local current = scene
		if not current or current == rendered then
			return
		end
		local stage_dirty, strip_dirty = true, true
		if rendered and rendered.mesh == current.mesh then
			stage_dirty = rendered.size ~= current.size or rendered.stage_color ~= current.stage_color
			strip_dirty = rendered.strip_color ~= current.strip_color
		end
		if stage_dirty then
			batch:pass(stage_pass)
			local center = (current.size + 2) * current.scale * 0.5
			draw_mesh(batch, current.mesh, current.size * current.scale, center, center, current.stage_color)
		end
		if strip_dirty then
			batch:pass(strip_pass)
			for _, cell in ipairs(strip) do
				local half_cell = cell.extent * 0.5
				draw_mesh(batch, current.mesh, cell.size * ICON_SCALE, cell.x + half_cell, cell.y + half_cell, current.strip_color)
			end
		end
		if stage_dirty or strip_dirty then
			batch:pass(1)
		end
		rendered = current
	end

	return { select = select, prepare = prepare }
end

return M
