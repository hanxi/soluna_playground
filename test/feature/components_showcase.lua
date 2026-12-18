local view = require "core.view"
local showcase_layout = require "test.feature.showcase_layout"

local args = ...

local PAGE_BG <const> = 0xfff3f4f6
local CARD_BG <const> = 0xffffffff
local TEXT <const> = 0xff111827
local MUTED <const> = 0xff6b7280
local LINE <const> = 0xffe5e7eb
local PRIMARY <const> = 0xff2563eb
local PRIMARY_HOVER <const> = 0xff1d4ed8
local PRIMARY_PRESSED <const> = 0xff1e40af
local WIDE_TOP_ROW_WIDTH <const> = 1068

local nav_items <const> = {
	{
		id = "overview",
		icon = "circle",
		label = "Overview",
	},
	{
		id = "settings",
		icon = "wrench",
		label = "Settings",
	},
	{
		id = "activity",
		icon = "clock",
		label = "Activity",
	},
}

local select_options <const> = {
	{
		value = "small",
		label = "Small",
	},
	{
		value = "medium",
		label = "Medium",
	},
	{
		value = "large",
		label = "Large",
	},
}

local selected_nav = view.value "settings"
local selected_size = view.value "medium"
local select_open = view.value(false)
local enabled_toggle = view.value(true)
local disabled_toggle = view.value(false)
local button_clicks = view.value(0)

local function card(title, subtitle, layout, children)
	local style = {
	}
	for key, value in pairs(layout) do
		style[key] = value
	end

	view.box(style, function()
		view.mount("view/surface", {
			position = "absolute",
			left = 0,
			top = 0,
			width = "100%",
			height = "100%",
			fill = CARD_BG,
			radius = 10,
		})
		view.vbox({
			width = "100%",
			height = "100%",
			padding = 18,
			gap = 12,
		}, function()
			view.text(title, {
				width = "100%",
				height = 26,
				size = 20,
				color = TEXT,
				align = "LV",
			})
			view.text(subtitle, {
				width = "100%",
				height = 22,
				size = 14,
				color = MUTED,
				align = "LV",
			})
			view.box {
				width = "100%",
				height = 1,
				background = LINE,
			}
			children()
		end)
	end)
end

---@param width number
---@param button_width number
local function render_buttons_card(width, button_width)
	card("Buttons", "Button styles and states.", {
		width = width,
		height = "100%",
	}, function()
		view.hbox({
			width = "100%",
			height = 42,
			gap = 12,
			alignItems = "center",
		}, function()
			view.mount("view/button", {
				label = "Default",
				width = button_width,
				height = 36,
				on_click = function()
					button_clicks(button_clicks() + 1)
				end,
			})
			view.mount("view/button", {
				label = "Primary",
				width = button_width,
				height = 36,
				background = PRIMARY,
				hover_background = PRIMARY_HOVER,
				pressed_background = PRIMARY_PRESSED,
				text_color = 0xffffffff,
				on_click = function()
					button_clicks(button_clicks() + 1)
				end,
			})
		end)
		view.hbox({
			width = "100%",
			height = 42,
			gap = 12,
			alignItems = "center",
		}, function()
			view.mount("view/icon_button", {
				name = "pencil",
				width = 36,
				height = 36,
				on_click = function()
					button_clicks(button_clicks() + 1)
				end,
			})
			view.mount("view/icon_button", {
				name = "close",
				width = 36,
				height = 36,
				enabled = false,
			})
			view.mount("view/button", {
				label = "Disabled",
				width = button_width,
				height = 36,
				enabled = false,
			})
		end)
		view.text("Clicks: " .. tostring(button_clicks()), {
			width = "100%",
			height = 24,
			size = 14,
			color = MUTED,
			align = "LV",
		})
	end)
end

---@param width number
---@param nav_width number
---@param active_nav string
local function render_navigation_card(width, nav_width, active_nav)
	card("Navigation", "Select an item below.", {
		width = width,
		height = "100%",
	}, function()
		view.vbox({
			width = nav_width,
			height = 172,
			gap = 8,
		}, function()
			view.box({
				width = nav_width,
				height = 136,
			}, function()
				view.mount("view/surface", {
					position = "absolute",
					left = 0,
					top = 0,
					width = "100%",
					height = "100%",
					fill = 0xfff9fafb,
					radius = 8,
				})
				view.vbox({
					width = nav_width,
					height = 136,
					padding = 8,
					gap = 4,
				}, function()
					for i = 1, #nav_items do
						local item = nav_items[i]
						view.mount("view/nav_item", {
							key = item.id,
							id = item.id,
							icon = item.icon,
							label = item.label,
							width = "100%",
							height = 36,
							active = item.id == active_nav,
							on_select = function(id)
								selected_nav(id)
							end,
						})
					end
				end)
			end)
			view.box({
				width = "100%",
				height = 24,
				paddingLeft = 8,
			}, function()
				view.text("Selected: " .. active_nav, {
					width = "100%",
					height = "100%",
					size = 14,
					color = MUTED,
					align = "LV",
				})
			end)
		end)
	end)
end

---@param layout table
---@param label_width number
---@param value_width number
---@param row_gap number
---@param toggle_value boolean
---@param disabled_value boolean
---@param refs table?
local function render_toggle_card(layout, label_width, value_width, row_gap, toggle_value, disabled_value, refs)
	card("Toggle", "Enabled and disabled switches.", layout, function()
		view.hbox({
			width = "100%",
			height = 38,
			gap = row_gap,
			alignItems = "center",
		}, function()
			view.text("Enabled", {
				width = label_width,
				height = "100%",
				size = 15,
				color = TEXT,
				align = "LV",
			})
			view.mount("view/toggle", {
				ref = refs and refs.enabled_toggle,
				width = 54,
				height = 28,
				checked = toggle_value,
				on_change = function(next_value)
					enabled_toggle(next_value)
				end,
			})
			view.text(tostring(toggle_value), {
				width = value_width,
				height = "100%",
				size = 14,
				color = MUTED,
				align = "LV",
			})
		end)
		view.hbox({
			width = "100%",
			height = 38,
			gap = row_gap,
			alignItems = "center",
		}, function()
			view.text("Disabled", {
				width = label_width,
				height = "100%",
				size = 15,
				color = TEXT,
				align = "LV",
			})
			view.mount("view/toggle", {
				ref = refs and refs.disabled_toggle,
				width = 54,
				height = 28,
				checked = disabled_value,
				enabled = false,
			})
			view.text(tostring(disabled_value), {
				width = value_width,
				height = "100%",
				size = 14,
				color = MUTED,
				align = "LV",
			})
		end)
	end)
end

local function render_top_rows(page, active_nav, toggle_value, disabled_value, refs)
	local columns = page.columns
	local compact = page.width < WIDE_TOP_ROW_WIDTH
	local width = compact and (page.width - page.gap * (columns - 1)) / columns or 340
	local function buttons()
		render_buttons_card(width, compact and 104 or 112)
	end
	local function navigation()
		render_navigation_card(width, math.min(236, width - 36), active_nav)
	end
	local function toggle()
		render_toggle_card({
			ref = refs and refs.toggle_card,
			width = columns < 3 and page.width or nil,
			flex = columns == 3 and 1 or nil,
			height = page.toggle,
		}, compact and 80 or 120, compact and 44 or 80, 12, toggle_value, disabled_value, refs)
	end
	local row = { width = "100%", height = page.cards, gap = page.gap }
	if columns == 1 then
		view.hbox(row, buttons)
		view.hbox(row, navigation)
	else
		view.hbox(row, function()
			buttons()
			navigation()
			if columns == 3 then toggle() end
		end)
	end
	if columns < 3 then toggle() end
end

local function render_bottom_rows(page, size_value, open)
	local row = page.row
	local select_width = row and 420 or page.width

	local function render_select_card()
		card("Select", "Choose a size from the menu.", {
			width = select_width,
			height = page.select,
		}, function()
			view.mount("view/select", {
				width = math.min(280, select_width - 36),
				height = 36,
				value = size_value,
				open = open,
				options = select_options,
				on_open_change = function(next_open)
					select_open(next_open)
				end,
				on_change = function(next_value)
					selected_size(next_value)
					select_open(false)
				end,
			})
			if open then return end
			view.text("Selected: " .. size_value, {
				width = "100%",
				height = 24,
				size = 14,
				color = MUTED,
				align = "LV",
			})
		end)
	end

	local function render_composition_card(layout)
		card("Composition", "Parent and child components.", layout, function()
			view.text("Children send events.", {
				width = "100%",
				height = 24,
				size = 15,
				color = TEXT,
				align = "LV",
			})
			view.text("Parents pass updated values.", {
				width = "100%",
				height = 24,
				size = 15,
				color = TEXT,
				align = "LV",
			})
			view.text("Click outside to close the menu.", {
				width = "100%",
				height = 24,
				size = 14,
				color = MUTED,
				align = "LV",
			})
		end)
	end

	if row then
		view.hbox({
			width = "100%",
			height = page.select,
			gap = page.gap,
		}, function()
			render_select_card()
			render_composition_card {
				flex = 1,
				height = "100%",
			}
		end)
		return
	end

	render_select_card()
	render_composition_card {
		width = page.width,
		height = page.composition,
	}
end

return function()
	local width = assert(args.width)
	local height = assert(args.height)
	local active_nav = selected_nav()
	local size_value = selected_size()
	local open = select_open()
	local toggle_value = enabled_toggle()
	local disabled_value = disabled_toggle()
	local refs = args.refs
	local page = showcase_layout(width, height)
	view.box({
		width = width,
		height = height,
		background = PAGE_BG,
	}, function()
		view.vbox({
			position = "absolute",
			left = page.x,
			top = page.y - (args.scroll or 0),
			width = page.width,
			height = page.height,
			gap = page.gap,
		}, function()
			view.text("Component Showcase", {
				width = "100%",
				height = 38,
				size = page.width < 480 and 24 or 30,
				color = TEXT,
				align = "LV",
			})
			view.text("Reactive view examples.", {
				width = "100%",
				height = 24,
				size = 16,
				color = MUTED,
				align = "LV",
			})
			render_top_rows(page, active_nav, toggle_value, disabled_value, refs)
			render_bottom_rows(page, size_value, open)
		end)
	end)
end
