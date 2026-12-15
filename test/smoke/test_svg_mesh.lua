local soluna = require "soluna"
local svgasset = require "svgasset"

local M = {}

local function mesh_format()
	local points = string.pack("=ffffff", 0, 0, 8, 0, 0, 8)
	local edge = string.pack("=fffff", 0, 0, 0, 0, 1):rep(3)
	local function mesh(format, vertices, count, size)
		return string.pack("=I4I4ffffI4", 1, count, 0, 0, size, size, format) .. vertices
	end
	local plain = mesh(0, points, 3, 8)
	local first = soluna.load_shapes { plain }
	for _, invalid in ipairs {
		mesh(0, points:sub(1, -2), 3, 8),
		mesh(0, points, 2, 8),
		mesh(2, points, 3, 8),
	} do
		assert(not pcall(soluna.load_shapes, { plain, invalid }))
	end
	local ids = soluna.load_shapes { plain, mesh(1, edge, 3, 8) }
	assert(ids[1] == first[1] + 1 and ids[2] == first[1] + 2)
end

function M.run()
	mesh_format()
	local circle = assert(svgasset.load_file "asset/icons/circle.svg")
	assert(svgasset.preview_mesh(circle, 24, 768) == circle)
	assert(svgasset.preview_mesh(circle, 96, 768) == circle)

	local enlarged = svgasset.preview_mesh(circle, 512, 768)
	assert(#enlarged.ids == #circle.ids)
	assert(enlarged.ids[1] ~= circle.ids[1])
	assert(svgasset.preview_mesh(circle, 384, 768) == enlarged)
	assert(svgasset.preview_mesh(circle, 24, 768) == circle)
	assert(math.abs(enlarged.width - enlarged.height) < 0.01)

	local paint = assert(svgasset.load_string [[
		<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
			<circle cx="12" cy="12" r="8" fill="#e13024" stroke="#2457e1"/>
		</svg>
	]])
	assert(paint.colors[1] == 0xffe13024 and paint.colors[2] == 0xff2457e1)
end

return M
