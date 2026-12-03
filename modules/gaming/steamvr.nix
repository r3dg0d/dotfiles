# SteamVR's vrsetup.sh runs `pkexec setcap CAP_SYS_NICE=eip vrcompositor-launcher`
# from inside Steam's bwrap FHS sandbox, where pkexec can't be setuid
# ("pkexec must be setuid root"), so setup always fails on NixOS.
# Apply the capability from the host instead, and re-apply it whenever a
# SteamVR update replaces the binary (updates drop file capabilities).
{ config, pkgs, vars, ... }:
let
  home = config.users.users.${vars.user}.home;
  launcher = "${home}/.local/share/Steam/steamapps/common/SteamVR/bin/linux64/vrcompositor-launcher";
in
{
  systemd.services.steamvr-setcap = {
    description = "Grant cap_sys_nice to SteamVR's vrcompositor-launcher";
    serviceConfig.Type = "oneshot";
    script = ''
      if [ -e "${launcher}" ] && ! ${pkgs.libcap}/bin/getcap "${launcher}" | grep -q cap_sys_nice; then
        ${pkgs.libcap}/bin/setcap CAP_SYS_NICE=eip "${launcher}"
        echo "applied cap_sys_nice to ${launcher}"
      fi
    '';
    wantedBy = [ "multi-user.target" ];
  };

  systemd.paths.steamvr-setcap = {
    description = "Watch SteamVR's vrcompositor-launcher for updates";
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      PathChanged = launcher;
      Unit = "steamvr-setcap.service";
    };
  };
}
