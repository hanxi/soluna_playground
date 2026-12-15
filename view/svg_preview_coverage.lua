local soluna = require "soluna"
---@diagnostic disable-next-line: unresolved-require
local material = require "playground.material.svg_resolve"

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

-- One transparent target for the stage and the whole size strip. Each cell
-- includes a CSS pixel of padding so the resolve covers fractional edges.
---@param strip_sizes integer[]
---@param draw_mesh fun(batch: ViewBatch, mesh: SvgMesh, size: number, cx: number, cy: number, tint: integer?)
function M.new(strip_sizes, draw_mesh)
	---@type integer?, integer?
	local pass, sprite
	---@type SvgCoverageScene?
	local scene
	---@type {x: integer, y: integer, size: integer, extent: integer}[]
	local strip = {}
	local stage_extent = 0
	---@type string[]
	local strip_commands = {}
	local dirty, drawn = false, false

	---@param extent integer
	local function layout(extent)
		-- Pack the largest thumbnails first, wrapping into shelves as needed.
		local double_thumbnail = 2 * (strip_sizes[#strip_sizes] + 2) * ICON_SCALE
		local width = extent > double_thumbnail and extent or double_thumbnail
		local x, y, shelf = 0, extent, 0
		strip = {}
		for i = #strip_sizes, 1, -1 do
			local thumbnail = strip_sizes[i]
			local cell = (thumbnail + 2) * ICON_SCALE
			if x + cell > width then
				x, y, shelf = 0, y + shelf, 0
			end
			strip[i] = { x = x, y = y, size = thumbnail, extent = cell }
			x = x + cell
			if cell > shelf then
				shelf = cell
			end
		end
		local height = y + shelf
		if not pass then
			pass, sprite = soluna.target(width, height)
		else
			soluna.resize_target(pass, width, height)
		end
		strip_commands = {}
		for i, cell in ipairs(strip) do
			strip_commands[i] = material.resolve(sprite, cell.x, cell.y, cell.extent, cell.extent, ICON_SCALE)
		end
		stage_extent = extent
	end

	---@param mesh SvgMesh
	---@param size integer
	---@param stage_color integer?
	---@param strip_color integer?
	---@return string, string[]
	local function select(mesh, size, stage_color, strip_color)
		local current = scene
		if not current or current.mesh ~= mesh or current.size ~= size
			or current.stage_color ~= stage_color or current.strip_color ~= strip_color then
			local scale = size <= strip_sizes[#strip_sizes] and ICON_SCALE or LARGE_SCALE
			local extent = (size + 2) * scale
			if stage_extent ~= extent then
				layout(extent)
			end
			current = {
				mesh = mesh,
				size = size,
				scale = scale,
				stage_color = stage_color,
				strip_color = strip_color,
				command = material.resolve(sprite, 0, 0, extent, extent, scale),
			}
			scene = current
			dirty, drawn = true, false
		end
		return current.command, strip_commands
	end

	---@param batch SvgCoverageBatch
	local function prepare(batch)
		local current = scene
		if not current or not dirty then
			return
		end
		local ready = soluna.shapes_ready(current.mesh.ids)
		if drawn and not ready then
			return
		end
		dirty, drawn = not ready, true
		batch:pass(assert(pass))
		local center = stage_extent * 0.5
		draw_mesh(batch, current.mesh, current.size * current.scale, center, center, current.stage_color)
		for _, cell in ipairs(strip) do
			local half_cell = cell.extent * 0.5
			draw_mesh(batch, current.mesh, cell.size * ICON_SCALE, cell.x + half_cell, cell.y + half_cell, current.strip_color)
		end
		batch:pass(1)
	end

	return { select = select, prepare = prepare }
end

return M
