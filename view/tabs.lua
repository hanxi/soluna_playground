local view = require "core.view"

local args = ...

local items <const> = args.items or {}
local height <const> = args.height or 44

local TEXT <const> = 0xff111827
local LINE <const> = 0xffe5e7eb
local MUTED <const> = 0xff6b7280
local ACTIVE_BG <const> = 0xff2563eb
local ACTIVE_HOVER <const> = 0xff1d4ed8
local ACTIVE_PRESSED <const> = 0xff1e40af
local IDLE_BG <const> = 0xfff3f4f6
local IDLE_HOVER <const> = 0xffe5e7eb
local IDLE_PRESSED <const> = 0xffd1d5db
local IDLE_TEXT <const> = 0xff374151

return function()
	local active = args.active
	local width = args.width or 800
	local compact = width < 470

	view.box({
		width = width,
		height = height,
	}, function()
		view.box({
			position = "absolute",
			left = 0,
			top = 0,
			width = "100%",
			height = "100%",
			background = 0xffffffff,
		})
		view.box({
			position = "absolute",
			left = 0,
			bottom = 0,
			width = "100%",
			height = 1,
			background = LINE,
		})
		view.hbox({
			width = "100%",
			height = "100%",
			alignItems = "center",
			padding = compact and "0 8 0 8" or "0 16 0 16",
			gap = 8,
		}, function()
			if width >= 660 then
				view.text("Soluna Playground", {
					width = 168,
					height = "100%",
					size = 16,
					color = TEXT,
					align = "LV",
				})
				view.box({
					width = 1,
					height = 20,
					background = LINE,
				})
			end
			for i = 1, #items do
				local item = items[i]
				local on = item.id == active
				-- view/button captures its colors at mount time, so the active and
				-- idle looks need distinct keys to swap the instance out
				view.mount("view/button", {
					key = item.id .. (compact and ":short" or "") .. (on and ":active" or ":idle"),
					label = item.label,
					icon = not compact and item.icon or nil,
					padding = compact and 2 or nil,
					width = compact and math.max(1, math.floor((width - 32) / #items)) or item.width,
					height = compact and 36 or 30,
					radius = 6,
					text_size = compact and 12 or 14,
					icon_size = 14,
					background = on and ACTIVE_BG or IDLE_BG,
					hover_background = on and ACTIVE_HOVER or IDLE_HOVER,
					pressed_background = on and ACTIVE_PRESSED or IDLE_PRESSED,
					text_color = on and 0xffffffff or IDLE_TEXT,
					on_click = function()
						if args.on_select then
							args.on_select(item.id)
						end
					end,
				})
			end
			if width < 840 then return end
			view.box({
				flex = 1,
				height = "100%",
			})
			view.text("Soluna · Lua · SVG", {
				width = 150,
				height = "100%",
				size = 12,
				color = MUTED,
				align = "RV",
			})
		end)
	end)
end
