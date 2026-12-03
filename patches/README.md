# Patches

## `inir-recorder-toggle.patch`

Applied to iNiR's `scripts/videos/record.sh` through
`programs.inir.package` in `modules/desktop/inir.nix`.

Fixes iNiR's screen recorder so a second press of the record button or
binding stops the running recording instead of launching another one, and
so a stopped recording is finalised:

- stop handling runs before encoder detection, and an intentional stop is
  recorded first so the encoder fallback never starts a new wf-recorder;
- wf-recorder is started with default INT/TERM handling and stopped with
  INT, then TERM (never KILL, which can leave an MP4 without its index);
- an encoder is only chosen after a short test encode proves the driver can
  open it (avoids failed NVENC/VAAPI starts after a system update).

Based on iNiR `121f0c7`. Drop the patch when iNiR includes an equivalent fix;
`nixos-rebuild build` fails loudly if it stops applying.

The patch modifies iNiR, which is licensed under GPL-3.0; the patch is
distributed under the same license.
