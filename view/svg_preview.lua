-- SVG inspector: use the icon mesh for the size strip and a finer mesh when
-- the stage zooms beyond icon sizes.
--
-- The picker lists built-in icons and SVG assets, followed by imported artwork.

local view = require "core.view"
local soluna = require "soluna"
local icon = require "icon"
local svgasset = require "svgasset"
local picker = require "view.svg_picker"
local matquad = require "soluna.material.quad"
local matshape = require "soluna.material.shape"

local platform <const> = soluna.platform

local args = ...

local PAGE_BG <const> = 0xfff3f4f6
local PANEL_BG <const> = 0xffffffff
local TEXT <const> = 0xff111827
local MUTED <const> = 0xff6b7280
local GRID <const> = 0xffeef2f7
local ACCENT <const> = 0xff2563eb

-- layout metrics, kept in one place because the zoom ladder has to know the
-- stage size before the stage itself is rendered
local HEADER_H <const> = 40
local PICKER_W <const> = 176

local ZOOM_SIZES <const> = { 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768 }
local STRIP_SIZES <const> = { 12, 16, 20, 24, 32, 40, 48, 64, 96 }
local MAX_ZOOM <const> = ZOOM_SIZES[#ZOOM_SIZES]

local TILE <const> = 32
local tile_light = matquad.quad(TILE, TILE, 0xfffbfdff)
local tile_dark = matquad.quad(TILE, TILE, GRID)

local function layout()
	local width, height = args.width or 1200, args.height or 800
	local compact = width < 600
	local small = compact or height < 480
	local padding = small and 12 or 24
	local gap = small and 8 or 16
	local footer = height < 360 and 0 or (small and 48 or 96)
	local w = width - padding * 2
	local h = height - padding * 2 - HEADER_H - gap
	if footer > 0 then h = h - footer - gap end
	if compact then
		h = h - HEADER_H - gap
	else
		w = w - PICKER_W - gap
	end
	return {
		width = width, compact = compact, padding = padding, gap = gap,
		footer = footer, height = h,
		cap = math.max(ZOOM_SIZES[1], math.floor(math.min(w, h) * 0.95)),
	}
end

local function max_level(cap)
	local index = 1
	for i = 1, #ZOOM_SIZES do
		if ZOOM_SIZES[i] <= cap then
			index = i
		end
	end
	return index
end

---@class SvgPreviewEntry: SvgAsset
---@field key string
---@field label string
---@field group string
---@field icon_name string?

---@type SvgPreviewEntry[]
local entries = {}

local function add_group(tag, title, names, get)
	for i = 1, #names do
		local name = names[i]
		---@type SvgPreviewEntry
		local item = assert(get(name))
		item.key = tag .. ":" .. name
		item.label = name
		item.group = title
		-- only the icon set is guaranteed to be a square 24px glyph
		item.icon_name = tag == "icon" and name or nil
		entries[#entries + 1] = item
	end
end

-- the app already ran `icon.init`, so the icon shapes are loaded once
add_group("icon", "icons", icon.list(), icon.get)
do
	local names, items = svgasset.load "asset/svg"
	local logo = svgasset.load_file "platform/branding/icon.svg"
	if logo then
		names[#names + 1] = "Soluna logo"
		items["Soluna logo"] = logo
	end
	add_group("asset", "svg assets", names, function(name)
		return items[name]
	end)
end

local initial_cap = layout().cap
local level = view.value(max_level(initial_cap))
local selected = view.value(1)
local anchor = view.value(1)
local input_hint = "Paste SVG text (Ctrl+V or Cmd+V), or drop an SVG file here."
if platform == "wasm" then
	input_hint = "Paste SVG text (Ctrl+V or Cmd+V)."
elseif platform == "android" then
	input_hint = "Pick an SVG from the list."
end
local status = view.value(input_hint)

local function select_entry(index)
	anchor(index)
	selected(index)
	status(input_hint)
end

-- refreshed on every render, the buttons only need it once they are clicked
local current_cap = initial_cap

local function zoom_by(delta)
	local limit = max_level(current_cap)
	local displayed = math.min(level(), limit)
	level(math.max(1, math.min(displayed + delta, limit)))
end

local input_n = 0

-- compile svg text from the outside world (clipboard paste, dropped file)
local function add_input(name, text)
	if type(text) ~= "string" or #text == 0 then
		status(("%s: empty input, nothing to compile"):format(name))
		return
	end
	local ok, item, err = pcall(svgasset.load_string, text, name)
	if not ok or item == nil then
		status(("%s: %s"):format(name, ok and (err or "no path found") or tostring(item)))
		return
	end
	---@cast item SvgPreviewEntry
	input_n = input_n + 1
	item.key = "input:" .. input_n
	item.label = name
	item.group = "input"
	entries[#entries + 1] = item
	select_entry(#entries)
	status(("%s: %d part(s), %d x %d"):format(name, #item.ids, math.floor(item.width + 0.5), math.floor(item.height + 0.5)))
end

-- Keep the displayed page independent of the selected artwork.
local list
local function previous_page()
	if list and list.previous then
		anchor(list.previous)
	end
end

local function next_page()
	if list and list.next then
		anchor(list.next)
	end
end

if args.controls then
	args.controls.show_selected = function()
		anchor(selected())
	end
	args.controls.scroll = function(dy, x, y)
		local page = layout()
		local top = page.padding + HEADER_H + page.gap
		if not page.compact and x and y and x >= page.padding and x < page.padding + PICKER_W
			and y >= top and y < top + page.height then
			if dy > 0 then
				previous_page()
			elseif dy < 0 then
				next_page()
			end
		elseif dy ~= 0 then
			zoom_by(dy > 0 and 1 or -1)
		end
	end
	args.controls.add_svg = add_input
end

local gradients = require "view.svg_gradient".new()

local function draw_checkerboard(width, height)
	for y = 0, height - 1, TILE do
		local light = y % (TILE * 2) == 0
		for x = 0, width - 1, TILE do
			local tile = light and tile_light or tile_dark
			if x + TILE > width or y + TILE > height then
				tile = matquad.quad(math.min(TILE, width - x), math.min(TILE, height - y),
					light and 0xfffbfdff or GRID)
			end
			view.batch:add(tile, x, y)
			light = not light
		end
	end
end

---@param batch ViewBatch
---@param item SvgMesh
---@param size number
---@param cx number
---@param cy number
---@param tint integer?
local function draw_mesh(batch, item, size, cx, cy, tint)
	batch:layer(size / item.size, 0, cx, cy)
	for i = 1, #item.ids do
		local color = tint or item.colors[i]
		---@cast color integer
		if not tint and item.gradients and item.gradients[i] then
			gradients.draw(batch, item, i)
		elseif color >> 24 ~= 0 then
			batch:add(matshape.shape(item.ids[i], color), -item.cx, -item.cy)
		end
	end
	batch:layer()
end

local use_coverage = args.controls and (soluna.settings().sample_count or 1) <= 1
local coverage

---@class SvgPreviewRequest
---@field item SvgPreviewEntry
---@field size integer
---@field stage_color integer?
---@field strip_color integer?

---@class SvgPreviewResult
---@field request SvgPreviewRequest
---@field mesh SvgMesh
---@field error string?
---@field stage string?
---@field strip string[]?

---@type SvgPreviewRequest?
local request
---@type ViewValue<SvgPreviewResult?>
local prepared = view.value(nil)

---@param next_request SvgPreviewRequest
---@return SvgPreviewResult
local function prepare_mesh(next_request)
	local item, px = next_request.item, next_request.size
	local mesh_error
	if use_coverage then
		local solid, err = svgasset.solid_preview(item, MAX_ZOOM * 2)
		if solid then
			coverage = coverage or require "view.svg_preview_coverage".new(STRIP_SIZES, draw_mesh)
			local stage, strip = coverage.select(solid, px, next_request.stage_color, next_request.strip_color)
			return { request = next_request, mesh = solid, stage = stage, strip = strip }
		end
		mesh_error = err
	end
	local mesh, err = svgasset.preview_mesh(item, px, MAX_ZOOM)
	return { request = next_request, mesh = mesh, error = mesh_error or err }
end

if args.controls then
	args.controls.prepare = function(batch)
		local next_request = request
		if not next_request then
			return
		end
		-- This can call the render service. Run it outside a view flush so
		-- input events can update the selection while GPU work is queued.
		local result = prepared()
		if not result or result.request ~= next_request then
			result = prepare_mesh(next_request)
			if request ~= next_request then
				return
			end
			if result.mesh.gradients and not next_request.stage_color then
				result.error = gradients.prepare(batch, result.mesh) or result.error
			end
			prepared(result)
		end
		if coverage and result.stage then
			coverage.prepare(batch)
		end
	end
end

return function()
	local selection = selected()
	local item = entries[selection]
	local page = layout()
	list = picker.layout(entries, page.height, anchor())
	local cap = page.cap
	current_cap = cap
	local index = math.min(level(), max_level(cap))
	local px = ZOOM_SIZES[index]
	---@cast px integer
	local stage_color = item.icon_name and 0xff0f172a
	local strip_color = item.icon_name and TEXT
	local ring = item.icon_name and stage_color and icon.ring(item.icon_name, px, stage_color)
	if ring then
		request = nil
	elseif not request or request.item ~= item or request.size ~= px then
		request = { item = item, size = px, stage_color = stage_color, strip_color = strip_color }
	end
	local result = prepared()
	if result and result.request ~= request then
		result = nil
	end
	local stage_mesh = result and result.mesh or item
	local mesh_error = result and result.error
	local resolved, strips = result and result.stage, result and result.strip

	view.vbox({
		width = "100%",
		height = "100%",
		background = PAGE_BG,
		padding = page.padding,
		gap = page.gap,
	}, function()
		-- header
		view.hbox({
			width = "100%",
			height = HEADER_H,
			gap = 12,
			alignItems = "center",
		}, function()
			if page.width >= 800 then
				view.text("SVG resources", {
					flex = 1, height = "100%", size = 26, color = TEXT, align = "LV",
				})
			end
			local detail = page.compact and ("%d px"):format(px)
				or ("%s  %.0f x %.0f  %d px"):format(item.label, item.width, item.height, px)
			view.text(detail, {
				width = page.width >= 800 and 320 or nil,
				flex = page.width < 800 and 1 or nil,
				height = "100%", size = 15, color = ACCENT,
				align = page.width >= 800 and "RV" or "LV",
			})
			view.mount("view/button", {
				label = "-",
				width = 44,
				height = 34,
				text_size = 18,
				on_click = function()
					zoom_by(-1)
				end,
			})
			view.mount("view/button", {
				label = "fit",
				width = 52,
				height = 34,
				text_size = 15,
				on_click = function()
					level(max_level(current_cap))
				end,
			})
			view.mount("view/button", {
				label = "+",
				width = 44,
				height = 34,
				text_size = 18,
				background = ACCENT,
				hover_background = 0xff1d4ed8,
				pressed_background = 0xff1e40af,
				text_color = 0xffffffff,
				on_click = function()
					zoom_by(1)
				end,
			})
		end)

		if page.compact then
			view.hbox({ width = "100%", height = HEADER_H, gap = page.gap }, function()
				view.mount("view/button", {
					key = "prev-item", label = "<", width = 44, height = HEADER_H,
					enabled = selection > 1,
					on_click = function() select_entry(selection - 1) end,
				})
				view.text(("%d/%d   %s"):format(selection, #entries, item.label), {
					flex = 1, height = "100%", size = 15, color = TEXT, align = "CV",
				})
				view.mount("view/button", {
					key = "next-item", label = ">", width = 44, height = HEADER_H,
					enabled = selection < #entries,
					on_click = function() select_entry(selection + 1) end,
				})
			end)
		end

		-- pickers + stage
		view.hbox({
			width = "100%",
			flex = 1,
			gap = page.gap,
		}, function()
			if not page.compact then
				view.vbox({
					width = PICKER_W,
					height = "100%",
					gap = picker.gap,
				}, function()
					if list.navigation then
						view.hbox({ width = "100%", height = picker.navigation, gap = picker.gap, alignItems = "center" }, function()
							view.mount("view/button", {
								key = "previous", label = "<", width = 40, height = picker.navigation,
								enabled = list.previous ~= nil, on_click = previous_page,
							})
							view.text(("%d / %d"):format(list.page, list.count), {
								flex = 1, height = "100%", size = 14, color = MUTED, align = "CV",
							})
							view.mount("view/button", {
								key = "next", label = ">", width = 40, height = picker.navigation,
								enabled = list.next ~= nil, on_click = next_page,
							})
						end)
					end
					local group
					for i = list.first, list.last do
						local entry = entries[i]
						if list.captions and entry.group ~= group then
							group = entry.group
							view.text(group, {
								width = "100%",
								height = picker.heading,
								size = 12,
								color = MUTED,
								align = "LV",
							})
						end
						local active = i == selection
						view.mount("view/button", {
							-- Buttons capture their colors when mounted.
							key = entry.key .. (active and ":active" or ":idle"),
							label = entry.label,
							icon = entry.icon_name,
							icon_size = 18,
							width = "100%",
							height = picker.row,
							background = active and 0xffdbeafe or 0xffffffff,
							hover_background = 0xffeff6ff,
							pressed_background = 0xffbfdbfe,
							text_color = active and ACCENT or TEXT,
							on_click = function()
								select_entry(i)
							end,
						})
					end
				end)
			end
			view.box({
				flex = 1,
				height = "100%",
			}, function()
				view.mount("view/surface", {
					position = "absolute",
					left = 0,
					top = 0,
					width = "100%",
					height = "100%",
					fill = PANEL_BG,
					radius = 12,
				})
				view.canvas({
					width = "100%",
					height = "100%",
				}, function(width, height)
					if width <= 0 or height <= 0 then
						return
					end
					draw_checkerboard(width, height)
						if ring then
							view.batch:add(ring, width * 0.5, height * 0.5)
						elseif resolved then
							view.batch:add(resolved, (width - px) * 0.5 - 1, (height - px) * 0.5 - 1)
						else
							draw_mesh(view.batch, stage_mesh, px, width * 0.5, height * 0.5, stage_color)
						end
				end)
			end)
		end)

		if page.footer == 0 then return end
		-- the same artwork at fixed sizes
		view.hbox({
			width = "100%",
			height = page.footer,
			justify = page.compact and "center" or nil,
			gap = page.gap,
			alignItems = "center",
		}, function()
			if page.compact and (mesh_error or status() ~= input_hint) then
				view.text(mesh_error or status(), {
					width = "100%", height = "100%", size = 14, color = ACCENT, align = "LV",
				})
				return
			end
			local available = page.width - page.padding * 2
			if not page.compact then available = available - 300 end
			for i = 1, #STRIP_SIZES do
				local size = STRIP_SIZES[i]
				if size > page.footer or size > available then break end
				available = available - size - page.gap
				view.canvas({
					key = size,
					width = size,
					height = size,
				}, function(width, height)
						local sample = item.icon_name and strip_color and icon.ring(item.icon_name, size, strip_color)
						if sample then
							view.batch:add(sample, width * 0.5, height * 0.5)
						elseif strips then
							view.batch:add(strips[i], -1, -1)
						else
							draw_mesh(view.batch, item.gradients and stage_mesh or item, width, width * 0.5, height * 0.5, strip_color)
						end
				end)
			end
			if page.compact then return end
			view.vbox({
				flex = 1,
				height = "100%",
				justify = "center",
			}, function()
				view.text(status(), {
					width = "100%",
					height = 22,
					size = 14,
					color = ACCENT,
					align = "LV",
				})
				view.text(mesh_error or ("%s: %d part(s)."):format(item.label, #stage_mesh.ids), {
					width = "100%",
					height = 22,
					size = 14,
					color = MUTED,
					align = "LV",
				})
				if page.footer < 66 then return end
				view.text(platform == "android" and "Zoom with the buttons." or "Zoom with the buttons or the mouse wheel.", {
					width = "100%",
					height = 22,
					size = 14,
					color = MUTED,
					align = "LV",
				})
			end)
		end)
	end)
end
