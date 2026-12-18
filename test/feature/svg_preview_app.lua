local soluna = require "soluna"
local file = require "soluna.file"
local icon = require "icon"

-- a file name out of an absolute path, for the picker label
local function basename(path)
	return path:match "[^/\\]+$" or path
end

return function(args)
	soluna.set_window_title "SVG Icons"
	icon.init "asset/icons"

	local view = require "core.view".new {
		w = args.width,
		h = args.height,
	}

	local controls = {}
	local root = view:mount("view/svg_preview", {
		width = args.width,
		height = args.height,
		controls = controls,
	})

	local batch = args.batch
	local callback = {}
	local prepared = false

	function callback.prepare_frame()
		view:update(1 / 60)
		if controls.prepare then
			controls.prepare(batch)
			view:update(0)
		end
		prepared = true
	end

	function callback.frame()
		if not prepared then
			callback.prepare_frame()
		end
		prepared = false
		view:draw(batch)
	end

	function callback.window_resize(w, h)
		view:resize(w, h)
		root.args.width = w
		root.args.height = h
		if controls.show_selected then
			controls.show_selected()
		end
	end

	function callback.mouse_move(x, y)
		view:pointer(x, y)
	end

	function callback.mouse_button(button, state)
		view:mouse_button(button, state)
	end

	function callback.mouse_scroll(y, _)
		if controls.scroll then
			controls.scroll(y, view.pointer_x, view.pointer_y)
		end
	end

	-- Loading a shape can yield to the render service. Keep the current batch
	-- at the head while later drops and pastes append to the same queue.
	local pending = {}
	local function enqueue(input)
		pending[#pending + 1] = input
		if #pending > 1 then
			return
		end
		for _, source in ipairs(pending) do
			if type(source) == "string" then
				controls.add_svg("clipboard", source)
			else
				for path in source do
					local ok, text = pcall(file.load, path)
					controls.add_svg(basename(path), ok and text or nil)
				end
			end
		end
		pending = {}
	end

	function callback.clipboard_pasted(text)
		if controls.add_svg and type(text) == "string" and #text > 0 then
			enqueue(text)
		end
	end

	function callback.files_dropped(files)
		-- Browsers report only filenames, not readable local paths.
		if soluna.platform ~= "wasm" and controls.add_svg then
			enqueue(files:gmatch("[^|]+"))
		end
	end

	return callback
end
