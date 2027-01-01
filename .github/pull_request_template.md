## What this adds or changes

<!-- One or two sentences. For a new face, include a screenshot. -->

## Checklist for a new or changed face

- [ ] Everything is inside `faces/<name>/` (plus the regenerated `WATCHES.md` and root README gallery)
- [ ] `CHANGELOG.md` has a new entry at the top with a new version number
- [ ] `scripts/build.sh <name>` passes for every watch in the manifest
- [ ] I ran the face on every listed watch, in the simulator or on the device
- [ ] AMOLED watches: the always-on view lights under 10% of the screen and shifts every minute
- [ ] Fonts and images are my own or openly licensed, with source and licence named in the README
- [ ] No other brand's name, logo or design is used
- [ ] The README follows the standard, with 1 to 3 screenshots
- [ ] `scripts/faces.py sync` and `scripts/faces.py check` pass
- [ ] No build output or signing keys are committed

By submitting this pull request I agree to license my code under the repository's MIT licence.
