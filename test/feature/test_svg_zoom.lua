local app = require "soluna.app"
local file = require "soluna.file"
local preview = require "test.feature.svg_preview_app"

local M = {}

-- Render each zoom and artwork change on a separate frame.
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
				page.files_dropped("asset/svg/gradient.svg|platform/branding/icon.svg")
			elseif frame == 8 then
				app.quit()
				return
			end
			page.frame()
		end,
	}
end

return M
