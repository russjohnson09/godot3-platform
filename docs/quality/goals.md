# Quality goals

Modelled on the [arc42 quality model](https://quality.arc42.org/):
every goal is a measurable requirement, not an aspiration. Tags are
arc42's dimension names.

| Quality | Tag | Requirement | Verified by |
|---|---|---|---|
| Testability | #maintainable | GUT suite green on every change | `scripts/run-tests.sh` |
| Build correctness | #reliable | all 4 presets produce valid, arch-correct artifacts | `scripts/build-all.sh` |
| Performance | #efficient | 60 fps @ 240x160 on Pi 3B; RAM < 512 MB | on-device test - see TODO |
| Portability | #flexible | Windows / Linux / Android / Pi builds ship from one codebase | `build-all.sh` + device smoke tests |
| Licensing compliance | #suitable | 100% of shipped assets in the manifest; commercial-use licenses only | `docs/assets/manifest.md` review |
| Understandability | #maintainable | typed GDScript; functions ~<25 lines; docs index current | code review |

## Writing new quality requirements

Use arc42's scenario form: **context + stimulus -> observable response +
acceptance criterion**. Vague ("the game should be fast") is rejected;
measurable ("maintains 60 fps in level 1 on Pi 3B") is accepted.
