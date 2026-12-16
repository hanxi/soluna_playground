local lm = require "luamake"
local platform = require "bee.platform"

local function detect_emcc()
	if lm.compiler == "emcc" then
		return true
	end
	return type(lm.cc) == "string" and lm.cc:find("emcc", 1, true) ~= nil
end

local web = detect_emcc()
lm.web = web

lm.basedir = lm:path "."
lm.rootdir = lm.basedir
lm.builddir = web and "build/wasm" or "build"
lm.bindir = web and "bin/wasm" or "."
lm.osbindir = web and "bin/wasm" or "."

lm:conf {
	c = "c11",
	flags = {
		lm.mode ~= "debug" and "-O2",
	},
	emcc = {
		c = "gnu11",
	},
	msvc = {
		flags = {
			"-W3",
			"-utf-8",
			"/wd4244",
			"/wd4267",
			"/wd4996",
		},
		defines = {
			"_CRT_SECURE_NO_WARNINGS",
			"_CRT_NONSTDC_NO_DEPRECATE",
			"_CRT_SECURE_NO_DEPRECATE",
		},
	},
	gcc = {
		flags = {
			"-Wall",
			"-fPIC",
		},
	},
	clang = {
		flags = {
			"-Wall",
			"-fPIC",
		},
	},
}

local function shdc_plat()
	if lm.os == "windows" then
		return "win32"
	end
	if lm.os == "linux" then
		return platform.Arch == "arm64" and "linux_arm64" or "linux"
	end
	if lm.os == "macos" then
		return platform.Arch == "arm64" and "osx_arm64" or "osx"
	end
	return "unknown"
end

local shdc_paths = {
	windows = "$PATH/$NAME.exe",
	macos = "$PATH/$NAME",
	linux = "$PATH/$NAME",
}

local shdc = shdc_paths[lm.os]:gsub("%$(%u+)", {
	PATH = tostring(lm.basedir / "soluna/bin/sokol-tools-bin/bin" / shdc_plat()),
	NAME = "sokol-shdc",
})

local function shader_lang()
	if web then
		return "wgsl"
	end
	if lm.os == "windows" then
		return "hlsl4"
	end
	if lm.os == "macos" then
		return "metal_macos"
	end
	if lm.os == "linux" then
		return "glsl430"
	end
	return "unknown"
end

local function compile_shader(src, name)
	local dep = name .. "_shader"
	-- tostring(): older luamake releases have no `..` metamethod on paths
	local target = tostring(lm.builddir) .. "/" .. name
	lm:runlua(dep) {
		script = tostring(lm.basedir) .. "/soluna/clibs/soluna/shader2c.lua",
		inputs = tostring(lm.basedir) .. "/" .. src,
		outputs = tostring(lm.basedir) .. "/" .. target,
		args = {
			shdc,
			"$in",
			"$out",
			shader_lang(),
		},
	}
	return dep
end

local rounded_rect_shader = compile_shader("src/rounded_rect.glsl", "rounded_rect.glsl.h")
local ring_shader = compile_shader("src/ring.glsl", "ring.glsl.h")
local svg_resolve_shader = compile_shader("src/svg_resolve.glsl", "svg_resolve.glsl.h")
local gradient_shader = compile_shader("src/gradient.glsl", "gradient.glsl.h")

-- soluna-vg / soluna-svg are submodules under 3rd/.
-- Their C sources are compiled straight into playground.dll so that
-- `require "ext.vg"` / `require "ext.svg"` need no extra search path.
-- NOTE: relative paths with `..` cannot be globbed, so libtess2 is listed
-- file by file.
local engine_dir <const> = tostring(lm.basedir)
local vg_dir <const> = engine_dir .. "/3rd/soluna-vg"
local svg_dir <const> = engine_dir .. "/3rd/soluna-svg"
local tess_dir <const> = vg_dir .. "/3rd/libtess2/Source"

lm:dll "playground" {
	sources = {
		"soluna/extlua/extlua.c",
		"soluna/extlua/materialapi.c",
		vg_dir .. "/src/shape_tess.c",
		vg_dir .. "/src/lvg.c",
		svg_dir .. "/src/svgparse.c",
		svg_dir .. "/src/lsvg.c",
		tess_dir .. "/bucketalloc.c",
		tess_dir .. "/dict.c",
		tess_dir .. "/geom.c",
		tess_dir .. "/mesh.c",
		tess_dir .. "/priorityq.c",
		tess_dir .. "/sweep.c",
		tess_dir .. "/tess.c",
		"src/*.c",
	},
	objdeps = {
		rounded_rect_shader,
		ring_shader,
		svg_resolve_shader,
		gradient_shader,
	},
	includes = {
		"soluna/3rd/lua",
		"soluna/3rd",
		"soluna/extlua",
		vg_dir .. "/3rd/libtess2/Include",
		svg_dir .. "/3rd/nanosvg/src",
		tostring(lm.builddir),
	},
	emcc = {
		flags = {
			"-pthread",
			"-fPIC",
			"-fwasm-exceptions",
		},
		ldflags = {
			"-pthread",
			"-fwasm-exceptions",
		},
	},
	gcc = {
		links = {
			"m",
		},
	},
}

lm:default "playground"
