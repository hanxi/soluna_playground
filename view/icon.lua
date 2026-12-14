local view = require "core.view"
local icons = require "icon"
local matshape = require "soluna.material.shape"

local args = ...

return function()
	local name = assert(args.name, "missing icon name")
	local icon = assert(icons.get(name), "missing icon " .. tostring(name))
	local color = assert(args.color, "missing icon color")
	local rotation = args.rotation or 0

	view.canvas({
		width = "100%",
		height = "100%",
	}, function(width, height)
		if width <= 0 or height <= 0 then
			return
		end

		local size = args.size or math.min(width, height)
		local scale = size / icon.size
		local cx = width * 0.5
		local cy = height * 0.5
		-- the icon geometry is kept in svg units, the layer scale turns it
		-- into pixels, so the 1px anti-aliasing fringe never gets blurred
		view.batch:layer(scale, rotation, cx, cy)
		for i = 1, #icon.ids do
			view.batch:add(matshape.shape(icon.ids[i], color), -icon.cx, -icon.cy)
		end
		view.batch:layer()
	end)
end
