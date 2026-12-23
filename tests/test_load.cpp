// SPDX-FileCopyrightText: 2026 Jan Kleinert <jan.kleinert@dlr.de>
//
// SPDX-License-Identifier: MPL-2.0

// Loads occt_plugin through its build-tree manifest (grunk::plugin::load_manifest)
// and confirms it's reported as loaded, and that its "occt" namespace table is
// visible to plain Lua - deliberately not routed through grunk::recipe's YAML layer
// (see DESIGN.md's "test-harness shape" decision). OCCT_PLUGIN_MANIFEST is set by
// CMakeLists.txt to <build>/grunk-plugins/occt.yml, written by
// grunk_add_plugin_manifest.

#include <grunk/dynamic.hpp>
#include <grunk/plugin.hpp>

#include <gtest/gtest.h>

TEST(Load, PluginLoadsAndReportsItself)
{
    grunk::state state;

#if defined(GRUNK_OCCT_WITH_ADOLC)
    // The AD build's occt.yml depends on adolc (see CMakeLists.txt); load it from
    // its own manifest first, so load_manifest below needn't find it by name.
    grunk::plugin::load_manifest(state, ADOLC_PLUGIN_MANIFEST);
#endif
    grunk::PluginInfo info = grunk::plugin::load_manifest(state, OCCT_PLUGIN_MANIFEST);

    EXPECT_EQ(info.name, "occt");

    ASSERT_FALSE(state.plugins().empty());
    EXPECT_EQ(state.plugins().back().name, "occt");

    // create_env()'s environment falls back to grunk's *registered-symbol* table
    // (original_env), not to Lua's base library (see grunk/dynamic/state.hpp's
    // create_env doc comment) - so plain Lua globals like `assert` aren't reachable
    // here. Check the namespace table directly via the environment's own indexing
    // instead of evaluating a Lua script that would need `assert`.
    auto env = state.create_env();
    sol::object occt_ns = env["occt"];
    EXPECT_EQ(occt_ns.get_type(), sol::type::table);
}
