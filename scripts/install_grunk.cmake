# SPDX-FileCopyrightText: 2026 Jan Kleinert <jan.kleinert@dlr.de>
#
# SPDX-License-Identifier: MPL-2.0

# Clones, builds, and installs grunk into .deps/grunk (or .deps/<GRUNK_INSTALL_NAME>,
# see below) - run via `cmake -P scripts/install_grunk.cmake` (see pixi.toml's own
# install_grunk task). A plain CMake script (`cmake -P`), not a shell script - unlike
# scripts/install_adolc.sh/install_adocct.sh (Linux-only, matching the `ad` feature
# they belong to), this bootstrap runs as part of the `default` environment, which
# targets Linux, macOS, *and* Windows - bash isn't available on Windows by default,
# but cmake itself is already a hard dependency everywhere this script runs, so a
# CMake script works identically on all three platforms without needing a separate
# batch/PowerShell port. Idempotent: skips the whole build if that prefix was
# already built from the pinned GRUNK_REV, so re-running this after a partial failure elsewhere doesn't
# rebuild grunk from scratch every time - matches scripts/install_adolc.sh's own
# pattern (see its own comment for why .deps/, not build/_deps/).
#
# Optional -D GRUNK_INSTALL_NAME=<name>: an alternate install-directory name under
# .deps/ (e.g. "grunk-ad" for [feature.ad.tasks]'s own invocation) - defaults to
# "grunk". Needed because this repo has *two* pixi environments (default and ad),
# each its own conda environment with its own Lua/yaml-cpp builds - sharing one
# .deps/grunk between them would mean whichever environment runs this script first
# "wins", and the other silently links occt_plugin/adolc_plugin against a grunk built
# against a *different* environment's Lua/yaml-cpp than the one it's actually
# running in (confirmed the hard way: CMake's own "cannot generate a safe runtime
# search path... cycle in the constraint graph" warning, from .deps/grunk's baked-in
# RPATH pointing at .pixi/envs/default/lib while configuring the ad environment).
#
# CMakeLists.txt used to FetchContent+add_subdirectory grunk's source directly,
# statically linking its compiled libraries into occt_plugin - replaced with this
# bootstrap + find_package(grunk REQUIRED) so occt_plugin (and, via its own
# FetchContent of grunk-adolc's source for the AD build, adolc_plugin too) instead
# dynamically links grunk's own SHARED libraries (grunk's own CMakeLists.txt builds
# grunk_recipe/grunk_plugin as SHARED - see its own top-level CMakeLists.txt
# comment). A plugin that statically embeds its own private copy of grunk, loaded
# into the same process as anything else that does the same (this project's own
# Python bindings via examples/run_example.py, or a sibling plugin), is a real
# hazard this repo's own DESIGN.md documents ("A related hazard, found outside the
# AD case"). Every consumer of grunk pointed at the *same* install (this one, or
# another - see grunk_DIR/CMAKE_PREFIX_PATH) shares one physical set of shared
# libraries instead, eliminating any possibility of a build-configuration/ABI
# mismatch between independently vendored copies too, not just duplicated code.

cmake_minimum_required(VERSION 3.15)

if(NOT DEFINED GRUNK_INSTALL_NAME)
    set(GRUNK_INSTALL_NAME "grunk")
endif()
# Bumped 2026-09-29 from 583da89f0184ef6333000c45573da65a9dd551d0 to
# d9b079905d4eccaa08d51265ab2f6ef6b76786cd - lands grunk.codegen's new
# sol_base_classes.hpp generation (SOL_BASE_CLASSES/SOL_DERIVED_CLASSES,
# aggregated across a whole run, plus a unique_usertype_traits::rebind_actual_type
# member src/occt_sol_traits.hpp now defines), the missing piece that makes
# sol2's own Handle(Derived)->Handle(Base) unique-usertype conversion work at
# all - see DESIGN.md's "Handle(Derived)->Handle(Base) argument conversion:
# real root cause and fix" for the full writeup. Also carries the earlier
# DynamicFeature sol::meta_function::call fix (c0cc16d) this repo never
# consumed before (its own pin was still on the original 583da89f commit).
# Bumped again 2026-09-29 to 13ab6232fdcd7b7e20a916392cfbb607417fb143 - lands
# a fix to with_std_vector()'s own cast_to_element (was taking its element by
# reference, excluded from sol2's base-aware unique-usertype conversion just
# like any other by-reference Handle(X) parameter). Lets Geom_Curve gain a
# native .with_std_vector<opencascade::handle<Geom_Curve>>() - see DESIGN.md.
# Bumped again 2026-09-29 to 40d8a1ebd9f020ba3481b9949437d2aafe95425a - lands a
# real usability fix, not a bug: a mutating member function (non-const `self`,
# void return - e.g. gp_GTrsf::SetValue) called through the decorated/parametric
# environment now throws immediately with a clear message instead of silently
# doing nothing (grunk's own evaluation is lazy/pull-based - the call's own
# result feature, if never read, was simply never evaluated, so the real C++
# mutation never ran at all). Found the hard way in grunk-geoml's own
# wing_loft.grr.yml (three separate bare gp_GTrsf:SetValue(...) statements each
# silently a no-op) - see that repo's own DESIGN.md for the full story.
# Bumped again 2026-09-30 to 2742afb12c65efc0e6587c2198609e6463ddea4b - lands a
# new generate.REJECTED sentinel, distinct from None, that classify_param() can
# return to mean "positively recognized and rejected" rather than "not my
# concern, use the fallback" - fixes the real ambiguity that let an
# NCollection_Array1/2 parameter this repo's own hooks.py meant to reject
# (unsupported element, or a mutable reference) silently fall through to being
# accepted as a plain "object" instead. Applied to this repo's own hooks.py the
# same day - see DESIGN.md's own follow-up entry for the real, previously-silent
# correctness bug a real regeneration then found and fixed (several genuine
# OCCT mutable-array-out-parameter overloads, e.g. Geom_BSplineCurve::Poles,
# were being bound in a way sol2 could never correctly fill in place).
# Bumped again 2026-09-30 to 1566d7459acfbc42db74b43517267143bf48d438 - lands a
# fix to DynamicFeature::as(): its returned proxy used to capture `this` (a raw
# pointer to the DynamicFeature it was called on) instead of a copy, so calling
# :as(Type) on the unnamed result of a module-function call (nothing else keeps
# that temporary's own Lua userdata reachable) could leave the captured pointer
# dangling once Lua's GC collected it. Found in grunk-geoml's own
# airplane_seats.grr.yml, not this repo's own examples - no local workaround
# here to remove, this repo never called :as() on an unnamed module-function
# result. See grunk-geoml's own DESIGN.md for the full story.
# Bumped again 2026-11-05 to ba3b775d89509d1f94e41c27092919561c247304 (grunk's
# own main, post PR grunk-dev/grunk#299 merge) - lands SOL_ALL_SAFETIES_ON=1 as
# an INTERFACE compile definition on grunk::dynamic: sol2 now does *checked*
# argument/userdata extraction everywhere instead of defaulting to unchecked
# (a mismatched usertype argument now throws a clear sol::error instead of
# silently corrupting memory) - found via grunk-geoml's own generated code (a
# geoml::Shape passed where a TopoDS_Shape was expected segfaulted instead of
# erroring). This repo's own src/geom/geom_extras.hpp needed a matching local
# fix, landed the same day: downcast_to_geom_line's Handle(Geom_Geometry)
# parameter switched from by-reference to by-value, matching the generator's
# own already-established "by-value emit_param()" convention for every other
# Handle(X) parameter - sol2's *checked* unique-usertype getter has no
# add_bases/rebind_actual_type base-walking awareness at all (unlike the
# unchecked getter), so a Handle(Derived) argument bound to a Handle(Base)
# const& parameter only works by value, not by reference, once safeties are
# on. See DESIGN.md's own "downcast_to_geom_line switched to a by-value
# Handle(X) parameter" entry for the full story (the real, generated-code
# BRepBuilderAPI_MakeFace upcast was never affected - only this one
# hand-written escape hatch had drifted from the by-value convention).
# PR #309 (closing grunk/#306, CMake static-linking docs/safeguard - unrelated
# to this repo) is also included, having merged the same day.
# Bumped again 2026-11-13 to 6bf642412c7d501101585a41370050386551f759 (grunk's
# own main, post PR grunk-dev/grunk#315 merge) - lands generate.py's
# emit_callable() always wrapping in sol::overload(...), even for a single
# discovered C++ overload: a CodeGenerator subclass's own emit_callable() can
# legally splice multiple comma-separated candidate lambdas into what the
# generator still counts as one logical overload (this repo's own plain/
# alternate AD-variant emission in codegen/hooks.py does exactly this) - without
# the unconditional wrap, that widening spliced extra literal positional
# arguments directly into register_function()/add_member_function(), both of
# which take exactly one Func parameter: a hard compile error, not a silent
# bug. Pure python/grunk/codegen/generate.py change - no effect on already-
# generated generated/*.cpp or the runtime C++ libraries, only on the next
# `generate_code` run.
# Bumped again 2026-11-17 to 6b08b0e0dec3d66b56a2e7eaa415ebdd67b7a9dc (grunk's
# own main, post PR grunk-dev/grunk#317 merge, fixing grunk-dev/grunk#300) -
# with_std_vector()'s element cast is now a named function template instead of
# a lambda. Under Clang, sol2's __PRETTY_FUNCTION__-derived metatable name for
# that lambda was identical across instantiations, so Handle(Geom_Curve)'s
# as_vec silently reused gp_Pnt's cast and rejected every argument - the
# macOS-only occt.Geom_Curve.as_vec failure. Runtime header change: requires
# a rebuild, not just a regenerate.
# Bumped 2026-12-23 to v0.6.1 (plugin manifests, loading by name, ABI
# fingerprint; 0.6.1 fixes modify_type under `uses:` autoload,
# grunk-dev/grunk#326). The plugin must be built against the same grunk the
# Python package in pixi.toml was built from (same pin there), or the ABI
# fingerprint check refuses to load it.
set(GRUNK_REV "2e244fdd087508e97ac059c70121b91a62d86958") # v0.6.1

get_filename_component(PROJECT_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(GRUNK_PREFIX "${PROJECT_ROOT}/.deps/${GRUNK_INSTALL_NAME}")
set(GRUNK_CHECKOUT "${PROJECT_ROOT}/build/_deps/${GRUNK_INSTALL_NAME}")

# The stamp records which GRUNK_REV the prefix was built from, so bumping the pin
# rebuilds grunk instead of silently keeping an older install.
set(GRUNK_STAMP "${GRUNK_PREFIX}/grunk_rev.txt")
if(EXISTS "${GRUNK_STAMP}")
    file(READ "${GRUNK_STAMP}" _installed_rev)
    string(STRIP "${_installed_rev}" _installed_rev)
    if(_installed_rev STREQUAL GRUNK_REV)
        message(STATUS "grunk ${GRUNK_REV} already installed at ${GRUNK_PREFIX} - skipping (delete this directory to force a rebuild).")
        return()
    endif()
endif()
if(EXISTS "${GRUNK_PREFIX}")
    message(STATUS "Removing ${GRUNK_PREFIX} (built from a different grunk revision)")
    file(REMOVE_RECURSE "${GRUNK_PREFIX}")
endif()

# A small helper so every step below fails loudly (and stops the script) the same
# way, instead of silently continuing past a broken clone/configure/build/install.
function(run_or_die)
    # ${ARGV} already starts with COMMAND (every call site below spells it out for
    # readability, matching execute_process's own keyword syntax) - do not prepend
    # a second COMMAND here, or execute_process sees "COMMAND COMMAND ..." and
    # fails with "given COMMAND argument with no value".
    execute_process(${ARGV} RESULT_VARIABLE _result)
    if(NOT _result EQUAL 0)
        message(FATAL_ERROR "Command failed (exit ${_result}): ${ARGV}")
    endif()
endfunction()

if(NOT EXISTS "${GRUNK_CHECKOUT}/.git")
    file(MAKE_DIRECTORY "${PROJECT_ROOT}/build/_deps")
    run_or_die(COMMAND git clone https://github.com/grunk-dev/grunk.git "${GRUNK_INSTALL_NAME}"
        WORKING_DIRECTORY "${PROJECT_ROOT}/build/_deps")
endif()

run_or_die(COMMAND git fetch origin "${GRUNK_REV}" WORKING_DIRECTORY "${GRUNK_CHECKOUT}")
run_or_die(COMMAND git checkout "${GRUNK_REV}" WORKING_DIRECTORY "${GRUNK_CHECKOUT}")

# GRUNK_PYTHON=OFF - this bootstrap only ever needs to satisfy occt_plugin's own
# C++ find_package(grunk REQUIRED); grunk's own Python bindings are a separate,
# pip-managed dependency (see pixi.toml's [pypi-dependencies]).
run_or_die(COMMAND "${CMAKE_COMMAND}" -G Ninja -S . -B build
        -D CMAKE_BUILD_TYPE=Release
        -D CMAKE_INSTALL_PREFIX=${GRUNK_PREFIX}
        -D GRUNK_WITH_TASKFLOW=OFF
        -D GRUNK_WITH_DYNAMIC=ON
        -D GRUNK_WITH_RECIPE=ON
        -D GRUNK_WITH_PLUGIN=ON
        -D GRUNK_TESTS=OFF
        -D GRUNK_PYTHON=OFF
    WORKING_DIRECTORY "${GRUNK_CHECKOUT}")
run_or_die(COMMAND "${CMAKE_COMMAND}" --build build --parallel WORKING_DIRECTORY "${GRUNK_CHECKOUT}")
run_or_die(COMMAND "${CMAKE_COMMAND}" --install build WORKING_DIRECTORY "${GRUNK_CHECKOUT}")

file(WRITE "${GRUNK_STAMP}" "${GRUNK_REV}\n")
message(STATUS "grunk installed to ${GRUNK_PREFIX}")
