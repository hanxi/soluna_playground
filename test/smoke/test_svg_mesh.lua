local svgasset = require "svgasset"

local M = {}

function M.run()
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
