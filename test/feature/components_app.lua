local soluna = require "soluna"
local font = require "core.font"
local icon = require "icon"
local mattext = require "soluna.material.text"
local sfont = require "soluna.font"

return function(args)
	soluna.set_window_title "Component Showcase"
	icon.init "asset/icons"

	local view = require "core.view".new {
		w = args.width,
		h = args.height,
	}

	local FRAME_DT <const> = 1 / 60
	local HUD_W <const> = 180
	local HUD_H <const> = 24
	local layout = require "test.feature.showcase_layout"
	local page = layout(args.width, args.height)
	local batch = args.batch
	local scrollbar = require "view.scrollbar"(batch)
	scrollbar.resize(args.width, args.height, page.limit)
	local C = {
		scroll_by = scrollbar.scroll_by,
		scrollbar_at = scrollbar.contains,
	}
	local MUTED <const> = 0xff6b7280
	local fontid <const> = assert(font.load()).id
	local stats_text <const> = mattext.block(sfont.cobj(), fontid, 14, MUTED, "RV")
	local stats_count = -1
	local stats_label

	local root = view:mount("test/feature/components_showcase", {
		width = args.width,
		height = args.height,
	})

	function C.mouse_scroll(y)
		C.scroll_by(-y * 48)
	end

	function C.window_resize(w, h)
		local columns = page.columns
		page = layout(w, h)
		scrollbar.resize(w, h, page.limit)
		if columns ~= page.columns then scrollbar.scroll_by(-scrollbar.offset) end
		view:resize(w, h)
		root.args.width = w
		root.args.height = h
	end

	function C.mouse_move(x, y)
		if scrollbar.pointer(x, y) then
			view:pointer(-1, -1)
			return
		end
		view:pointer(x, y)
	end

	function C.mouse_button(button, state)
		if not scrollbar.mouse_button(button, state) then
			view:mouse_button(button, state)
		end
	end

	local function draw_statistics()
		local render_count = view:statistics().render_count
		if render_count ~= stats_count then
			stats_count = render_count
			stats_label = stats_text("View renders: " .. tostring(render_count), HUD_W, HUD_H)
		end
		if page.width >= 520 then
			batch:add(stats_label, page.x + page.width - HUD_W, page.y + 7 - scrollbar.offset)
		end
	end

	function C.frame()
		root.args.scroll = scrollbar.offset
		view:update(FRAME_DT)

		view:draw(batch)
		draw_statistics()
		scrollbar.draw()
	end

	return C
end
