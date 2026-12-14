local M = {}

function M.app(args)
	return require "test.feature.svg_preview_app" (args)
end

return M
