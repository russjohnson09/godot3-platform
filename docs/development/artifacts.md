# Artifacts

An **artifact** is any file produced by a process stage rather than
authored directly. The chain in this project:

    requirements -> design docs -> source code -> build artifacts -> release

- Design docs (`docs/design/*`, `docs/quality/goals.md`) are inputs;
  the GDScript and `.tscn` files that satisfy them are artifacts of
  those decisions - source is the artifact of the design stage.
- Source is also the design document in the detailed sense
  (J. Reeves, "What is Software Design?", 1992): `godot --export` is
  the manufacturing step and `builds/` output is its artifact.
- CI uploads each export as a workflow artifact
  (`.github/workflows/build.yml` -> `actions/upload-artifact`).

Practical rule: every downstream artifact must be reproducible from
what is upstream. A binary you cannot rebuild from source, or code
you cannot trace to a design decision, is a broken link. That is why
`builds/`, `templates/`, `keystores/`, and `local/` are gitignored -
they are derived or fetched - while `export_presets.cfg` (the recipe)
is committed.
