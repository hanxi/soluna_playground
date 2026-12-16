local app = require "soluna.app"
local file = require "soluna.file"
local preview = require "test.feature.svg_preview_app"

local M = {}

-- Render each size on a separate frame. The first change used to call
-- resize_target unconditionally on engines without that API.
function M.app(args)
	local page = preview(args)
	local frame = 0
	return {
		frame = function()
			frame = frame + 1
			if frame == 2 then
				page.mouse_scroll(-1)
			elseif frame == 3 then
				page.mouse_scroll(1)
			elseif frame == 4 then
				page.clipboard_pasted(assert(file.load "asset/svg/gradient.svg"))
			elseif frame == 5 then
				page.mouse_scroll(-1)
			elseif frame == 6 then
				page.clipboard_pasted(assert(file.load "platform/branding/icon.svg"))
			elseif frame == 7 then
				app.quit()
				return
			end
			page.frame()
		end,
	}
end

return M
