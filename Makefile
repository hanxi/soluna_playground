UNAME_S := $(shell uname -s)
UNAME_M := $(shell uname -m)
PYTHON ?= python3

ifeq ($(OS),Windows_NT)
  LUAMAKE := bin/luamake-bin/bin/win32/luamake.exe
  ENGINE_FLAGS := -compiler msvc -crt static
  ENGINE := soluna/bin/msvc/release/soluna.exe
else ifeq ($(UNAME_S),Darwin)
  ifeq ($(UNAME_M),arm64)
    LUAMAKE := bin/luamake-bin/bin/osx_arm64/luamake
  else
    LUAMAKE := bin/luamake-bin/bin/osx/luamake
  endif
  ENGINE_FLAGS :=
  ENGINE := soluna/bin/macos/release/soluna
else ifeq ($(UNAME_S),Linux)
  ifeq ($(UNAME_M),aarch64)
    LUAMAKE := bin/luamake-bin/bin/linux_arm64/luamake
  else
    LUAMAKE := bin/luamake-bin/bin/linux/luamake
  endif
  ENGINE_FLAGS :=
  ENGINE := soluna/bin/linux/release/soluna
else
  LUAMAKE := bin/luamake-bin/bin/win32/luamake.exe
  ENGINE_FLAGS := -compiler msvc -crt static
  ENGINE := soluna/bin/msvc/release/soluna.exe
endif

SOLUNA_PATCHES := $(sort $(wildcard patches/soluna/*.patch))
APK ?= build/soluna-playground-android.apk
WEB_ARGS ?=

.PHONY: setup engine-patches engine playground host-lua run test web-ext web-dist deploy android clean

setup:
	git submodule update --init --recursive

# 引擎本地补丁：按名字顺序幂等应用到 soluna/ 子模块（打得上的才打）。
engine-patches:
	@for p in $(SOLUNA_PATCHES); do \
		abs="$(CURDIR)/$$p"; \
		name=$$(basename "$$p"); \
		if git -C soluna apply --reverse --check "$$abs" 2>/dev/null; then \
			echo "engine-patches: $$name 已应用"; \
		elif git -C soluna apply --check "$$abs"; then \
			git -C soluna apply "$$abs" && echo "engine-patches: $$name 已应用"; \
		else \
			echo "engine-patches: $$name 既打不上也已打过：先查 soluna/ 工作区" >&2; \
			exit 1; \
		fi; \
	done

engine: engine-patches
	@chmod +x soluna/$(LUAMAKE) soluna/bin/sokol-tools-bin/bin/*/sokol-shdc 2>/dev/null || true
	cd soluna && ./$(LUAMAKE) -mode release $(ENGINE_FLAGS) soluna

playground:
	@chmod +x soluna/$(LUAMAKE) soluna/bin/sokol-tools-bin/bin/*/sokol-shdc 2>/dev/null || true
	./soluna/$(LUAMAKE) -mode release $(ENGINE_FLAGS)

host-lua:
	sh tools/build_host_lua.sh

run: engine playground
	./$(ENGINE) main.game

test: engine playground
	TEST_KIND=smoke ./$(ENGINE) test.dl

# wasm 运行时、扩展和静态壳（需要 emsdk 的 emcc 在 PATH 里），产物 platform/web/dist
web-ext:
	@chmod +x soluna/$(LUAMAKE) soluna/bin/sokol-tools-bin/bin/*/sokol-shdc 2>/dev/null || true
	cd soluna && ./$(LUAMAKE) build -mode release $(ENGINE_FLAGS) lua
	./soluna/$(LUAMAKE) -mode release -compiler emcc
	cd soluna && ./$(LUAMAKE) -f ../tools/web.lua -mode release -compiler emcc soluna
	sh tools/patch_wasm_glue.sh soluna/bin/emcc/release/soluna.js
	$(PYTHON) tools/prepare_web.py --runtime-dir soluna/bin/emcc/release --wasm bin/wasm/playground.wasm

# 官网 + 试玩整站（docker 构建），产物 website/dist
web-dist:
	mkdir -p website/dist
	docker buildx build $(WEB_ARGS) --target web-dist --output type=local,dest=website/dist .

deploy:
	@test -f website/dist/index.html || $(MAKE) web-dist
	npx --yes wrangler@4 deploy

android: engine-patches host-lua
	bash platform/android/build.sh build/android $(APK)

clean:
	rm -rf build bin playground.so playground.dylib playground.dll
	rm -rf platform/web/dist website/dist
