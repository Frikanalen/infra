# Ansible Role: casparcg

This role installs CasparCG Server with its CEF dependencies, sets up a dedicated user, copies the configuration, and uses nodm to auto-login into a CasparCG session, or with `casparcg_headless` runs it as a systemd service without X.

## Role Variables

| Variable                 | Default                               | Description                                                                   |
| ------------------------ | -------------------------------------- | ------------------------------------------------------------------------------ |
| `casparcg_cef_url`       | See defaults                           | URL to CasparCG CEF .deb                                                      |
| `casparcg_server_url`    | See defaults                           | URL to CasparCG Server .deb                                                   |
| `casparcg_user`          | `casparcg`                             | System user                                                                   |
| `casparcg_media_path`    | `/mnt/media/`                          | Media path, mounted from file01 by `roles/nfs_client`                        |
| `casparcg_home`          | `/home/{{ casparcg_user }}`            | Home directory                                                                |
| `casparcg_exec`          | `/usr/bin/casparcg-server-2.4`         | Server executable                                                             |
| `casparcg_config_src`    | `casparcg.config`                      | Role-file name of config                                                      |
| `casparcg_config_dest`   | `{{ casparcg_home }}/casparcg.config`  | Destination path in user home                                                 |
| `casparcg_mallinfo_clamp` | `false` | Preload `files/mallinfo_clamp.c` so CEF can't crash CasparCG once its heap passes 2 GiB |
| `casparcg_rtprio` | `20` | RLIMIT_RTPRIO for the casparcg user (`/etc/security/limits.d/casparcg.conf`, applied by nodm's pam_limits at the next start); `0` removes it |
| `casparcg_coredump` | `true` | Keep every CasparCG crash dump with systemd-coredump (`coredumpctl`) instead of apport |
| `nodm_xsession`          | `/usr/local/bin/casparcg_xsession.sh`  | nodm XSession script                                                          |
| `nodm_enabled`           | `true`                                 | Enable nodm                                                                   |
| `casparcg_headless`      | `false`                                | Run CasparCG as `casparcg.service` with no X server (EGL, CEF ozone headless) instead of nodm's X session; switching either way takes CasparCG off air for a few seconds |
| `casparcg_html_angle_backend` | `""`                              | CEF ANGLE backend (`<html><angle-backend>`); empty keeps CasparCG's default (gl under X, vulkan headless) |
| `casparcg_video_mode`    | `720p5000`                             | Channel video mode                                                            |
| `casparcg_consumers`     | `["decklink"]`                         | Consumers on the channel: `decklink`, `ffmpeg` or both                        |
| `casparcg_decklink_*`    | See defaults                           | Decklink consumer settings, used when `casparcg_consumers` has `decklink`     |
| `casparcg_ffmpeg_path`   | `udp://192.168.3.1:5568`               | ffmpeg consumer output URL, used when `casparcg_consumers` has `ffmpeg`       |
| `casparcg_ffmpeg_args`   | See defaults                           | Extra ffmpeg consumer args, used when `casparcg_consumers` has `ffmpeg`       |

Hosts in the `caspar_hw` inventory group (e.g. `caspar1`) use the Decklink
defaults; caspar1 adds an ffmpeg consumer for its multicast program out
(`host_vars/caspar1.yml`). Hosts in `caspar_sw` (e.g. `caspar-sw1`) get
`casparcg_consumers: ["ffmpeg"]` from `group_vars/caspar_sw.yml`, pairing
this role with `mesa_driver` instead of `nvidia_driver` +
`blackmagic_desktopvideo` — see `playbooks/caspar.yml`.

## Example Playbook

```yaml
- hosts: casparcg_nodes
  roles:
    - role: casparcg
      vars:
        casparcg_user: casparcg
