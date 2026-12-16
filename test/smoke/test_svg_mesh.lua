local soluna = require "soluna"
local svgasset = require "svgasset"

local M = {}

local function mesh_format()
	local points = string.pack("=ffffff", 0, 0, 8, 0, 0, 8)
	local edge = string.pack("=fffff", 0, 0, 0, 0, 1):rep(3)
	local function mesh(format, vertices, count)
		return string.pack("=I4I4I4", 1, count, format) .. vertices
	end
	local plain = mesh(0, points, 3)
	local first = soluna.load_shapes { plain }
	for _, invalid in ipairs {
		{ geometry = plain },
		123,
		string.pack("=I4I4I4", 2, 3, 0) .. points, -- unsupported version
		string.pack("=I4I4ffffI4", 1, 3, 0, 0, 8, 8, 0) .. points, -- extra bounds
		mesh(0, points:sub(1, -2), 3),
		mesh(0, points, 2),
		mesh(2, points, 3),
	} do
		assert(not pcall(soluna.load_shapes, { plain, invalid }))
	end
	local ids = soluna.load_shapes { plain, mesh(1, edge, 3) }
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
			<rect width="24" height="24" fill="#112233" fill-opacity="0"/>
			<rect x="4" y="4" width="16" height="16" fill="#e13024" stroke="#2457e1" stroke-width="2"/>
			<rect x="8" y="8" width="8" height="8" fill="#149ace" opacity="0.5" stroke="red" stroke-opacity="0"/>
		</svg>
	]])
	assert(#paint.ids == 3 and #paint.colors == 3)
	assert(paint.colors[1] == 0xffe13024 and paint.colors[2] == 0xff2457e1)
	assert(paint.colors[3] == 0x80149ace)
	-- Invisible parts must not enlarge the bounds used to center the preview.
	assert(paint.minx == 3 and paint.miny == 3 and paint.maxx == 21 and paint.maxy == 21)
	local invisible = svgasset.load_string [[
		<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
			<circle cx="12" cy="12" r="8" fill="red" stroke="blue" opacity="0"/>
		</svg>
	]]
	assert(invisible == nil)

	local mixed = assert(svgasset.load_string [[
		<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">
			<defs>
				<linearGradient id="fade">
					<stop offset="0" stop-color="#225599" stop-opacity="0"/>
					<stop offset="1" stop-color="#ff7832"/>
				</linearGradient>
			</defs>
			<rect width="10" height="10" fill="url(#fade)" stroke="#abcdef" opacity="0.5"/>
			<circle cx="20" cy="20" r="6" fill="#123456" stroke="url(#fade)"/>
		</svg>
	]])
	local function check_layers(mesh)
		assert(#mesh.ids == 4 and mesh.colors[1] == 0x80ffffff)
		assert(mesh.colors[2] == 0x80abcdef and mesh.colors[3] == 0xff123456)
		assert(mesh.gradients[1].paint.stops[1][2] == 0x00225599)
		assert(not mesh.gradients[2] and not mesh.gradients[3])
		assert(mesh.gradients[4].paint.stops[2][2] == 0xffff7832)
	end
	check_layers(mixed)
	check_layers(svgasset.preview_mesh(mixed, 512, 768))
	check_layers(assert(svgasset.solid_preview(mixed, 768)))
end

return M
