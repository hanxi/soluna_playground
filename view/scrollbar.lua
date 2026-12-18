local matquad = require "soluna.material.quad"

local WIDTH <const> = 4
local EDGE <const> = 8
local HIT_WIDTH <const> = 12
local MIN_THUMB <const> = 28

return function(batch)
	local bar = { offset = 0 }
	local limit = 0
	local width, track_end, thumb_height, travel
	local track, thumb
	local pointer_y, grab_y

	function bar.scroll_by(delta)
		bar.offset = math.max(0, math.min(limit, bar.offset + delta))
	end

	function bar.resize(w, h, scroll_limit)
		width = w
		limit = scroll_limit
		pointer_y = nil
		bar.scroll_by(0)
		track_end = h - EDGE
		local track_height = track_end - EDGE
		if limit <= 0 or track_height <= MIN_THUMB then
			track, thumb, grab_y = nil, nil, nil
			return
		end
		thumb_height = math.max(MIN_THUMB, math.floor(track_height * h / (h + limit)))
		travel = track_height - thumb_height
		track = matquad.quad(WIDTH, track_height, 0xffcbd5e1)
		thumb = matquad.quad(WIDTH, thumb_height, 0xff64748b)
	end

	function bar.contains(x, y)
		return track ~= nil and x >= width - HIT_WIDTH and x < width and y >= EDGE and y < track_end
	end

	local function thumb_top()
		return EDGE + travel * bar.offset / limit
	end

	local function drag_to(y)
		bar.offset = math.max(0, math.min(limit, (y - grab_y - EDGE) / travel * limit))
	end

	function bar.pointer(x, y)
		pointer_y = bar.contains(x, y) and y or nil
		if grab_y then
			drag_to(y)
			return true
		end
		return pointer_y ~= nil
	end

	function bar.mouse_button(button, state)
		if button ~= 0 then return false end
		if state == 1 and pointer_y then
			local y = pointer_y - thumb_top()
			grab_y = y >= 0 and y < thumb_height and y or thumb_height / 2
			drag_to(pointer_y)
			return true
		elseif state == 0 and grab_y then
			grab_y = nil
			return true
		end
		return false
	end

	function bar.draw()
		if track then
			local x = width - EDGE
			batch:add(track, x, EDGE)
			batch:add(thumb, x, thumb_top())
		end
	end

	return bar
end
