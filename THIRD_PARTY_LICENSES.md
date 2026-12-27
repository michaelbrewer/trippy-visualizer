# Third-Party Licenses & Notices

Trippy Visualizer's own Swift, GLSL, and build-script source code is licensed under the MIT License (see `LICENSE`).
The application dynamically links the following open-source library:

## libprojectM (v4.1.8)

- **Project:** https://github.com/projectM-visualizer/projectm
- **Copyright:** Copyright (C) 2003-2025 projectM Team
- **License:** GNU Lesser General Public License v2.1 or later (LGPL-2.1-or-later)
- **Full license text:** https://www.gnu.org/licenses/old-licenses/lgpl-2.1.txt

In accordance with LGPL-2.1 Section 6, `TrippyVisualizer.app` dynamically links `libprojectM-4.dylib`
(located inside `TrippyVisualizer.app/Contents/Frameworks/`), allowing users to replace or relink it
with a compatible modified version of `libprojectM`. Complete build instructions and source scripts
are provided in `scripts/setup-projectm.sh` and `scripts/build-app.sh`.

## Community MilkDrop Preset Packs (Optional, Not Distributed in Git)

Optional MilkDrop preset collections downloaded separately by users (such as `presets-milkdrop-original`,
`presets-cream-of-the-crop`, or `presets-milkdrop-texture-pack`) remain the property of their respective
original authors and are not redistributed inside this git repository.
