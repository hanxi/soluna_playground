cmake_minimum_required(VERSION 3.22)
project(soluna_playground_android LANGUAGES C CXX)

get_filename_component(ROOT "../.." ABSOLUTE)
set(SOLUNA "${ROOT}/soluna" CACHE PATH "Patched Soluna source tree")
set(HOST_LUA "${ROOT}/build/bin/lua" CACHE FILEPATH "Host Lua matching Soluna")
set(SHDC "${SOLUNA}/bin/sokol-tools-bin/bin/linux/sokol-shdc" CACHE FILEPATH "Host sokol-shdc")
set(THIRD "${SOLUNA}/3rd")
set(GENERATED "${CMAKE_CURRENT_BINARY_DIR}/generated")
file(MAKE_DIRECTORY "${GENERATED}")
set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 20)

# 引擎内嵌的 Lua 服务 / 默认设置转成 C 头
set(HEADERS)
foreach(dir IN ITEMS "${THIRD}/ltask/service" "${THIRD}/ltask/lualib"
        "${SOLUNA}/src/service" "${SOLUNA}/src/lualib" "${SOLUNA}/src/material" "${SOLUNA}/src/data")
    file(GLOB inputs CONFIGURE_DEPENDS "${dir}/*.lua" "${dir}/*.dl")
    foreach(input IN LISTS inputs)
        get_filename_component(name "${input}" NAME)
        if(name MATCHES "\\.lua$")
            set(generator "${SOLUNA}/script/lua2c.lua")
        else()
            set(generator "${SOLUNA}/script/datalist2c.lua")
        endif()
        set(header "${GENERATED}/${name}.h")
        add_custom_command(OUTPUT "${header}"
            COMMAND "${HOST_LUA}" "${generator}" "${input}" "${header}"
            DEPENDS "${input}" "${generator}" "${HOST_LUA}" VERBATIM)
        list(APPEND HEADERS "${header}")
    endforeach()
endforeach()

# GLES 3.1 着色器：引擎和 Playground 的材质
file(GLOB shaders CONFIGURE_DEPENDS "${SOLUNA}/src/*.glsl")
list(APPEND shaders "${ROOT}/src/rounded_rect.glsl" "${ROOT}/src/ring.glsl" "${ROOT}/src/svg_resolve.glsl"
    "${ROOT}/src/gradient.glsl")
foreach(input IN LISTS shaders)
    get_filename_component(name "${input}" NAME)
    set(header "${GENERATED}/${name}.h")
    add_custom_command(OUTPUT "${header}"
        COMMAND "${SHDC}" --input "${input}" --output "${header}" --slang glsl310es --format sokol
        DEPENDS "${input}" "${SHDC}" VERBATIM)
    list(APPEND HEADERS "${header}")
endforeach()
add_custom_target(generate_headers DEPENDS ${HEADERS})

file(GLOB soluna_sources CONFIGURE_DEPENDS "${SOLUNA}/src/*.c")
file(GLOB ltask_sources CONFIGURE_DEPENDS "${THIRD}/ltask/src/*.c")
file(GLOB yoga_sources CONFIGURE_DEPENDS "${THIRD}/yoga/yoga/*.cpp" "${THIRD}/yoga/yoga/*/*.cpp")
file(GLOB zlib_sources CONFIGURE_DEPENDS "${THIRD}/zlib/*.c")
list(FILTER zlib_sources EXCLUDE REGEX "/gz[^/]*\\.c$")

add_library(engine SHARED host.c ${soluna_sources} ${ltask_sources} ${yoga_sources} ${zlib_sources}
    "${THIRD}/lua/onelua.c" "${THIRD}/datalist/datalist.c" "${THIRD}/miniaudio/extras/stb_vorbis.c"
    "${THIRD}/zlib/contrib/minizip/ioapi.c" "${THIRD}/zlib/contrib/minizip/unzip.c"
    "${THIRD}/zlib/contrib/minizip/zip.c" "${SOLUNA}/extlua/extlua_impl.c" "${SOLUNA}/extlua/materialapi_impl.c")
# package.cpath 查找 lib?.so，入口库不能被 Lua 当成 soluna.* 的 C 模块。
set_target_properties(engine PROPERTIES OUTPUT_NAME playgroundengine)
add_dependencies(engine generate_headers)
target_include_directories(engine PRIVATE "${GENERATED}" "${SOLUNA}" "${SOLUNA}/src" "${SOLUNA}/extlua"
    "${THIRD}" "${THIRD}/lua" "${THIRD}/yoga" "${THIRD}/zlib" "${THIRD}/miniaudio")
target_compile_definitions(engine PRIVATE LTASK_EXTERNAL_OPENLIBS=soluna_openlibs LUA_USE_DLOPEN)
set_source_files_properties("${THIRD}/lua/onelua.c" PROPERTIES COMPILE_DEFINITIONS MAKE_LIB)
target_link_libraries(engine PRIVATE android log EGL GLESv3 dl m)

# extlua side module：圆角材质 + soluna-vg + soluna-svg → libplayground.so
# 与 make.lua 一样显式列出模块源文件：vg/svg 仓库里的 *_extlua.c 各自提供 extlua_init，
# 只用于它们独立成库，不能和共用注册表一起链接。
file(GLOB playground_sources CONFIGURE_DEPENDS "${ROOT}/src/*.c")
set(VG "${ROOT}/3rd/soluna-vg")
set(SVG "${ROOT}/3rd/soluna-svg")
set(TESS "${VG}/3rd/libtess2")

add_library(playground SHARED ${playground_sources}
    "${VG}/src/shape_tess.c" "${VG}/src/lvg.c"
    "${SVG}/src/svgparse.c" "${SVG}/src/lsvg.c"
    "${SOLUNA}/extlua/extlua.c" "${SOLUNA}/extlua/materialapi.c"
    "${TESS}/Source/bucketalloc.c" "${TESS}/Source/dict.c" "${TESS}/Source/geom.c"
    "${TESS}/Source/mesh.c" "${TESS}/Source/priorityq.c" "${TESS}/Source/sweep.c"
    "${TESS}/Source/tess.c")
set_target_properties(playground PROPERTIES OUTPUT_NAME playground)
add_dependencies(playground generate_headers)
target_include_directories(playground PRIVATE "${GENERATED}" "${SOLUNA}/extlua" "${SOLUNA}/3rd/lua"
    "${SOLUNA}/3rd" "${TESS}/Include" "${SVG}/3rd/nanosvg/src")
