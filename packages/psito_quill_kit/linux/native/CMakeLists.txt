# Testes nativos (GoogleTest) e o lok_probe, fora do build do Flutter.
# Uso: tool/native-test.sh (na raiz do app)
cmake_minimum_required(VERSION 3.16)
project(psito_quill_kit_native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
add_compile_options(-Wall -Wextra -Werror -Wno-unused-parameter)

find_package(PkgConfig REQUIRED)
pkg_check_modules(LUA REQUIRED IMPORTED_TARGET lua5.4)
pkg_check_modules(FONTCONFIG REQUIRED IMPORTED_TARGET fontconfig)
find_package(GTest REQUIRED)
find_package(Threads REQUIRED)

set(KIT ${CMAKE_CURRENT_SOURCE_DIR}/..)

add_library(pqk_core STATIC
  ${KIT}/core/task_queue.cc
  ${KIT}/core/tile_cache.cc
  ${KIT}/core/lok_engine.cc
  ${KIT}/core/json_scan.cc
  ${KIT}/core/lua_json.cc
  ${KIT}/core/lua_sandbox.cc
  ${KIT}/core/plugin_confine.cc
  ${KIT}/core/plugin_wire.cc
  ${KIT}/core/mcp_protocol.cc
  ${KIT}/core/font_info.cc
  ${KIT}/core/typewriter_sound.cc
  ${KIT}/core/file_names.cc
  ${KIT}/core/tile_ink.cc
  ${KIT}/core/clipboard_bytes.cc
)
target_include_directories(pqk_core PUBLIC ${KIT})
target_link_libraries(pqk_core PUBLIC PkgConfig::LUA PkgConfig::FONTCONFIG Threads::Threads ${CMAKE_DL_LIBS})

add_executable(pqk_tests
  ${KIT}/test/task_queue_test.cc
  ${KIT}/test/tile_cache_test.cc
  ${KIT}/test/lua_sandbox_test.cc
  ${KIT}/test/plugin_process_test.cc
  ${KIT}/test/mcp_test.cc
  ${KIT}/test/font_info_test.cc
  ${KIT}/test/paper_invert_test.cc
  ${KIT}/test/typewriter_sound_test.cc
  ${KIT}/test/file_names_test.cc
  ${KIT}/test/tile_ink_test.cc
  ${KIT}/test/clipboard_bytes_test.cc
)
target_link_libraries(pqk_tests PRIVATE pqk_core GTest::gtest_main)
# Os sons gravados da máquina de escrever (D-095), na raiz do app.
target_compile_definitions(pqk_tests PRIVATE PQK_SOUNDS_DIR="${KIT}/../../../assets/sons")

# O processo de um plugin (D-121), para os testes o abrirem de verdade.
add_executable(psito-quill-plugin ${KIT}/plugin/main.cc)
target_link_libraries(psito-quill-plugin PRIVATE pqk_core)
add_dependencies(pqk_tests psito-quill-plugin)
target_compile_definitions(pqk_tests PRIVATE PQK_PLUGIN_EXE="$<TARGET_FILE:psito-quill-plugin>")

# O programa que a IA abre (D-155), também de verdade.
add_executable(psito-quill-mcp ${KIT}/mcp/main.cc)
target_link_libraries(psito-quill-mcp PRIVATE pqk_core)
add_dependencies(pqk_tests psito-quill-mcp)
target_compile_definitions(pqk_tests PRIVATE PQK_MCP_EXE="$<TARGET_FILE:psito-quill-mcp>")

add_executable(lok_probe ${KIT}/tools/lok_probe.cc)
target_link_libraries(lok_probe PRIVATE pqk_core)

enable_testing()
include(GoogleTest)
gtest_discover_tests(pqk_tests)

# Conversa com o motor por um roteiro (para descobrir o que a versão
# instalada responde). Veja o cabeçalho de tools/lok_script.cc.
add_executable(lok_script ${KIT}/tools/lok_script.cc)
target_link_libraries(lok_script PRIVATE pqk_core)

# A sonda das abas leves (D-051): dois documentos no mesmo processo.
add_executable(lok_two_docs ${KIT}/tools/lok_two_docs.cc)
target_link_libraries(lok_two_docs PRIVATE pqk_core)
