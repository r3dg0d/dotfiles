# NiriCapture (github:r3dg0d/NiriCapture): region/screen/window screenshots
# with an annotation editor, and single-instance wf-recorder recording.
# The package comes from the flake input; keybindings are in
# home/niri/config.d/70-binds.kdl.
{ pkgs, ... }:
{
  programs.niricapture.enable = true;
  # Runtime tools NiriCapture wraps are bundled; these are the screen
  # capture helpers iNiR also uses, kept on PATH for both.
  environment.systemPackages = with pkgs; [ wf-recorder slurp grim ];
}
