-- Run from soluna/ with luamake -f ../tools/web.lua -compiler emcc soluna.
local lm = require "luamake"

lm:phony "playground_wasm" {
	rootdir = "../bin/wasm",
	inputs = { "playground.wasm" },
}

-- Merge only into the engine executable. Lua loads the module from MEMFS.
lm:source_set "soluna" {
	deps = { "playground_wasm" },
	ldflags = { "-s AUTOLOAD_DYLIBS=0", "../bin/wasm/playground.wasm" },
}

dofile "make.lua"
