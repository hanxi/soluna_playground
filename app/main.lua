-- Release entry: a tab bar on top, one cached demo page below.
--
-- The three demos under test/feature were written as standalone apps selected
-- by the TEST_NAME environment variable, which does not exist in a browser or
-- in an Android apk. This shell mounts them on demand, shifts their content
-- down by the tab bar (through a batch layer) and routes input to the visible
-- page.

local soluna = require "soluna"
local icon = require "icon"
local view = require "core.view"

local TAB_H <const> = 44
local FRAME_DT <const> = 1 / 60

local PAGES = {
	{
		id = "components",
		label = "Components",
		icon = "circle",
		width = 132,
		module = "test.feature.components_app",
	},
	{
		id = "svg",
		label = "SVG Preview",
		icon = "pencil",
		width = 136,
		module = "test.feature.svg_preview_app",
	},
	{
		id = "performance",
		label = "Performance",
		icon = "clock",
		width = 146,
		module = "test.feature.performance_app",
	},
}

local platform <const> = soluna.platform
local DESKTOP <const> = platform == "windows" or platform == "macos" or platform == "linux"

local args = ...
local batch = args.batch
local screen = {
	w = args.width or 1200,
	h = args.height or 800,
}

if DESKTOP then
	local png = require("soluna.file").load "platform/branding/icon-192.png"
	if png then
		local ok, pixels, w, h = pcall(require("soluna.image").load, png)
		if ok and pixels then
			soluna.set_icon {
				data = pixels,
				w = w,
				h = h,
			}
		end
	end
end

local function page_height()
	return math.max(screen.h - TAB_H, 1)
end

local function page_module(id)
	for i = 1, #PAGES do
		if PAGES[i].id == id then
			return PAGES[i].module
		end
	end
	error("unknown page " .. tostring(id))
end

icon.init "asset/icons"
soluna.set_window_title "Soluna Playground"

local shell = view.new {
	w = screen.w,
	h = TAB_H,
}

local tabs_root
local states = {}
local active_id = PAGES[1].id
local bar_down = false

local function ensure_page(id)
	local state = states[id]
	if state then
		return state
	end
	local cb = require(page_module(id)) {
		width = screen.w,
		height = page_height(),
		batch = batch,
	}
	state = {
		cb = cb,
	}
	states[id] = state
	return state
end

local function current()
	local state = states[active_id]
	return state and state.cb
end

local function switch(id)
	if id == active_id then
		return
	end
	active_id = id
	if tabs_root then
		tabs_root.args.active = id
	end
	ensure_page(id)
	soluna.set_window_title "Soluna Playground"
end

tabs_root = shell:mount("view/tabs", {
	width = screen.w,
	height = TAB_H,
	items = PAGES,
	active = active_id,
	on_select = function(id)
		switch(id)
	end,
})
ensure_page(active_id)
soluna.set_window_title "Soluna Playground"

local C = {}

	function C.frame()
		shell:update(FRAME_DT)
		local cb = current()
		if cb and cb.frame then
			if cb.prepare_frame then
				cb.prepare_frame()
			end
			batch:layer(1, 0, 0, TAB_H)
			cb.frame()
			batch:layer()
		end
		shell:draw(batch)
	end

	function C.window_resize(w, h)
		screen.w = w
		screen.h = h
		shell:resize(w, TAB_H)
		if tabs_root then
			tabs_root.args.width = w
		end
		for _, state in pairs(states) do
			if state.cb.window_resize then
				state.cb.window_resize(w, page_height())
			end
		end
	end

	function C.mouse_move(x, y)
		shell:pointer(x, y)
		local cb = current()
		if cb and cb.mouse_move then
			cb.mouse_move(x, y - TAB_H)
		end
	end

	function C.mouse_button(button, state)
		if state == 1 then
			local y = shell.pointer_y
			bar_down = y ~= nil and y < TAB_H
		end
		if bar_down then
			shell:mouse_button(button, state)
			if state == 0 then
				bar_down = false
			end
			return
		end
		local cb = current()
		if cb and cb.mouse_button then
			cb.mouse_button(button, state)
		end
	end

	function C.mouse_scroll(y, x)
		local cb = current()
		if cb and cb.mouse_scroll then
			cb.mouse_scroll(y, x)
		end
	end

	function C.key(keycode, state)
		local cb = current()
		if cb and cb.key then
			cb.key(keycode, state)
		end
	end

	function C.clipboard_pasted(text)
		local cb = current()
		if cb and cb.clipboard_pasted then
			cb.clipboard_pasted(text)
		end
	end

	function C.files_dropped(files)
		local cb = current()
		if cb and cb.files_dropped then
			cb.files_dropped(files)
		end
	end

-- Cancel a pending click once a vertical drag starts on a scrollable page.
local touch_y
local touch_scrollbar
local dragging = false

function C.touch_begin(x, y)
	local cb = current()
	local page_y = y - TAB_H
	touch_scrollbar = cb and cb.scrollbar_at and cb.scrollbar_at(x, page_y)
	touch_y = page_y >= 0 and cb and cb.scroll_by and not touch_scrollbar and y or nil
	dragging = false
	C.mouse_move(x, y)
	C.mouse_button(0, 1)
end

function C.touch_moved(x, y)
	if touch_y and (dragging or math.abs(y - touch_y) > 8) then
		if not dragging then
			C.mouse_move(-1, -1)
			C.mouse_button(0, 0)
			dragging = true
		end
		current().scroll_by(touch_y - y)
		touch_y = y
	else
		C.mouse_move(x, y)
	end
end

function C.touch_end(x, y)
	if not dragging then
		C.mouse_move(x, y)
		C.mouse_button(0, 0)
	end
	touch_y = nil
	touch_scrollbar = nil
	dragging = false
end

function C.touch_cancelled()
	if touch_scrollbar then
		C.mouse_button(0, 0)
		touch_scrollbar = nil
	else
		C.touch_end(-1, -1)
	end
end

return C
