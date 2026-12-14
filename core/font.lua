local datalist = require "soluna.datalist"
local file = require "soluna.file"
local font = require "soluna.font"

local config <const> = datalist.parse(assert(file.load "asset/font.dl"))

local loaded
local function load()
	if not loaded then
		font.import(assert(file.load(config.path)))
		loaded = {
			id = assert(font.name(config.family)),
			name = config.family,
		}
	end
	return loaded
end

return { load = load }
