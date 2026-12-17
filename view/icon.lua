local view = require "core.view"
local icons = require "icon"
local matshape = require "soluna.material.shape"

local args = ...

return function()
	local name = assert(args.name, "missing icon name")
	local icon = assert(icons.get(name), "missing icon " .. tostring(name))
	local color = assert(args.color, "missing icon color")
	-- The view already applies rotation to the entire component at its origin.
	local rotation = args.icon_rotation or 0

	view.canvas({
		width = "100%",
		height = "100%",
	}, function(width, height)
		if width <= 0 or height <= 0 then
			return
		end

		local size = args.size or math.min(width, height)
		local cx = width * 0.5
		local cy = height * 0.5
		local ring = icons.ring(name, size, color)
		if ring then
			view.batch:add(ring, cx, cy)
			return
		end
		view.batch:layer(size / icon.size, rotation, cx, cy)
		for i = 1, #icon.ids do
			view.batch:add(matshape.shape(icon.ids[i], color), -icon.cx, -icon.cy)
		end
		view.batch:layer()
	end)
end
