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
	end

	function callback.mouse_move(x, y)
		view:pointer(x, y)
	end

	function callback.mouse_button(button, state)
		view:mouse_button(button, state)
	end

	function callback.mouse_scroll(y, _)
		if controls.scroll then
			controls.scroll(y)
		end
	end

	-- Ctrl+V / Cmd+V: the svg text is already in the event
	function callback.clipboard_pasted(text)
		if controls.add_svg and type(text) == "string" and #text > 0 then
			controls.add_svg("clipboard", text)
		end
	end

	-- drag and drop a .svg file onto the window
	function callback.files_dropped(path)
		-- Browsers report only the filename, which is not a local file path.
		if soluna.platform == "wasm" then
			return
		end
		if not (controls.add_svg and type(path) == "string" and #path > 0) then
			return
		end
		local name = basename(path)
		controls.add_svg(name, file.load(path))
	end

	return callback
end
