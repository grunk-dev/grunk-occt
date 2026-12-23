#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jan Kleinert <jan.kleinert@dlr.de>
#
# SPDX-License-Identifier: MPL-2.0

"""Minimal example script (see README.md) demonstrating how to: have grunk load the
plugins a recipe's uses: block names (occt, and the occt_helpers Lua plugin
cavity_model/cavity_model_v2/tank-model declare too), read a ported example recipe,
override one of its parameters, and read back its "ok" output (occt.export_brep's
own return value). Deliberately skips legacy grunk's build_recipe/run_recipe pair -
this single self-contained script is simpler for the small recipes here.

Also runs bspline_curve.grr.yml (see its own top comment) - unlike
cavity/tank-model, this one is the same recipe file for both occt_plugin variants
(../README.md's "Building with AD support"): with the stock occt plugin it just
checks the primal curve position looks sane; with the AD-enabled one (whose
manifest depends on grunk-adolc's `adolc` plugin, so loading occt loads adolc
too) it also verifies the AD derivative bspline_curve.grr.yml computes against a finite-
difference approximation computed by re-evaluating the very same recipe with its
own p2_x parameter perturbed - mirroring adOCCT's own tests-ad/src/
bspline_curve.cpp verification methodology (this curve has no simple closed form
to check against directly).

Uses grunk's Python bindings (`pip install grunk`, or `pixi run install_python`
from the grunk repo) rather than C++, since most grunk users script recipes from
Python.

grunk loads each plugin by name (grunk.plugin.enable_autoload) from the directories
with its manifest: those on GRUNK_PLUGIN_PATH, then the environment grunk is
installed in. `pixi run run_examples` points GRUNK_PLUGIN_PATH at the build tree's
grunk-plugins directory (build/ or build-ad/), which holds occt.yml, occt_helpers.yml
and, in the AD build, adolc.yml.

Usage:
    GRUNK_PLUGIN_PATH=/path/to/build/grunk-plugins python run_example.py
"""

import sys
from pathlib import Path

import grunk

EXAMPLES_DIR = Path(__file__).resolve().parent


def run_recipe(state: grunk.state, recipe_path: Path, param_to_override: str, override_value: float) -> None:
    print(f"Running {recipe_path.name} ...")

    recipe = state.read(str(recipe_path))
    recipe.get_feature(param_to_override).set_value(override_value)
    print(f"  overrode {param_to_override} = {override_value}")

    ok = recipe.get_output("ok").value().as_bool()
    print(f"  export_brep {'succeeded' if ok else 'FAILED'}")
    if not ok:
        sys.exit(1)


def run_bspline_curve(state: grunk.state) -> None:
    recipe_path = EXAMPLES_DIR / "bspline_curve.grr.yml"
    print(f"Running {recipe_path.name} ...")

    recipe = state.read(str(recipe_path))
    # The AD-enabled occt plugin depends on adolc, so it is loaded exactly then.
    has_ad = any(info.name == "adolc" for info in state.plugins())

    mx0 = recipe.get_output("mid_x_value").value().as_float()
    my0 = recipe.get_output("mid_y_value").value().as_float()
    mz0 = recipe.get_output("mid_z_value").value().as_float()
    print(f"  primal position at u=0.5: ({mx0:.6f}, {my0:.6f}, {mz0:.6f})")

    if not has_ad:
        print("  (stock occt plugin, no adolc loaded - skipping derivative check)")
        return

    dx = recipe.get_output("mid_x_deriv").value().as_float()
    dy = recipe.get_output("mid_y_deriv").value().as_float()
    dz = recipe.get_output("mid_z_deriv").value().as_float()
    print(f"  AD d(position)/d(p2_x) at u=0.5: ({dx:.6f}, {dy:.6f}, {dz:.6f})")

    # Perturb p2_x on the *same* recipe (reactive re-evaluation - the AD-seeded
    # direction above was itself read before this mutation, so it isn't affected
    # by it) and re-read the primal outputs to approximate the same derivative by
    # finite differences.
    fd_step = 1e-6
    recipe.get_feature("p2_x").set_value(0.0 + fd_step)
    mx1 = recipe.get_output("mid_x_value").value().as_float()
    my1 = recipe.get_output("mid_y_value").value().as_float()
    mz1 = recipe.get_output("mid_z_value").value().as_float()
    fd = ((mx1 - mx0) / fd_step, (my1 - my0) / fd_step, (mz1 - mz0) / fd_step)
    print(f"  finite-difference check:      ({fd[0]:.6f}, {fd[1]:.6f}, {fd[2]:.6f})")

    tol = 1e-4
    for axis, ad_value, fd_value in zip("xyz", (dx, dy, dz), fd):
        if abs(ad_value - fd_value) > tol:
            sys.exit(f"  AD/finite-difference mismatch on {axis}: {ad_value} vs {fd_value}")
    print("  AD derivative matches finite differences")


def main() -> None:
    if len(sys.argv) != 1:
        sys.exit(f"usage: GRUNK_PLUGIN_PATH=/path/to/build/grunk-plugins {sys.argv[0]}")

    state = grunk.state()
    # Load the plugins named in each recipe's uses: block when the recipe is read,
    # together with what they depend on (occt_helpers -> occt [-> adolc]).
    grunk.plugin.enable_autoload(state)

    run_recipe(state, EXAMPLES_DIR / "cavity_model.grr.yml", "cavity_h", 60.0)
    run_recipe(state, EXAMPLES_DIR / "cavity_model_v2.grr.yml", "R1", 180.0)
    run_recipe(state, EXAMPLES_DIR / "tank_model.grr.yml", "radius", 1.5)
    run_bspline_curve(state)

if __name__ == "__main__":
    main()
