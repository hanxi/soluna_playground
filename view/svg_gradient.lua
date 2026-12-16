-- The preview shows one SVG at a time. Reuse its mask targets across files
-- and zoom levels. A color ramp on the last row shares the mask's sampler.
local soluna = require "soluna"
local matquad = require "soluna.material.quad"
local matshape = require "soluna.material.shape"
local material = require "playground.material.gradient"

local SIZE <const> = 1024
local CONTENT <const> = SIZE - 4
local MAX_MASKS <const> = 8
local M = {}

local function lerp(a, b, t)
	local color = 0
	for shift = 0, 24, 8 do
		local x, y = (a >> shift) & 255, (b >> shift) & 255
		color = color | (math.floor(x + (y - x) * t + 0.5) << shift)
	end
	return color
end

local function draw_ramp(batch, stops)
	local i = 1
	for x = 0, 255 do
		local t = x / 255
		while stops[i + 1] and stops[i + 1][1] <= t do
			i = i + 1
		end
		local a, b = stops[i], stops[i + 1]
		local color = a[2]
		if b and t > a[1] then
			color = lerp(a[2], b[2], (t - a[1]) / (b[1] - a[1]))
		end
		-- A zero alpha byte is RGB shorthand for matquad. Leave the texel clear.
		if color >> 24 ~= 0 then
			batch:add(matquad.quad(1, 1, color), x, SIZE)
		end
	end
end

local function command(sprite, part)
	local x0, y0, x1, y1 = table.unpack(part.bbox)
	local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	local unit = math.max(x1 - x0, y1 - y0) / CONTENT
	local a, b, c, d, e, f = table.unpack(part.paint.xform)
	local radial = part.paint.type == "radial"
	-- NanoSVG projects a linear gradient onto its local Y axis.
	if not radial then
		a, c, e = 0, 0, 0
	end
	local side = SIZE * unit
	local cmd = material.draw(sprite, radial, part.paint.spread,
		a * side, c * side, a * cx + c * cy + e,
		b * side, d * side, b * cx + d * cy + f)
	return { cmd = cmd, cx = cx, cy = cy, unit = unit }
end

function M.new()
	local targets = {}
	local current, commands, warning
	local function prepare(batch, mesh)
		if current == mesh then
			return warning
		end
		local next_commands = {}
		local n = 0
		local message
		for i = 1, #mesh.ids do
			local part = mesh.gradients[i]
			if not part then
				goto continue
			end
			n = n + 1
			if n > MAX_MASKS then
				message = "More than 8 gradient parts. Using flat colors for the rest."
				break
			end
			if not targets[n] then
				local pass, sprite = soluna.target(SIZE, SIZE + 1)
				targets[n] = { pass = pass, sprite = sprite }
			end
			local ok, layer = pcall(command, targets[n].sprite, part)
			if ok then
				layer.pass = targets[n].pass
				next_commands[i] = layer
			else
				message = tostring(layer)
			end
			::continue::
		end
		for i, layer in pairs(next_commands) do
			batch:pass(layer.pass)
			batch:layer(1 / layer.unit, 0, SIZE / 2, SIZE / 2)
			batch:add(matshape.shape(mesh.ids[i], mesh.colors[i]), -layer.cx, -layer.cy)
			batch:layer()
			draw_ramp(batch, mesh.gradients[i].paint.stops)
		end
		batch:pass(1)
		current, commands, warning = mesh, next_commands, message
		return warning
	end

	local function draw(batch, mesh, i)
		local layer = current == mesh and commands[i]
		if layer then
			batch:layer(layer.unit, 0, layer.cx - mesh.cx, layer.cy - mesh.cy)
			batch:add(layer.cmd)
			batch:layer()
		else
			local color = mesh.gradients[i].paint.stops[1][2]
			local alpha = ((color >> 24) * (mesh.colors[i] >> 24) + 127) // 255
			if alpha > 0 then
				batch:add(matshape.shape(mesh.ids[i], (alpha << 24) | (color & 0xffffff)), -mesh.cx, -mesh.cy)
			end
		end
	end
	return { prepare = prepare, draw = draw }
end

return M
